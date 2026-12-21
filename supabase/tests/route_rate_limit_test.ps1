# ShilpHub — Concurrent Fixed-Window Route Rate-Limit Test (STAGING ONLY!)
# ============================================================================
# Fires 22 parallel POST requests to `calculate-route` using invalid coords
# (origin_lat = 999) so ZERO external OpenRouteService quota is consumed while
# genuinely verifying server-side atomic rate limiting returns HTTP 429.
# ============================================================================

param(
  [string]$ConfigPath = "",
  [string]$AccountsPath = ""
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Net.Http

$repoRoot = Resolve-Path (Join-Path $PSScriptRoot "..\..")
if (-not $ConfigPath)   { $ConfigPath   = Join-Path $repoRoot "config\env.staging.json" }
if (-not $AccountsPath) { $AccountsPath = Join-Path $repoRoot "config\staging_test_accounts.json" }

if (-not (Test-Path $ConfigPath) -or -not (Test-Path $AccountsPath)) {
  Write-Output "[SKIPPED] RATE-429: Missing staging config or staging_test_accounts.json."
  exit 0
}

$cfg = Get-Content $ConfigPath -Raw | ConvertFrom-Json
$url = $cfg.SUPABASE_URL.TrimEnd('/')
$key = $cfg.SUPABASE_PUBLISHABLE_KEY

if ($url -match "nrjjzfsuajsxcfmxddor") {
  Write-Error "ABORTED: Refusing to run rate-limit test against PRODUCTION!"
  exit 1
}

$acct = Get-Content $AccountsPath -Raw | ConvertFrom-Json
$email = $acct.contractor.email
$password = $acct.contractor.password
if (-not $email -or -not $password -or $password -like "CHANGE_ME*") {
  Write-Output "[SKIPPED] RATE-429: Contractor staging credentials not set."
  exit 0
}

$loginBody = @{ email = $email; password = $password } | ConvertTo-Json
$loginRes = Invoke-WebRequest -Uri "$url/auth/v1/token?grant_type=password" -Method POST -Headers @{ apikey = $key; "Content-Type" = "application/json" } -Body $loginBody -UseBasicParsing
$token = ($loginRes.Content | ConvertFrom-Json).access_token

$burstCount = 22
$endpoint = "$url/functions/v1/calculate-route"
$payload = '{"origin_lat":999,"origin_lng":73.86,"dest_lat":18.53,"dest_lng":73.84}'

$handler = New-Object System.Net.Http.HttpClientHandler
$client = New-Object System.Net.Http.HttpClient($handler)
$client.Timeout = [TimeSpan]::FromSeconds(25)
$client.DefaultRequestHeaders.Add("apikey", $key)
$client.DefaultRequestHeaders.Authorization = New-Object System.Net.Http.Headers.AuthenticationHeaderValue("Bearer", $token)

$results = New-Object System.Collections.Generic.List[object]
$tasks = New-Object 'System.Collections.Generic.List[System.Threading.Tasks.Task[System.Net.Http.HttpResponseMessage]]'

$maxAttempts = 2
$burstPassed = $false
$statusSummary = ""
$detailSummary = ""
$c400Invalid = 0
$c429RateLimited = 0
$elapsedMs = 0

try {
  for ($attempt = 1; $attempt -le $maxAttempts; $attempt++) {
    $results.Clear()
    $tasks.Clear()
    $burstStart = [DateTime]::UtcNow
    Write-Output ("RATE-429 attempt {0}/{1} burst start (UTC): {2:o} | count={3} | payload=invalid_coords" -f $attempt, $maxAttempts, $burstStart, $burstCount)

    for ($i = 0; $i -lt $burstCount; $i++) {
      $content = New-Object System.Net.Http.StringContent($payload, [System.Text.Encoding]::UTF8, "application/json")
      $tasks.Add($client.PostAsync($endpoint, $content))
    }

    [void][System.Threading.Tasks.Task]::WaitAll($tasks.ToArray())
    $burstEnd = [DateTime]::UtcNow
    $elapsedMs = [Math]::Round(($burstEnd - $burstStart).TotalMilliseconds, 0)

    foreach ($t in $tasks) {
      $statusCode = -1
      $errCode = "none"
      $errMsg = ""
      try {
        if ($t.IsFaulted) {
          $errCode = "request_error"
          $errMsg = "HTTP task faulted"
        } elseif ($null -ne $t.Result) {
          $resp = $t.Result
          $statusCode = [int]$resp.StatusCode
          $rawBody = $resp.Content.ReadAsStringAsync().GetAwaiter().GetResult()
          $resp.Dispose()
          if ($rawBody) {
            try {
              $parsed = $rawBody | ConvertFrom-Json
              if ($parsed.code) { $errCode = [string]$parsed.code }
              if ($parsed.error) { $errMsg = [string]$parsed.error }
            } catch {
              $errCode = "non_json"
            }
          }
        }
      } catch {
        $errCode = "parse_error"
      }
      $results.Add([pscustomobject]@{ Status = $statusCode; Code = $errCode; Error = $errMsg })
    }

    Write-Output ("RATE-429 attempt {0}/{1} burst end   (UTC): {2:o} | elapsed={3} ms ({4:N2} s)" -f $attempt, $maxAttempts, $burstEnd, $elapsedMs, ($elapsedMs / 1000.0))

    $c429 = @($results | Where-Object { $_.Status -eq 429 }).Count
    $c429RateLimited = @($results | Where-Object { $_.Status -eq 429 -and $_.Code -eq "rate_limited" }).Count
    $c400Invalid = @($results | Where-Object { $_.Status -eq 400 -and $_.Code -eq "invalid_coordinates" }).Count

    $statusSummary = ($results | Group-Object Status | Sort-Object Name | ForEach-Object { "HTTP $($_.Name): $($_.Count)" }) -join ", "
    $detailSummary = ($results | Group-Object { "HTTP $($_.Status) [code=$($_.Code)]" } | Sort-Object Name | ForEach-Object { "$($_.Name): $($_.Count)" }) -join "; "

    Write-Output "RATE-429 status distribution: $statusSummary"
    Write-Output "RATE-429 sanitized body codes: $detailSummary"

    if ($c429 -ge 1 -and $c429RateLimited -ge 1) {
      $burstPassed = $true
      break
    }

    if ($attempt -lt $maxAttempts -and $c400Invalid -eq $burstCount) {
      Write-Output "RATE-429 note: Attempt 1 likely straddled a 60s fixed-window rollover; firing immediate confirmatory burst inside the fresh window."
    } else {
      break
    }
  }
} finally {
  $client.Dispose()
  $handler.Dispose()
}

if ($burstPassed) {
  Write-Output "[PASS] RATE-429: Concurrent burst triggered HTTP 429 rate_limited in ${elapsedMs}ms ($statusSummary | invalid_coords_400=$c400Invalid, rate_limited_429=$c429RateLimited)"
  exit 0
} else {
  Write-Output "[FAIL] RATE-429: Expected >=1 HTTP 429 [code=rate_limited] under $burstCount-request burst; got ($detailSummary)"
  exit 1
}

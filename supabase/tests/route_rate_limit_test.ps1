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

$startTicks = ([DateTime]::UtcNow.AddMilliseconds(1500)).Ticks
$jobs = 1..22 | ForEach-Object {
  Start-Job -ScriptBlock {
    param($baseUrl, $apiKey, $tok, $ticks)
    $h = @{ apikey = $apiKey; Authorization = "Bearer $tok"; "Content-Type" = "application/json" }
    $b = '{"origin_lat":999,"origin_lng":73.86,"dest_lat":18.53,"dest_lng":73.84}'
    while ([DateTime]::UtcNow.Ticks -lt $ticks) { Start-Sleep -Milliseconds 10 }
    try {
      $r = Invoke-WebRequest -Uri "$baseUrl/functions/v1/calculate-route" -Method POST -Headers $h -Body $b -UseBasicParsing -TimeoutSec 20
      return [int]$r.StatusCode
    } catch {
      $resp = $_.Exception.Response
      if ($null -ne $resp) { return [int]$resp.StatusCode }
      return -1
    }
  } -ArgumentList $url, $key, $token, $startTicks
}

$codes = @($jobs | Wait-Job | Receive-Job)
$jobs | Remove-Job

$c429 = @($codes | Where-Object { $_ -eq 429 }).Count
$c400 = @($codes | Where-Object { $_ -eq 400 }).Count
$summary = ($codes | Group-Object | Sort-Object Name | ForEach-Object { "HTTP $($_.Name): $($_.Count)" }) -join ", "

if ($c429 -ge 1) {
  Write-Output "[PASS] RATE-429: Concurrent burst triggered HTTP 429 ($summary)"
  exit 0
} else {
  Write-Output "[FAIL] RATE-429: Expected >=1 HTTP 429 under 22-request burst; got ($summary)"
  exit 1
}

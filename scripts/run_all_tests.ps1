# ShilpHub - Unified Automated Verification Suite (STAGING ONLY)
# ============================================================================
# Windows PowerShell 5.1 compatible (pure ASCII, npm.cmd/npx.cmd, zero NODE_PATH).
# Usage:
#   powershell -ExecutionPolicy Bypass -File scripts/run_all_tests.ps1
# ============================================================================

param(
  [switch]$SkipWebBuild,
  [switch]$SkipRateLimit
)

$ErrorActionPreference = "Continue"
$env:PATH = "C:\Program Files\nodejs;C:\Program Files\Git\cmd;C:\src\flutter\bin;$env:PATH"

$repoRoot = Resolve-Path (Join-Path $PSScriptRoot "..")
Set-Location $repoRoot

$configFile = Join-Path $repoRoot "config\env.staging.json"
$summary = New-Object System.Collections.Generic.List[object]
$hasFailure = $false

function Record-Step {
  param([string]$Step, [string]$Status, [string]$Detail)
  $summary.Add([pscustomobject]@{ Step = $Step; Status = $Status; Detail = $Detail })
  Write-Output "[$Status] $Step - $Detail"
  if ($Status -eq "FAIL") { $script:hasFailure = $true }
}

Write-Output "=== ShilpHub Automated Test Runner (STAGING ONLY) ==="
Write-Output "Workspace: $repoRoot"
Write-Output ""

# 1. Validate staging-only configuration
if (-not (Test-Path $configFile)) {
  Record-Step "1. Staging Config" "FAIL" "Missing config/env.staging.json"
  exit 1
}
$cfg = Get-Content $configFile -Raw | ConvertFrom-Json
if ($cfg.SUPABASE_URL -match "nrjjzfsuajsxcfmxddor") {
  Record-Step "1. Staging Config" "FAIL" "ABORTED: Points at PRODUCTION project (nrjjzfsuajsxcfmxddor)!"
  exit 1
}
Record-Step "1. Staging Config" "PASS" "Verified staging ref ($($cfg.SUPABASE_URL))"

# 2. Check dependencies
$hasFlutter = [bool](Get-Command flutter -ErrorAction SilentlyContinue)
$hasNode    = [bool](Get-Command node -ErrorAction SilentlyContinue)
$hasNpx     = [bool](Get-Command npx.cmd -ErrorAction SilentlyContinue)
$hasPw      = Test-Path (Join-Path $repoRoot "e2e\node_modules\@playwright\test")
$androidSdk = $env:ANDROID_HOME
if (-not $androidSdk) { $androidSdk = $env:ANDROID_SDK_ROOT }
$hasAndroid = [bool]($androidSdk -and (Test-Path $androidSdk))

if (-not $hasFlutter) {
  Record-Step "2. Flutter SDK" "FAIL" "flutter not found on PATH"
  exit 1
}
Record-Step "2. Dependencies" "PASS" "Flutter=OK, Node=$hasNode, Playwright=$hasPw, AndroidSDK=$hasAndroid"

# 3. Flutter analyze
flutter analyze
if ($LASTEXITCODE -eq 0) {
  Record-Step "3. flutter analyze" "PASS" "0 issues"
} else {
  Record-Step "3. flutter analyze" "FAIL" "exit code $LASTEXITCODE"
}

# 4. Flutter test suite
flutter test
if ($LASTEXITCODE -eq 0) {
  Record-Step "4. flutter test" "PASS" "All unit/widget/route/role/dialog/AI tests passed"
} else {
  Record-Step "4. flutter test" "FAIL" "exit code $LASTEXITCODE"
}

# 5. Staging web build
if ($SkipWebBuild) {
  Record-Step "5. Web Build" "SKIPPED" "Skipped via -SkipWebBuild"
} else {
  flutter build web --no-web-resources-cdn --dart-define-from-file=config/env.staging.json
  if ($LASTEXITCODE -eq 0) {
    Record-Step "5. Web Build" "PASS" "Built build/web for staging"
  } else {
    Record-Step "5. Web Build" "FAIL" "exit code $LASTEXITCODE"
  }
}

# 6. Live Supabase API, concurrency, chat, routing & isolation suite
$apiScript = Join-Path $repoRoot "supabase\tests\staging_api_and_concurrency_tests.ps1"
if (Test-Path $apiScript) {
  & powershell -ExecutionPolicy Bypass -File $apiScript
  if ($LASTEXITCODE -eq 0) {
    Record-Step "6. Live Supabase Suite" "PASS" "All executed staging API/concurrency checks passed"
  } else {
    Record-Step "6. Live Supabase Suite" "FAIL" "One or more live staging checks failed"
  }
} else {
  Record-Step "6. Live Supabase Suite" "SKIPPED" "Script missing"
}

# 6b. Live Supabase Storage security & functional suite
$storageScript = Join-Path $repoRoot "supabase\tests\storage_security_tests.ps1"
if (Test-Path $storageScript) {
  & powershell -ExecutionPolicy Bypass -File $storageScript
  if ($LASTEXITCODE -eq 0) {
    Record-Step "6b. Storage Security Suite" "PASS" "All positive and negative Storage checks passed"
  } else {
    Record-Step "6b. Storage Security Suite" "FAIL" "One or more Storage checks failed"
  }
} else {
  Record-Step "6b. Storage Security Suite" "SKIPPED" "Script missing"
}

# 7. Playwright Chromium E2E tests (runs BEFORE rate-limit burst so contractor
#    quota is fresh; runs inside e2e/ - zero NODE_PATH required!)
if (-not $hasNode -or -not $hasNpx -or -not $hasPw) {
  Record-Step "7. Playwright Browser E2E" "SKIPPED" "Install Node.js LTS, then run: cd e2e; npm.cmd install; npx.cmd playwright install chromium"
} else {
  $serverProc = $null
  try {
    $webDir = Join-Path $repoRoot "build\web"
    $serverProc = Start-Process -FilePath "python" -ArgumentList "-m", "http.server", "8765", "--bind", "127.0.0.1", "--directory", "`"$webDir`"" -PassThru -WindowStyle Hidden
    Start-Sleep -Seconds 2
    Push-Location (Join-Path $repoRoot "e2e")
    & npx.cmd playwright test --config playwright.config.ts
    $pwExit = $LASTEXITCODE
    Pop-Location
    if ($pwExit -eq 0) {
      Record-Step "7. Playwright Browser E2E" "PASS" "Desktop/tablet/mobile browser & live E2E workflow suite passed"
    } else {
      Record-Step "7. Playwright Browser E2E" "FAIL" "exit code $pwExit (see playwright-report/)"
    }
  } finally {
    if ($serverProc -and -not $serverProc.HasExited) {
      Stop-Process -Id $serverProc.Id -Force -ErrorAction SilentlyContinue
    }
  }
}

# 8. Concurrent fixed-window route rate-limit HTTP 429 check (runs LAST so it
#    does not trip the 60s window for earlier live routing tests)
if ($SkipRateLimit) {
  Record-Step "8. Route Rate-Limit 429" "SKIPPED" "Skipped via -SkipRateLimit"
} else {
  $rlScript = Join-Path $repoRoot "supabase\tests\route_rate_limit_test.ps1"
  & powershell -ExecutionPolicy Bypass -File $rlScript
  if ($LASTEXITCODE -eq 0) {
    Record-Step "8. Route Rate-Limit 429" "PASS" "Concurrent HTTP 429 burst check passed"
  } else {
    Record-Step "8. Route Rate-Limit 429" "FAIL" "HTTP 429 burst check failed"
  }
}

# 9. Android integration tests
if (-not $hasAndroid) {
  Record-Step "9. Android Tests" "SKIPPED" "Android SDK not installed on this machine"
} else {
  Record-Step "9. Android Tests" "SKIPPED" "SDK detected; connect emulator/device and run flutter test integration_test"
}

Write-Output ""
Write-Output "================ CONSOLIDATED SUMMARY ================"
$summary | Format-Table -AutoSize Step, Status, Detail
$pCount = @($summary | Where-Object Status -eq "PASS").Count
$fCount = @($summary | Where-Object Status -eq "FAIL").Count
$sCount = @($summary | Where-Object Status -eq "SKIPPED").Count
Write-Output "Totals -> PASS: $pCount | FAIL: $fCount | SKIPPED: $sCount"

if ($hasFailure) { exit 1 }
exit 0

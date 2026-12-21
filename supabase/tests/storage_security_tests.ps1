# ShilpHub - Live Staging Storage Security & Functional Tests
# ============================================================================
# Windows PowerShell 5.1 compatible (pure ASCII).
# Reads gitignored config/env.staging.json and config/staging_test_accounts.json.
# Refuses to run against production (nrjjzfsuajsxcfmxddor).
# Never logs passwords, API keys, or access tokens.
# Cleans up ONLY objects and database rows created during this test run.
# ============================================================================

$ErrorActionPreference = "Continue"

$repoRoot = Resolve-Path (Join-Path $PSScriptRoot "..\..")
$envPath = Join-Path $repoRoot "config\env.staging.json"
$acctsPath = Join-Path $repoRoot "config\staging_test_accounts.json"

if (-not (Test-Path $envPath)) {
  Write-Output "[FAIL] Missing config/env.staging.json"
  exit 1
}
if (-not (Test-Path $acctsPath)) {
  Write-Output "[FAIL] Missing config/staging_test_accounts.json"
  exit 1
}

$envCfg = Get-Content $envPath -Raw | ConvertFrom-Json
if ($envCfg.SUPABASE_URL -match "nrjjzfsuajsxcfmxddor") {
  Write-Output "[FAIL] ABORTED: config/env.staging.json points at PRODUCTION!"
  exit 1
}

$base = $envCfg.SUPABASE_URL.TrimEnd("/")
$anonKey = $envCfg.SUPABASE_PUBLISHABLE_KEY
$accts = Get-Content $acctsPath -Raw | ConvertFrom-Json

$results = New-Object System.Collections.Generic.List[object]
$failCount = 0

function Add-Check {
  param([string]$Id, [string]$Status, [string]$Detail)
  $results.Add([pscustomobject]@{ ID = $Id; Status = $Status; Detail = $Detail })
  Write-Output "[$Status] $Id - $Detail"
  if ($Status -eq "FAIL") { $script:failCount++ }
}

function Invoke-RawHttp {
  param(
    [string]$Method,
    [string]$Uri,
    [hashtable]$Headers,
    [byte[]]$BodyBytes = $null,
    [string]$BodyText = $null
  )
  try {
    $params = @{
      Method = $Method
      Uri = $Uri
      Headers = $Headers
      UseBasicParsing = $true
      ErrorAction = "Stop"
    }
    if ($null -ne $BodyBytes) { $params["Body"] = $BodyBytes }
    elseif ($null -ne $BodyText) { $params["Body"] = $BodyText }
    $r = Invoke-WebRequest @params
    $bytes = @()
    if ($null -ne $r.RawContentStream) {
      if ($r.RawContentStream -is [System.IO.MemoryStream]) {
        $bytes = $r.RawContentStream.ToArray()
      } else {
        $ms = New-Object System.IO.MemoryStream
        $r.RawContentStream.CopyTo($ms)
        $bytes = $ms.ToArray()
        $ms.Dispose()
      }
    }
    $contentStr = if ($r.Content -is [string]) { $r.Content } else { "" }
    return [pscustomobject]@{ Status = [int]$r.StatusCode; Content = $contentStr; RawBytes = $bytes }
  } catch {
    $code = 0
    $body = ""
    if ($_.Exception.Response) {
      $code = [int]$_.Exception.Response.StatusCode
      try {
        $sr = New-Object System.IO.StreamReader($_.Exception.Response.GetResponseStream())
        $body = $sr.ReadToEnd()
        $sr.Close()
      } catch { }
    }
    return [pscustomobject]@{ Status = $code; Content = $body; RawBytes = @() }
  }
}

function Login-Role {
  param([string]$SlotName)
  $slot = $accts.$SlotName
  if (-not $slot -or -not $slot.email -or -not $slot.password) { return $null }
  $body = (@{ email = $slot.email; password = $slot.password } | ConvertTo-Json -Compress)
  $res = Invoke-RawHttp -Method "POST" -Uri "$base/auth/v1/token?grant_type=password" -Headers @{ apikey = $anonKey; "Content-Type" = "application/json" } -BodyText $body
  if ($res.Status -ne 200) { return $null }
  $parsed = $res.Content | ConvertFrom-Json
  return [pscustomobject]@{ Token = $parsed.access_token; UserId = $parsed.user.id }
}

# Minimal valid 1x1 PNG bytes (67 bytes)
$validPng = [byte[]](
  0x89,0x50,0x4E,0x47,0x0D,0x0A,0x1A,0x0A,
  0x00,0x00,0x00,0x0D,0x49,0x48,0x44,0x52,
  0x00,0x00,0x00,0x01,0x00,0x00,0x00,0x01,
  0x08,0x06,0x00,0x00,0x00,0x1F,0x15,0xC4,
  0x89,0x00,0x00,0x00,0x0A,0x49,0x44,0x41,
  0x54,0x78,0x9C,0x63,0x00,0x01,0x00,0x00,
  0x05,0x00,0x01,0x0D,0x0A,0x2D,0xB4,0x00,
  0x00,0x00,0x00,0x49,0x45,0x4E,0x44,0xAE,
  0x42,0x60,0x82
)

function Download-PublicBytes {
  param([string]$Uri)
  $tmpOut = [System.IO.Path]::GetTempFileName()
  try {
    $codeStr = & curl.exe -s -L -o $tmpOut -w "%{http_code}" $Uri
    $code = 0
    [void][int]::TryParse($codeStr.Trim(), [ref]$code)
    $bytes = if (Test-Path $tmpOut) { [System.IO.File]::ReadAllBytes($tmpOut) } else { @() }
    return [pscustomobject]@{ Status = $code; RawBytes = $bytes }
  } finally {
    Remove-Item $tmpOut -Force -ErrorAction SilentlyContinue
  }
}

$runTag = [guid]::NewGuid().ToString("N").Substring(0, 10)
$supMatObj = $null
$ownEqObj = $null
$createdMatId = $null
$createdEqId = $null

$supplier = Login-Role "supplier"
$owner = Login-Role "equipment_owner"
$contractor = Login-Role "contractor"
$worker = Login-Role "worker"
$suspended = Login-Role "suspended"

if (-not $supplier -or -not $owner -or -not $contractor -or -not $worker -or -not $suspended) {
  Add-Check "ST-AUTH" "FAIL" "One or more staging accounts failed login"
  exit 1
}

try {
  # --------------------------------------------------------------------------
  # POSITIVE CASES
  # --------------------------------------------------------------------------
  $supMatObj = "$($supplier.UserId)/test_$runTag.png"
  $r = Invoke-RawHttp -Method "POST" -Uri "$base/storage/v1/object/material-images/$supMatObj" `
    -Headers @{ apikey = $anonKey; Authorization = "Bearer $($supplier.Token)"; "Content-Type" = "image/png"; "x-upsert" = "false" } `
    -BodyBytes $validPng
  if ($r.Status -eq 200) { Add-Check "ST-POS-1" "PASS" "Supplier uploaded PNG to material-images (HTTP 200)" }
  else { Add-Check "ST-POS-1" "FAIL" "Supplier upload failed (HTTP $($r.Status): $($r.Content))" }

  $supPubUrl = "$base/storage/v1/object/public/material-images/$supMatObj"
  $pub = Download-PublicBytes -Uri $supPubUrl
  if ($pub.Status -eq 200 -and $pub.RawBytes.Length -eq $validPng.Length) {
    Add-Check "ST-POS-2" "PASS" "Public material image URL returns uploaded PNG ($($pub.RawBytes.Length) bytes)"
  } else {
    Add-Check "ST-POS-2" "FAIL" "Public material image GET failed (HTTP $($pub.Status), bytes=$($pub.RawBytes.Length))"
  }

  $matBody = (@{
    supplier_id = $supplier.UserId
    name = "Storage Test Cement $runTag"
    category = "Cement & Concrete"
    description = "Automated Phase 2 storage test fixture"
    price = 395
    unit = "bag"
    quantity = 10
    location = "Pune"
    image_url = $supPubUrl
  } | ConvertTo-Json -Compress)
  $mr = Invoke-RawHttp -Method "POST" -Uri "$base/rest/v1/materials?select=id,image_url" `
    -Headers @{ apikey = $anonKey; Authorization = "Bearer $($supplier.Token)"; "Content-Type" = "application/json"; Prefer = "return=representation" } `
    -BodyText $matBody
  if ($mr.Status -eq 201) {
    $mRow = ($mr.Content | ConvertFrom-Json)[0]
    $createdMatId = $mRow.id
    if ($mRow.image_url -eq $supPubUrl) { Add-Check "ST-POS-3" "PASS" "Material row saved with image_url" }
    else { Add-Check "ST-POS-3" "FAIL" "Material row image_url mismatch" }
  } else {
    Add-Check "ST-POS-3" "FAIL" "Material create failed (HTTP $($mr.Status): $($mr.Content))"
  }

  $ownEqObj = "$($owner.UserId)/test_$runTag.png"
  $r = Invoke-RawHttp -Method "POST" -Uri "$base/storage/v1/object/equipment-images/$ownEqObj" `
    -Headers @{ apikey = $anonKey; Authorization = "Bearer $($owner.Token)"; "Content-Type" = "image/png"; "x-upsert" = "false" } `
    -BodyBytes $validPng
  if ($r.Status -eq 200) { Add-Check "ST-POS-4" "PASS" "Equipment owner uploaded PNG to equipment-images (HTTP 200)" }
  else { Add-Check "ST-POS-4" "FAIL" "Equipment owner upload failed (HTTP $($r.Status): $($r.Content))" }

  $ownPubUrl = "$base/storage/v1/object/public/equipment-images/$ownEqObj"
  $pubEq = Download-PublicBytes -Uri $ownPubUrl
  if ($pubEq.Status -eq 200 -and $pubEq.RawBytes.Length -eq $validPng.Length) {
    Add-Check "ST-POS-5" "PASS" "Public equipment image URL returns uploaded PNG ($($pubEq.RawBytes.Length) bytes)"
  } else {
    Add-Check "ST-POS-5" "FAIL" "Public equipment image GET failed (HTTP $($pubEq.Status))"
  }

  $eqBody = (@{
    owner_id = $owner.UserId
    name = "Storage Test Mixer $runTag"
    category = "Concrete"
    description = "Automated Phase 2 storage test fixture"
    rental_price = 1200
    price_unit = "daily"
    is_available = $true
    location = "Pune"
    image_url = $ownPubUrl
  } | ConvertTo-Json -Compress)
  $er = Invoke-RawHttp -Method "POST" -Uri "$base/rest/v1/equipment?select=id,image_url" `
    -Headers @{ apikey = $anonKey; Authorization = "Bearer $($owner.Token)"; "Content-Type" = "application/json"; Prefer = "return=representation" } `
    -BodyText $eqBody
  if ($er.Status -eq 201) {
    $eRow = ($er.Content | ConvertFrom-Json)[0]
    $createdEqId = $eRow.id
    if ($eRow.image_url -eq $ownPubUrl) { Add-Check "ST-POS-6" "PASS" "Equipment row saved with image_url" }
    else { Add-Check "ST-POS-6" "FAIL" "Equipment row image_url mismatch" }
  } else {
    Add-Check "ST-POS-6" "FAIL" "Equipment create failed (HTTP $($er.Status): $($er.Content))"
  }

  # --------------------------------------------------------------------------
  # NEGATIVE SECURITY CASES
  # --------------------------------------------------------------------------
  $r = Invoke-RawHttp -Method "POST" -Uri "$base/storage/v1/object/material-images/anon/deny_$runTag.png" `
    -Headers @{ apikey = $anonKey; "Content-Type" = "image/png" } -BodyBytes $validPng
  if ($r.Status -in 400,401,403) { Add-Check "ST-NEG-1" "PASS" "Anonymous upload rejected (HTTP $($r.Status))" }
  else { Add-Check "ST-NEG-1" "FAIL" "Anonymous upload unexpectedly allowed (HTTP $($r.Status))" }

  $r = Invoke-RawHttp -Method "POST" -Uri "$base/storage/v1/object/material-images/$($contractor.UserId)/deny_$runTag.png" `
    -Headers @{ apikey = $anonKey; Authorization = "Bearer $($contractor.Token)"; "Content-Type" = "image/png" } -BodyBytes $validPng
  if ($r.Status -in 400,401,403) { Add-Check "ST-NEG-2" "PASS" "Contractor upload to material-images rejected (HTTP $($r.Status))" }
  else { Add-Check "ST-NEG-2" "FAIL" "Contractor upload unexpectedly allowed (HTTP $($r.Status))" }

  $r = Invoke-RawHttp -Method "POST" -Uri "$base/storage/v1/object/equipment-images/$($worker.UserId)/deny_$runTag.png" `
    -Headers @{ apikey = $anonKey; Authorization = "Bearer $($worker.Token)"; "Content-Type" = "image/png" } -BodyBytes $validPng
  if ($r.Status -in 400,401,403) { Add-Check "ST-NEG-3" "PASS" "Worker upload to equipment-images rejected (HTTP $($r.Status))" }
  else { Add-Check "ST-NEG-3" "FAIL" "Worker upload unexpectedly allowed (HTTP $($r.Status))" }

  $r = Invoke-RawHttp -Method "POST" -Uri "$base/storage/v1/object/material-images/$($suspended.UserId)/deny_$runTag.png" `
    -Headers @{ apikey = $anonKey; Authorization = "Bearer $($suspended.Token)"; "Content-Type" = "image/png" } -BodyBytes $validPng
  if ($r.Status -in 400,401,403) { Add-Check "ST-NEG-4" "PASS" "Suspended account upload rejected (HTTP $($r.Status))" }
  else { Add-Check "ST-NEG-4" "FAIL" "Suspended account upload unexpectedly allowed (HTTP $($r.Status))" }

  $r = Invoke-RawHttp -Method "POST" -Uri "$base/storage/v1/object/equipment-images/$($supplier.UserId)/deny_$runTag.png" `
    -Headers @{ apikey = $anonKey; Authorization = "Bearer $($supplier.Token)"; "Content-Type" = "image/png" } -BodyBytes $validPng
  if ($r.Status -in 400,401,403) { Add-Check "ST-NEG-5" "PASS" "Supplier upload to equipment-images rejected (HTTP $($r.Status))" }
  else { Add-Check "ST-NEG-5" "FAIL" "Supplier upload to equipment-images unexpectedly allowed (HTTP $($r.Status))" }

  $r = Invoke-RawHttp -Method "POST" -Uri "$base/storage/v1/object/material-images/$($owner.UserId)/deny_$runTag.png" `
    -Headers @{ apikey = $anonKey; Authorization = "Bearer $($owner.Token)"; "Content-Type" = "image/png" } -BodyBytes $validPng
  if ($r.Status -in 400,401,403) { Add-Check "ST-NEG-6" "PASS" "Equipment owner upload to material-images rejected (HTTP $($r.Status))" }
  else { Add-Check "ST-NEG-6" "FAIL" "Equipment owner upload to material-images unexpectedly allowed (HTTP $($r.Status))" }

  # Cross-user folder upload (owner trying to write into supplier's folder in equipment-images, and supplier into owner's folder in material-images)
  $r = Invoke-RawHttp -Method "POST" -Uri "$base/storage/v1/object/material-images/$($owner.UserId)/cross_$runTag.png" `
    -Headers @{ apikey = $anonKey; Authorization = "Bearer $($supplier.Token)"; "Content-Type" = "image/png" } -BodyBytes $validPng
  if ($r.Status -in 400,401,403) { Add-Check "ST-NEG-7" "PASS" "Cross-user folder upload rejected (HTTP $($r.Status))" }
  else { Add-Check "ST-NEG-7" "FAIL" "Cross-user folder upload unexpectedly allowed (HTTP $($r.Status))" }

  # Cross-user delete attempt (equipment_owner attempting to delete supplier's uploaded material image)
  $delBody = (@{ prefixes = @($supMatObj) } | ConvertTo-Json -Compress)
  $r = Invoke-RawHttp -Method "DELETE" -Uri "$base/storage/v1/object/material-images" `
    -Headers @{ apikey = $anonKey; Authorization = "Bearer $($owner.Token)"; "Content-Type" = "application/json" } -BodyText $delBody
  $stillThere = Download-PublicBytes -Uri $supPubUrl
  if ($stillThere.Status -eq 200) { Add-Check "ST-NEG-8" "PASS" "Cross-user delete blocked (object intact, delete HTTP $($r.Status))" }
  else { Add-Check "ST-NEG-8" "FAIL" "Cross-user delete removed supplier image!" }

  # Unsupported MIME type
  $svgBytes = [System.Text.Encoding]::UTF8.GetBytes("<svg xmlns='http://www.w3.org/2000/svg'></svg>")
  $r = Invoke-RawHttp -Method "POST" -Uri "$base/storage/v1/object/material-images/$($supplier.UserId)/bad_$runTag.svg" `
    -Headers @{ apikey = $anonKey; Authorization = "Bearer $($supplier.Token)"; "Content-Type" = "image/svg+xml" } -BodyBytes $svgBytes
  if ($r.Status -in 400,403,415) { Add-Check "ST-NEG-9" "PASS" "Unsupported MIME type rejected (HTTP $($r.Status))" }
  else { Add-Check "ST-NEG-9" "FAIL" "Unsupported MIME type unexpectedly allowed (HTTP $($r.Status))" }

  # Oversized file (5,242,881 bytes)
  $bigBytes = New-Object byte[] 5242881
  $bigBytes[0] = 0x89; $bigBytes[1] = 0x50; $bigBytes[2] = 0x4E; $bigBytes[3] = 0x47
  $r = Invoke-RawHttp -Method "POST" -Uri "$base/storage/v1/object/material-images/$($supplier.UserId)/big_$runTag.png" `
    -Headers @{ apikey = $anonKey; Authorization = "Bearer $($supplier.Token)"; "Content-Type" = "image/png" } -BodyBytes $bigBytes
  if ($r.Status -in 400,403,413) { Add-Check "ST-NEG-10" "PASS" "Oversized file (> 5 MiB) rejected (HTTP $($r.Status))" }
  else { Add-Check "ST-NEG-10" "FAIL" "Oversized file unexpectedly allowed (HTTP $($r.Status))" }

  # Public bucket listing denied / empty
  $listBody = (@{ prefix = ""; limit = 10; offset = 0 } | ConvertTo-Json -Compress)
  $r = Invoke-RawHttp -Method "POST" -Uri "$base/storage/v1/object/list/material-images" `
    -Headers @{ apikey = $anonKey; "Content-Type" = "application/json" } -BodyText $listBody
  $listEmpty = ($r.Status -in 400,401,403) -or ($r.Status -eq 200 -and $r.Content.Trim() -eq "[]")
  if ($listEmpty) { Add-Check "ST-NEG-11" "PASS" "Anonymous bucket listing blocked/empty (HTTP $($r.Status))" }
  else { Add-Check "ST-NEG-11" "FAIL" "Anonymous bucket listing exposed objects (HTTP $($r.Status): $($r.Content))" }
}
finally {
  # Clean up ONLY test-created rows and objects
  if ($createdMatId) {
    [void](Invoke-RawHttp -Method "DELETE" -Uri "$base/rest/v1/materials?id=eq.$createdMatId" `
      -Headers @{ apikey = $anonKey; Authorization = "Bearer $($supplier.Token)" })
  }
  if ($createdEqId) {
    [void](Invoke-RawHttp -Method "DELETE" -Uri "$base/rest/v1/equipment?id=eq.$createdEqId" `
      -Headers @{ apikey = $anonKey; Authorization = "Bearer $($owner.Token)" })
  }
  if ($supMatObj) {
    $delM = (@{ prefixes = @($supMatObj) } | ConvertTo-Json -Compress)
    [void](Invoke-RawHttp -Method "DELETE" -Uri "$base/storage/v1/object/material-images" `
      -Headers @{ apikey = $anonKey; Authorization = "Bearer $($supplier.Token)"; "Content-Type" = "application/json" } -BodyText $delM)
  }
  if ($ownEqObj) {
    $delE = (@{ prefixes = @($ownEqObj) } | ConvertTo-Json -Compress)
    [void](Invoke-RawHttp -Method "DELETE" -Uri "$base/storage/v1/object/equipment-images" `
      -Headers @{ apikey = $anonKey; Authorization = "Bearer $($owner.Token)"; "Content-Type" = "application/json" } -BodyText $delE)
  }
}

Write-Output ""
$pCount = @($results | Where-Object Status -eq "PASS").Count
Write-Output "Storage Suite Totals -> PASS: $pCount | FAIL: $failCount"
if ($failCount -gt 0) { exit 1 }
exit 0

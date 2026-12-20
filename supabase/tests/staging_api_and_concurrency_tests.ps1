# ShilpHub â€” Live Staging Data API, Security & Concurrency Test Runner
# ============================================================================
# Reads config/env.staging.json (and optionally config/staging_test_accounts.json)
# ONLY, and REFUSES to run against the production project (nrjjzfsuajsxcfmxddor).
#
# Usage:
#   powershell -ExecutionPolicy Bypass -File M:\Projects\shilphub\supabase\tests\staging_api_and_concurrency_tests.ps1
#
# Optional overrides:
#   -ConfigPath <path>
#   -AccountsPath <path>
#   -ContractorEmail / -ContractorPassword
#   -SupplierEmail / -SupplierPassword
#   -OwnerEmail / -OwnerPassword
#   -SuspendedEmail / -SuspendedPassword
#   -MaterialId / -EquipmentId / -PrivateConversationId / -SupplierSavedAddressId
#
# Never commit config/env.staging.json, config/staging_test_accounts.json, or passwords.
# ============================================================================

param(
  [string]$ConfigPath = "",
  [string]$AccountsPath = "",
  [string]$ContractorEmail = "",
  [string]$ContractorPassword = "",
  [string]$SupplierEmail = "",
  [string]$SupplierPassword = "",
  [string]$OwnerEmail = "",
  [string]$OwnerPassword = "",
  [string]$SuspendedEmail = "",
  [string]$SuspendedPassword = "",
  [string]$MaterialId = "",
  [string]$EquipmentId = "",
  [string]$PrivateConversationId = "",
  [string]$SupplierSavedAddressId = ""
)

$ErrorActionPreference = "Continue"

$repoRoot = Resolve-Path (Join-Path $PSScriptRoot "..\..")
if (-not $ConfigPath)   { $ConfigPath   = Join-Path $repoRoot "config\env.staging.json" }
if (-not $AccountsPath) { $AccountsPath = Join-Path $repoRoot "config\staging_test_accounts.json" }

if (-not (Test-Path $ConfigPath)) {
  Write-Error "Missing $ConfigPath. Copy config\env.staging.example.json to config\env.staging.json and fill in staging values."
  exit 1
}

$cfg = Get-Content $ConfigPath -Raw | ConvertFrom-Json
$url = $cfg.SUPABASE_URL.TrimEnd('/')
$key = $cfg.SUPABASE_PUBLISHABLE_KEY

if (-not $url -or -not $key) {
  Write-Error "SUPABASE_URL or SUPABASE_PUBLISHABLE_KEY is empty in $ConfigPath."
  exit 1
}

if ($url -match "nrjjzfsuajsxcfmxddor") {
  Write-Error "ABORTED: $ConfigPath points at the PRODUCTION project (nrjjzfsuajsxcfmxddor)!"
  exit 1
}

# Load local gitignored test accounts file if present (CLI params take precedence)
if (Test-Path $AccountsPath) {
  $acct = Get-Content $AccountsPath -Raw | ConvertFrom-Json
  if (-not $ContractorEmail    -and $acct.contractor.email)         { $ContractorEmail    = $acct.contractor.email }
  if (-not $ContractorPassword -and $acct.contractor.password)      { $ContractorPassword = $acct.contractor.password }
  if (-not $SupplierEmail      -and $acct.supplier.email)           { $SupplierEmail      = $acct.supplier.email }
  if (-not $SupplierPassword   -and $acct.supplier.password)        { $SupplierPassword   = $acct.supplier.password }
  if (-not $OwnerEmail         -and $acct.equipment_owner.email)    { $OwnerEmail         = $acct.equipment_owner.email }
  if (-not $OwnerPassword      -and $acct.equipment_owner.password) { $OwnerPassword      = $acct.equipment_owner.password }
  if (-not $SuspendedEmail     -and $acct.suspended.email)          { $SuspendedEmail     = $acct.suspended.email }
  if (-not $SuspendedPassword  -and $acct.suspended.password)       { $SuspendedPassword  = $acct.suspended.password }
  if (-not $MaterialId         -and $acct.fixtures.material_id)     { $MaterialId         = $acct.fixtures.material_id }
  if (-not $EquipmentId        -and $acct.fixtures.equipment_id)    { $EquipmentId        = $acct.fixtures.equipment_id }
  if (-not $PrivateConversationId  -and $acct.fixtures.private_conversation_id) { $PrivateConversationId = $acct.fixtures.private_conversation_id }
  if (-not $SupplierSavedAddressId -and $acct.fixtures.supplier_saved_address_id) { $SupplierSavedAddressId = $acct.fixtures.supplier_saved_address_id }
}

$results = New-Object System.Collections.Generic.List[object]

function Add-Result {
  param(
    [string]$Id,
    [string]$Category,
    [string]$Test,
    [string]$Status,
    [string]$Detail
  )
  $results.Add([pscustomobject]@{
    Id       = $Id
    Category = $Category
    Test     = $Test
    Status   = $Status
    Detail   = $Detail
  })
  Write-Output "[$Status] $Id - ${Test}: $Detail"
}

function Invoke-Api {
  param(
    [string]$Method,
    [string]$Path,
    [string]$Token = "",
    [object]$Body = $null
  )
  $headers = @{
    apikey         = $key
    "Content-Type" = "application/json"
  }
  if ($Token) { $headers["Authorization"] = "Bearer $Token" }

  try {
    if ($null -ne $Body) {
      $json = $Body | ConvertTo-Json -Depth 6
      $res = Invoke-WebRequest -Uri "$url$Path" -Method $Method -Headers $headers -Body $json -UseBasicParsing -TimeoutSec 20
    } else {
      $res = Invoke-WebRequest -Uri "$url$Path" -Method $Method -Headers $headers -UseBasicParsing -TimeoutSec 20
    }
    return [pscustomobject]@{ Status = [int]$res.StatusCode; Body = $res.Content }
  } catch {
    $resp = $_.Exception.Response
    if ($null -ne $resp) {
      $reader = New-Object System.IO.StreamReader($resp.GetResponseStream())
      $text = $reader.ReadToEnd()
      $reader.Close()
      return [pscustomobject]@{ Status = [int]$resp.StatusCode; Body = $text }
    }
    return [pscustomobject]@{ Status = -1; Body = $_.Exception.Message }
  }
}

function Invoke-ParallelPosts {
  param(
    [array]$Requests
  )
  # Synchronized UTC start barrier so both HTTP calls hit PostgREST simultaneously
  $startUtcTicks = ([DateTime]::UtcNow.AddMilliseconds(1500)).Ticks
  $jobs = foreach ($req in $Requests) {
    Start-Job -ScriptBlock {
      param($baseUrl, $apiKey, $path, $tok, $jsonBody, $targetTicks)
      $headers = @{
        apikey         = $apiKey
        "Content-Type" = "application/json"
      }
      if ($tok) { $headers["Authorization"] = "Bearer $tok" }
      while ([DateTime]::UtcNow.Ticks -lt $targetTicks) {
        Start-Sleep -Milliseconds 10
      }
      try {
        $res = Invoke-WebRequest -Uri "$baseUrl$path" -Method POST -Headers $headers -Body $jsonBody -UseBasicParsing -TimeoutSec 25
        return [pscustomobject]@{ Status = [int]$res.StatusCode; Body = $res.Content }
      } catch {
        $resp = $_.Exception.Response
        if ($null -ne $resp) {
          $sr = New-Object System.IO.StreamReader($resp.GetResponseStream())
          $txt = $sr.ReadToEnd()
          $sr.Close()
          return [pscustomobject]@{ Status = [int]$resp.StatusCode; Body = $txt }
        }
        return [pscustomobject]@{ Status = -1; Body = $_.Exception.Message }
      }
    } -ArgumentList $url, $key, $req.Path, $req.Token, ($req.Body | ConvertTo-Json -Depth 6), $startUtcTicks
  }
  $out = $jobs | Wait-Job | Receive-Job
  $jobs | Remove-Job
  return @($out)
}

function Get-Session {
  param([string]$Label, [string]$Email, [string]$Password)
  if (-not $Email -or -not $Password -or $Password -like "CHANGE_ME*") { return $null }
  $r = Invoke-Api -Method "POST" -Path "/auth/v1/token?grant_type=password" -Body @{
    email    = $Email
    password = $Password
  }
  if ($r.Status -eq 200) {
    $obj = $r.Body | ConvertFrom-Json
    return [pscustomobject]@{
      Token  = $obj.access_token
      UserId = $obj.user.id
      Email  = $Email
    }
  }
  Add-Result -Id "AUTH-$Label" -Category "Auth" -Test "Login $Label" -Status "FAIL" -Detail "HTTP $($r.Status) $($r.Body)"
  return $null
}

function Is-Denied42501 {
  param($Resp)
  return ($Resp.Status -in @(401, 403)) -and ($Resp.Body -match "42501|permission denied")
}

function Is-Success {
  param($Resp)
  return $Resp.Status -in @(200, 201, 204)
}

Write-Output "Target staging project: $url"
Write-Output ""

# ----------------------------------------------------------------------------
# 6A. Unauthenticated (anon) private column denials
# ----------------------------------------------------------------------------
Write-Output "=== 6A. Unauthenticated (anon) private column & table checks ==="
$anonSafe = Invoke-Api -Method "GET" -Path "/rest/v1/materials?select=id,name,approx_latitude,approx_longitude&limit=5"
Add-Result "6A-0" "Private Columns" "anon safe materials read" $(if ($anonSafe.Status -eq 200) { "PASS" } else { "FAIL" }) "HTTP $($anonSafe.Status)"

$privateChecks = @(
  @{ Id = "6A-1"; Path = "/rest/v1/materials?select=warehouse_address&limit=1"; Name = "anon materials.warehouse_address" },
  @{ Id = "6A-2"; Path = "/rest/v1/materials?select=latitude,longitude&limit=1"; Name = "anon materials.lat/lng" },
  @{ Id = "6A-3"; Path = "/rest/v1/materials?select=geo_point&limit=1"; Name = "anon materials.geo_point" },
  @{ Id = "6A-4"; Path = "/rest/v1/equipment?select=yard_address,latitude,longitude&limit=1"; Name = "anon equipment private cols" },
  @{ Id = "6A-5"; Path = "/rest/v1/worker_profiles?select=latitude,longitude&limit=1"; Name = "anon worker_profiles.lat/lng" },
  @{ Id = "6A-6"; Path = "/rest/v1/jobs?select=latitude,longitude&limit=1"; Name = "anon jobs.lat/lng" },
  @{ Id = "6A-7"; Path = "/rest/v1/profiles?select=email,phone_number&limit=1"; Name = "anon profiles table" }
)
foreach ($chk in $privateChecks) {
  $r = Invoke-Api -Method "GET" -Path $chk.Path
  Add-Result $chk.Id "Private Columns" $chk.Name $(if (Is-Denied42501 $r) { "PASS" } else { "FAIL" }) "HTTP $($r.Status) $($r.Body)"
}

# ----------------------------------------------------------------------------
# Sign in dedicated staging test accounts (if configured)
# ----------------------------------------------------------------------------
Write-Output ""
Write-Output "=== Signing in dedicated staging test accounts ==="
$contractor = Get-Session -Label "CONTRACTOR" -Email $ContractorEmail -Password $ContractorPassword
$supplier   = Get-Session -Label "SUPPLIER"   -Email $SupplierEmail   -Password $SupplierPassword
$owner      = Get-Session -Label "OWNER"      -Email $OwnerEmail      -Password $OwnerPassword
$suspended  = Get-Session -Label "SUSPENDED"  -Email $SuspendedEmail  -Password $SuspendedPassword

if (-not $contractor) {
  Add-Result "AUTH-1" "Auth" "Authenticated test accounts configured" "SKIPPED" "Create config/staging_test_accounts.json (see STAGING_TEST_GUIDE.md) to run Tests 1-5, 6B, and 7."
} else {
  $cTok = $contractor.Token
  $cUid = $contractor.UserId

  # --------------------------------------------------------------------------
  # 5. Authenticated Data API access & write protection
  # --------------------------------------------------------------------------
  Write-Output ""
  Write-Output "=== 5. Authenticated Data API access ==="
  $pOwn = Invoke-Api -Method "GET" -Path "/rest/v1/profiles?select=id,full_name,account_status" -Token $cTok
  $pRows = if ($pOwn.Status -eq 200) { @($pOwn.Body | ConvertFrom-Json) } else { @() }
  Add-Result "5-1" "Auth Data API" "Contractor reads own profile" $(if ($pOwn.Status -eq 200 -and $pRows.Count -eq 1 -and $pRows[0].id -eq $cUid) { "PASS" } else { "FAIL" }) "HTTP $($pOwn.Status), rows=$($pRows.Count)"

  $mAuth = Invoke-Api -Method "GET" -Path "/rest/v1/materials?select=id,name,quantity,approx_latitude,approx_longitude&limit=5" -Token $cTok
  Add-Result "5-2" "Auth Data API" "Contractor browses safe materials" $(if ($mAuth.Status -eq 200) { "PASS" } else { "FAIL" }) "HTTP $($mAuth.Status)"

  $eAuth = Invoke-Api -Method "GET" -Path "/rest/v1/equipment?select=id,name,rental_price,price_unit,approx_latitude,approx_longitude&limit=5" -Token $cTok
  Add-Result "5-3" "Auth Data API" "Contractor browses safe equipment" $(if ($eAuth.Status -eq 200) { "PASS" } else { "FAIL" }) "HTTP $($eAuth.Status)"

  $nMat = Invoke-Api -Method "POST" -Path "/rest/v1/rpc/find_nearby_materials" -Token $cTok -Body @{ p_lat = 18.5204; p_lng = 73.8567; p_radius_km = 50 }
  Add-Result "5-4" "Auth Data API" "Authenticated find_nearby_materials RPC" $(if ($nMat.Status -eq 200) { "PASS" } else { "FAIL" }) "HTTP $($nMat.Status)"

  $oList = Invoke-Api -Method "GET" -Path "/rest/v1/orders?select=id,status,total_amount&limit=5" -Token $cTok
  Add-Result "5-5" "Auth Data API" "Authenticated orders SELECT (no 42501)" $(if ($oList.Status -eq 200) { "PASS" } else { "FAIL" }) "HTTP $($oList.Status)"

  $rList = Invoke-Api -Method "GET" -Path "/rest/v1/rentals?select=id,status,duration_units,estimated_amount&limit=5" -Token $cTok
  Add-Result "5-6" "Auth Data API" "Authenticated rentals SELECT (no 42501)" $(if ($rList.Status -eq 200) { "PASS" } else { "FAIL" }) "HTTP $($rList.Status)"

  $badOrd = Invoke-Api -Method "POST" -Path "/rest/v1/orders" -Token $cTok -Body @{
    buyer_id = $cUid; supplier_id = $cUid; total_amount = 0.01;
    delivery_location = "Bypass"; origin_address = "O"; destination_address = "D"
  }
  Add-Result "5-7" "Auth Data API" "Direct INSERT into orders blocked (42501)" $(if (Is-Denied42501 $badOrd) { "PASS" } else { "FAIL" }) "HTTP $($badOrd.Status) $($badOrd.Body)"

  $badAdm = Invoke-Api -Method "POST" -Path "/rest/v1/rpc/admin_assign_role" -Token $cTok -Body @{
    p_user_id = $cUid; p_role = "super_admin"
  }
  Add-Result "5-8" "Auth Data API" "Contractor blocked from admin_assign_role" $(if ($badAdm.Status -in @(400, 401, 403)) { "PASS" } else { "FAIL" }) "HTTP $($badAdm.Status) $($badAdm.Body)"

  $badLog = Invoke-Api -Method "POST" -Path "/rest/v1/rpc/log_admin_event" -Token $cTok -Body @{
    p_action = "fake"; p_target_type = "test"; p_target_id = "1"
  }
  Add-Result "5-9" "Auth Data API" "Contractor blocked from log_admin_event (42501)" $(if ($badLog.Status -in @(401, 403, 404)) { "PASS" } else { "FAIL" }) "HTTP $($badLog.Status) $($badLog.Body)"

  # --------------------------------------------------------------------------
  # 6B. Authenticated private column denials
  # --------------------------------------------------------------------------
  Write-Output ""
  Write-Output "=== 6B. Authenticated private column denials ==="
  $authPrivChecks = @(
    @{ Id = "6B-1"; Path = "/rest/v1/materials?select=warehouse_address&limit=1"; Name = "auth materials.warehouse_address" },
    @{ Id = "6B-2"; Path = "/rest/v1/materials?select=latitude,longitude&limit=1"; Name = "auth materials.lat/lng" },
    @{ Id = "6B-3"; Path = "/rest/v1/materials?select=geo_point&limit=1"; Name = "auth materials.geo_point" },
    @{ Id = "6B-4"; Path = "/rest/v1/equipment?select=yard_address,latitude,longitude&limit=1"; Name = "auth equipment private cols" },
    @{ Id = "6B-5"; Path = "/rest/v1/worker_profiles?select=latitude,longitude&limit=1"; Name = "auth worker_profiles.lat/lng" },
    @{ Id = "6B-6"; Path = "/rest/v1/jobs?select=latitude,longitude&limit=1"; Name = "auth jobs.lat/lng" }
  )
  foreach ($chk in $authPrivChecks) {
    $r = Invoke-Api -Method "GET" -Path $chk.Path -Token $cTok
    Add-Result $chk.Id "Private Columns" $chk.Name $(if (Is-Denied42501 $r) { "PASS" } else { "FAIL" }) "HTTP $($r.Status) $($r.Body)"
  }

  # --------------------------------------------------------------------------
  # Material tests: 4A (duplicate), 1 (simultaneous), 2 (low-stock), 7A (order isolation)
  # --------------------------------------------------------------------------
  $createdOrderIdForIsolation = $null
  if (-not $MaterialId -or $MaterialId -like "PASTE_*") {
    Add-Result "MAT-SKIP" "Orders" "Material concurrency & duplicate tests" "SKIPPED" "Missing MaterialId fixture."
  } else {
    Write-Output ""
    Write-Output "=== 4A. Duplicate material order request (idempotency) ==="
    $stockBeforeRes = Invoke-Api -Method "GET" -Path "/rest/v1/materials?id=eq.$MaterialId&select=quantity" -Token $cTok
    $stockBeforeArr = if ($stockBeforeRes.Status -eq 200) { @($stockBeforeRes.Body | ConvertFrom-Json) } else { @() }
    if ($stockBeforeArr.Count -eq 0) {
      Add-Result "MAT-FIND" "Orders" "Locate staging material fixture" "FAIL" "MaterialId $MaterialId not visible (HTTP $($stockBeforeRes.Status))"
    } else {
      $startStock = [decimal]$stockBeforeArr[0].quantity
      $idemOrd = "ps-dup-ord-$([guid]::NewGuid().ToString())"
      $o1 = Invoke-Api -Method "POST" -Path "/rest/v1/rpc/place_material_order" -Token $cTok -Body @{
        p_material_id = $MaterialId; p_quantity = 1; p_fulfillment_method = "delivery";
        p_destination_address = "Baner Staging Site"; p_idempotency_key = $idemOrd
      }
      $o2 = Invoke-Api -Method "POST" -Path "/rest/v1/rpc/place_material_order" -Token $cTok -Body @{
        p_material_id = $MaterialId; p_quantity = 1; p_fulfillment_method = "delivery";
        p_destination_address = "Baner Staging Site"; p_idempotency_key = $idemOrd
      }
      $id1 = $o1.Body.Trim('"')
      $id2 = $o2.Body.Trim('"')
      $afterDup = [decimal]((Invoke-Api -Method "GET" -Path "/rest/v1/materials?id=eq.$MaterialId&select=quantity" -Token $cTok).Body | ConvertFrom-Json)[0].quantity
      $dupPass = (Is-Success $o1) -and (Is-Success $o2) -and ($id1 -eq $id2) -and ($afterDup -eq ($startStock - 1))
      Add-Result "4A" "Idempotency" "Duplicate material order returns same UUID & deducts once" $(if ($dupPass) { "PASS" } else { "FAIL" }) "id1=$id1, same=$($id1 -eq $id2), stock $startStock->$afterDup"
      if (Is-Success $o1) {
        $createdOrderIdForIsolation = $id1
        $cancelDup = Invoke-Api -Method "POST" -Path "/rest/v1/rpc/update_order_status" -Token $cTok -Body @{ p_order_id = $id1; p_new_status = "cancelled" }
        $restoredStock = [decimal]((Invoke-Api -Method "GET" -Path "/rest/v1/materials?id=eq.$MaterialId&select=quantity" -Token $cTok).Body | ConvertFrom-Json)[0].quantity
        Add-Result "4A-R" "Stock Restore" "Cancel restores stock back to exact start" $(if ((Is-Success $cancelDup) -and $restoredStock -eq $startStock) { "PASS" } else { "FAIL" }) "HTTP $($cancelDup.Status), stock=$restoredStock (expect $startStock)"
      }

      # Test 1: Simultaneous in-stock material orders
      Write-Output ""
      Write-Output "=== 1. Simultaneous material orders (2 parallel x qty 1) ==="
      if ($startStock -ge 2) {
        $simReqs = @(
          @{ Path = "/rest/v1/rpc/place_material_order"; Token = $cTok; Body = @{ p_material_id = $MaterialId; p_quantity = 1; p_fulfillment_method = "pickup"; p_destination_address = "Sim A"; p_idempotency_key = "ps-simA-$([guid]::NewGuid())" } },
          @{ Path = "/rest/v1/rpc/place_material_order"; Token = $cTok; Body = @{ p_material_id = $MaterialId; p_quantity = 1; p_fulfillment_method = "pickup"; p_destination_address = "Sim B"; p_idempotency_key = "ps-simB-$([guid]::NewGuid())" } }
        )
        $simRes = Invoke-ParallelPosts -Requests $simReqs
        $simOk = @($simRes | Where-Object { Is-Success $_ })
        $simIds = @($simOk | ForEach-Object { $_.Body.Trim('"') } | Select-Object -Unique)
        $afterSim = [decimal]((Invoke-Api -Method "GET" -Path "/rest/v1/materials?id=eq.$MaterialId&select=quantity" -Token $cTok).Body | ConvertFrom-Json)[0].quantity
        $simPass = ($simOk.Count -eq 2) -and ($simIds.Count -eq 2) -and ($afterSim -eq ($startStock - 2))
        Add-Result "1" "Concurrency" "2 simultaneous in-stock orders succeed & deduct 2" $(if ($simPass) { "PASS" } else { "FAIL" }) "ok=$($simOk.Count)/2, uniqueIds=$($simIds.Count), stock $startStock->$afterSim"
        foreach ($oid in $simIds) {
          [void](Invoke-Api -Method "POST" -Path "/rest/v1/rpc/update_order_status" -Token $cTok -Body @{ p_order_id = $oid; p_new_status = "cancelled" })
        }
      } else {
        Add-Result "1" "Concurrency" "2 simultaneous in-stock orders" "SKIPPED" "Material stock ($startStock) < 2."
      }

      # Test 2: Concurrent low-stock order protection (FOR UPDATE)
      Write-Output ""
      Write-Output "=== 2. Concurrent low-stock order protection (no negative stock) ==="
      $currStock = [decimal]((Invoke-Api -Method "GET" -Path "/rest/v1/materials?id=eq.$MaterialId&select=quantity" -Token $cTok).Body | ConvertFrom-Json)[0].quantity
      $halfPlus = [decimal]([math]::Floor([double]$currStock / 2) + 1)
      if ($currStock -ge 2 -and $halfPlus -le $currStock) {
        $lowReqs = @(
          @{ Path = "/rest/v1/rpc/place_material_order"; Token = $cTok; Body = @{ p_material_id = $MaterialId; p_quantity = $halfPlus; p_fulfillment_method = "delivery"; p_destination_address = "Race A"; p_idempotency_key = "ps-lowA-$([guid]::NewGuid())" } },
          @{ Path = "/rest/v1/rpc/place_material_order"; Token = $cTok; Body = @{ p_material_id = $MaterialId; p_quantity = $halfPlus; p_fulfillment_method = "delivery"; p_destination_address = "Race B"; p_idempotency_key = "ps-lowB-$([guid]::NewGuid())" } }
        )
        $lowRes = Invoke-ParallelPosts -Requests $lowReqs
        $lowOk   = @($lowRes | Where-Object { Is-Success $_ })
        $lowFail = @($lowRes | Where-Object { $_.Body -match "Insufficient stock" })
        $afterLow = [decimal]((Invoke-Api -Method "GET" -Path "/rest/v1/materials?id=eq.$MaterialId&select=quantity" -Token $cTok).Body | ConvertFrom-Json)[0].quantity
        $lowPass = ($lowOk.Count -eq 1) -and ($lowFail.Count -eq 1) -and ($afterLow -eq ($currStock - $halfPlus)) -and ($afterLow -ge 0)
        Add-Result "2" "Concurrency" "Low-stock race ($halfPlus x2 vs stock $currStock): 1 wins, 1 rejected" $(if ($lowPass) { "PASS" } else { "FAIL" }) "ok=$($lowOk.Count), insufficient=$($lowFail.Count), remaining=$afterLow"
        foreach ($win in $lowOk) {
          $wid = $win.Body.Trim('"')
          [void](Invoke-Api -Method "POST" -Path "/rest/v1/rpc/update_order_status" -Token $cTok -Body @{ p_order_id = $wid; p_new_status = "cancelled" })
        }
      } else {
        Add-Result "2" "Concurrency" "Low-stock race" "SKIPPED" "Material stock ($currStock) too low; re-run staging_seed_test_fixtures.sql to reset to 10."
      }
    }
  }

  # --------------------------------------------------------------------------
  # Equipment tests: 4B (duplicate), 3 (concurrent overlapping approval), 7B (isolation)
  # --------------------------------------------------------------------------
  $createdRentalIdForIsolation = $null
  if (-not $EquipmentId -or $EquipmentId -like "PASTE_*") {
    Add-Result "EQP-SKIP" "Rentals" "Equipment concurrency & duplicate tests" "SKIPPED" "Missing EquipmentId fixture."
  } else {
    Write-Output ""
    Write-Output "=== 4B. Duplicate equipment rental request & server pricing ==="
    $idemRent = "ps-dup-rent-$([guid]::NewGuid().ToString())"
    $rr1 = Invoke-Api -Method "POST" -Path "/rest/v1/rpc/request_equipment_rental" -Token $cTok -Body @{
      p_equipment_id = $EquipmentId
      p_start_date = "2027-05-01T08:00:00Z"
      p_end_date   = "2027-05-02T09:00:00Z"
      p_fulfillment_method = "delivery"
      p_destination_address = "Baner Staging Site"
      p_idempotency_key = $idemRent
    }
    $rr2 = Invoke-Api -Method "POST" -Path "/rest/v1/rpc/request_equipment_rental" -Token $cTok -Body @{
      p_equipment_id = $EquipmentId
      p_start_date = "2027-05-01T08:00:00Z"
      p_end_date   = "2027-05-02T09:00:00Z"
      p_fulfillment_method = "delivery"
      p_destination_address = "Baner Staging Site"
      p_idempotency_key = $idemRent
    }
    $rid1 = $rr1.Body.Trim('"')
    $rid2 = $rr2.Body.Trim('"')
    if (Is-Success $rr1) {
      $createdRentalIdForIsolation = $rid1
      $rDetail = (Invoke-Api -Method "GET" -Path "/rest/v1/rentals?id=eq.$rid1&select=duration_units,price_unit,rental_price_snapshot,estimated_amount" -Token $cTok).Body | ConvertFrom-Json
      $u = if (@($rDetail).Count -gt 0) { $rDetail[0].duration_units } else { -1 }
      $est = if (@($rDetail).Count -gt 0) { $rDetail[0].estimated_amount } else { -1 }
      $dupRPass = (Is-Success $rr2) -and ($rid1 -eq $rid2) -and ($u -eq 2 -or $rDetail[0].price_unit -ne "daily")
      Add-Result "4B" "Idempotency" "Duplicate rental returns same UUID & CEIL pricing" $(if ($dupRPass) { "PASS" } else { "FAIL" }) "same=$($rid1 -eq $rid2), units=$u, est=$est"
      [void](Invoke-Api -Method "POST" -Path "/rest/v1/rpc/update_rental_status" -Token $cTok -Body @{ p_rental_id = $rid1; p_new_status = "cancelled" })
    } else {
      Add-Result "4B" "Idempotency" "Duplicate rental request" "FAIL" "HTTP $($rr1.Status) $($rr1.Body)"
    }

    Write-Output ""
    Write-Output "=== 3. Concurrent overlapping equipment rental approvals ==="
    if (-not $owner) {
      Add-Result "3" "Concurrency" "Concurrent overlapping rental approvals" "SKIPPED" "Equipment Owner test account not configured."
    } else {
      $ov1 = Invoke-Api -Method "POST" -Path "/rest/v1/rpc/request_equipment_rental" -Token $cTok -Body @{
        p_equipment_id = $EquipmentId
        p_start_date = "2027-07-01T08:00:00Z"
        p_end_date   = "2027-07-03T08:00:00Z"
        p_fulfillment_method = "delivery"
        p_destination_address = "Overlap Site 1"
        p_idempotency_key = "ps-ov1-$([guid]::NewGuid())"
      }
      $ov2 = Invoke-Api -Method "POST" -Path "/rest/v1/rpc/request_equipment_rental" -Token $cTok -Body @{
        p_equipment_id = $EquipmentId
        p_start_date = "2027-07-02T08:00:00Z"
        p_end_date   = "2027-07-04T08:00:00Z"
        p_fulfillment_method = "pickup"
        p_destination_address = "Overlap Site 2"
        p_idempotency_key = "ps-ov2-$([guid]::NewGuid())"
      }
      if ((Is-Success $ov1) -and (Is-Success $ov2)) {
        $ovId1 = $ov1.Body.Trim('"')
        $ovId2 = $ov2.Body.Trim('"')
        $ovReqs = @(
          @{ Path = "/rest/v1/rpc/update_rental_status"; Token = $owner.Token; Body = @{ p_rental_id = $ovId1; p_new_status = "approved" } },
          @{ Path = "/rest/v1/rpc/update_rental_status"; Token = $owner.Token; Body = @{ p_rental_id = $ovId2; p_new_status = "approved" } }
        )
        $ovRes = Invoke-ParallelPosts -Requests $ovReqs
        $ovOk = @($ovRes | Where-Object { Is-Success $_ })
        $ovConflict = @($ovRes | Where-Object { $_.Body -match "Booking conflict" })
        Add-Result "3" "Concurrency" "Overlapping rental approvals: 1 approved, 1 conflict" $(if ($ovOk.Count -eq 1 -and $ovConflict.Count -eq 1) { "PASS" } else { "FAIL" }) "approved=$($ovOk.Count), conflict=$($ovConflict.Count), raw=$(($ovRes | ForEach-Object { "HTTP $($_.Status) $($_.Body)" }) -join ' | ')"
        [void](Invoke-Api -Method "POST" -Path "/rest/v1/rpc/update_rental_status" -Token $owner.Token -Body @{ p_rental_id = $ovId1; p_new_status = "cancelled" })
        [void](Invoke-Api -Method "POST" -Path "/rest/v1/rpc/update_rental_status" -Token $owner.Token -Body @{ p_rental_id = $ovId2; p_new_status = "cancelled" })
      } else {
        Add-Result "3" "Concurrency" "Create overlapping rentals" "FAIL" "ov1=HTTP $($ov1.Status) $($ov1.Body); ov2=HTTP $($ov2.Status) $($ov2.Body)"
      }
    }
  }

  # --------------------------------------------------------------------------
  # 7. Cross-user record isolation
  # --------------------------------------------------------------------------
  Write-Output ""
  Write-Output "=== 7. Cross-user record isolation ==="
  $otherProfs = Invoke-Api -Method "GET" -Path "/rest/v1/profiles?id=neq.$cUid&select=id" -Token $cTok
  $otherProfCount = if ($otherProfs.Status -eq 200) { @(($otherProfs.Body | ConvertFrom-Json)).Count } else { -1 }
  Add-Result "7-1" "Isolation" "Contractor cannot read other users' profiles" $(if ($otherProfs.Status -eq 200 -and $otherProfCount -eq 0) { "PASS" } else { "FAIL" }) "HTTP $($otherProfs.Status), rows=$otherProfCount"

  if ($SupplierSavedAddressId) {
    $addrIso = Invoke-Api -Method "GET" -Path "/rest/v1/saved_addresses?id=eq.$SupplierSavedAddressId&select=id,formatted_address" -Token $cTok
    $addrCount = if ($addrIso.Status -eq 200) { @(($addrIso.Body | ConvertFrom-Json)).Count } else { -1 }
    Add-Result "7-2" "Isolation" "Contractor cannot read supplier's saved_address" $(if ($addrIso.Status -eq 200 -and $addrCount -eq 0) { "PASS" } else { "FAIL" }) "HTTP $($addrIso.Status), rows=$addrCount"
  }

  if ($owner -and $createdOrderIdForIsolation) {
    $ordIso = Invoke-Api -Method "GET" -Path "/rest/v1/orders?id=eq.$createdOrderIdForIsolation&select=id,total_amount" -Token $owner.Token
    $ordCount = if ($ordIso.Status -eq 200) { @(($ordIso.Body | ConvertFrom-Json)).Count } else { -1 }
    Add-Result "7-3" "Isolation" "Unrelated owner cannot read contractor's order" $(if ($ordIso.Status -eq 200 -and $ordCount -eq 0) { "PASS" } else { "FAIL" }) "HTTP $($ordIso.Status), rows=$ordCount"
  } else {
    Add-Result "7-3" "Isolation" "Unrelated owner cannot read contractor's order" "SKIPPED" "Needs owner account and material fixture."
  }

  if ($supplier -and $createdRentalIdForIsolation) {
    $rentIso = Invoke-Api -Method "GET" -Path "/rest/v1/rentals?id=eq.$createdRentalIdForIsolation&select=id,estimated_amount" -Token $supplier.Token
    $rentCount = if ($rentIso.Status -eq 200) { @(($rentIso.Body | ConvertFrom-Json)).Count } else { -1 }
    Add-Result "7-4" "Isolation" "Unrelated supplier cannot read contractor's rental" $(if ($rentIso.Status -eq 200 -and $rentCount -eq 0) { "PASS" } else { "FAIL" }) "HTTP $($rentIso.Status), rows=$rentCount"
  } else {
    Add-Result "7-4" "Isolation" "Unrelated supplier cannot read contractor's rental" "SKIPPED" "Needs supplier account and equipment fixture."
  }

  if ($PrivateConversationId) {
    $msgIso = Invoke-Api -Method "GET" -Path "/rest/v1/messages?conversation_id=eq.$PrivateConversationId&select=id,body" -Token $cTok
    $msgCount = if ($msgIso.Status -eq 200) { @(($msgIso.Body | ConvertFrom-Json)).Count } else { -1 }
    Add-Result "7-5" "Isolation" "Outsider cannot read private conversation messages" $(if ($msgIso.Status -eq 200 -and $msgCount -eq 0) { "PASS" } else { "FAIL" }) "HTTP $($msgIso.Status), rows=$msgCount"
  } elseif ($supplier -and $owner) {
    $dm = Invoke-Api -Method "POST" -Path "/rest/v1/rpc/get_or_create_direct_conversation" -Token $supplier.Token -Body @{ p_peer_id = $owner.UserId; p_subject = "Isolation Test" }
    if (Is-Success $dm) {
      $dmId = $dm.Body.Trim('"')
      $marker = "Confidential staging check $([guid]::NewGuid().ToString().Substring(0,8))"
      $msgPost = Invoke-Api -Method "POST" -Path "/rest/v1/messages" -Token $supplier.Token -Body @{ conversation_id = $dmId; sender_id = $supplier.UserId; body = $marker }
      $postOk = Is-Success $msgPost
      Add-Result "7-5A" "Chat" "Supplier sends message in direct conversation" $(if ($postOk) { "PASS" } else { "FAIL" }) "HTTP $($msgPost.Status) $($msgPost.Body)"
      if ($postOk) {
        $supRead = Invoke-Api -Method "GET" -Path "/rest/v1/messages?conversation_id=eq.$dmId&select=id,body" -Token $supplier.Token
        $supCount = if ($supRead.Status -eq 200) { @($supRead.Body | ConvertFrom-Json | Where-Object { $_.body -eq $marker }).Count } else { -1 }
        $ownRead = Invoke-Api -Method "GET" -Path "/rest/v1/messages?conversation_id=eq.$dmId&select=id,body" -Token $owner.Token
        $ownCount = if ($ownRead.Status -eq 200) { @($ownRead.Body | ConvertFrom-Json | Where-Object { $_.body -eq $marker }).Count } else { -1 }
        Add-Result "7-5B" "Chat" "Both intended participants can read the message" $(if ($supCount -ge 1 -and $ownCount -ge 1) { "PASS" } else { "FAIL" }) "supplier_matches=$supCount, owner_matches=$ownCount"

        $msgIso = Invoke-Api -Method "GET" -Path "/rest/v1/messages?conversation_id=eq.$dmId&select=id,body" -Token $cTok
        $msgCount = if ($msgIso.Status -eq 200) { @(($msgIso.Body | ConvertFrom-Json)).Count } else { -1 }
        Add-Result "7-5" "Isolation" "Contractor outsider cannot read supplier<->owner DM" $(if ($msgIso.Status -eq 200 -and $msgCount -eq 0) { "PASS" } else { "FAIL" }) "HTTP $($msgIso.Status), rows=$msgCount"
      } else {
        Add-Result "7-5" "Isolation" "Contractor outsider cannot read supplier<->owner DM" "FAIL" "Message creation failed; isolation test not counted as passed."
      }
    } else {
      Add-Result "7-5" "Isolation" "Create supplier<->owner DM" "FAIL" "HTTP $($dm.Status) $($dm.Body)"
    }
  } else {
    Add-Result "7-5" "Isolation" "Private conversation isolation" "SKIPPED" "Needs supplier+owner accounts or PrivateConversationId."
  }

  # --------------------------------------------------------------------------
  # 8. OpenRouteService calculate-route Edge Function verification
  # --------------------------------------------------------------------------
  Write-Output ""
  Write-Output "=== 8. calculate-route Edge Function checks ==="
  $rtNoAuth = Invoke-Api -Method "POST" -Path "/functions/v1/calculate-route" -Body @{ origin_lat = 18.5018; origin_lng = 73.8636; dest_lat = 18.5314; dest_lng = 73.8446 }
  Add-Result "RT-1" "Routing" "Unauthenticated calculate-route rejected (401)" $(if ($rtNoAuth.Status -eq 401) { "PASS" } else { "FAIL" }) "HTTP $($rtNoAuth.Status)"

  $rtValid = Invoke-Api -Method "POST" -Path "/functions/v1/calculate-route" -Token $cTok -Body @{ origin_lat = 18.5018; origin_lng = 73.8636; dest_lat = 18.5314; dest_lng = 73.8446 }
  $rtValidObj = if ($rtValid.Status -eq 200) { $rtValid.Body | ConvertFrom-Json } else { $null }
  $rtValidOk = ($rtValid.Status -eq 200) -and ($null -ne $rtValidObj.road_distance_km) -and ($null -ne $rtValidObj.estimated_duration_minutes) -and (@($rtValidObj.route_geometry).Count -ge 2)
  Add-Result "RT-2" "Routing" "Valid Pune route returns distance, duration & geometry" $(if ($rtValidOk) { "PASS" } else { "FAIL" }) "HTTP $($rtValid.Status), km=$($rtValidObj.road_distance_km), mins=$($rtValidObj.estimated_duration_minutes), pts=$(if ($rtValidObj) { @($rtValidObj.route_geometry).Count } else { 0 })"

  $rtBad = Invoke-Api -Method "POST" -Path "/functions/v1/calculate-route" -Token $cTok -Body @{ origin_lat = 999; origin_lng = 73.8636; dest_lat = 18.5314; dest_lng = 73.8446 }
  Add-Result "RT-3" "Routing" "Invalid coordinates rejected (400)" $(if ($rtBad.Status -eq 400) { "PASS" } else { "FAIL" }) "HTTP $($rtBad.Status)"

  # Suspended account enforcement
  if ($suspended -and $MaterialId -and $MaterialId -notlike "PASTE_*") {
    $sOrd = Invoke-Api -Method "POST" -Path "/rest/v1/rpc/place_material_order" -Token $suspended.Token -Body @{
      p_material_id = $MaterialId; p_quantity = 1; p_fulfillment_method = "pickup"; p_destination_address = "Suspended attempt"
    }
    $sPass = ($sOrd.Status -in @(400, 403)) -and ($sOrd.Body -match "Active authenticated account required")
    Add-Result "SUSP-1" "Suspension" "Suspended user blocked from placing material orders" $(if ($sPass) { "PASS" } else { "FAIL" }) "HTTP $($sOrd.Status) $($sOrd.Body)"
  }
}

Write-Output ""
Write-Output "=== SUMMARY ==="
$results | Format-Table -AutoSize Id, Category, Status, Test
$passCount = @($results | Where-Object Status -eq "PASS").Count
$failCount = @($results | Where-Object Status -eq "FAIL").Count
$skipCount = @($results | Where-Object Status -eq "SKIPPED").Count
Write-Output "Totals -> PASS: $passCount | FAIL: $failCount | SKIPPED: $skipCount"

if ($failCount -gt 0) { exit 1 }

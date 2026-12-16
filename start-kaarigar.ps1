<#
.SYNOPSIS
  Kaarigar One-Command Startup & Multi-Device APK Builder (Windows PowerShell)
.DESCRIPTION
  Checks tools, PostgreSQL (real SELECT 1 query), Express backend (0.0.0.0),
  active Wi-Fi IPv4 address, localhost + LAN /health, Windows Firewall, ADB devices,
  and existing APK API URL match.
  Use -BuildApk to build a release APK with the current laptop LAN IPv4.
  Use -InstallApk to install the release APK on all authorized USB ADB devices.
  Use -UseUsbReverse only if a USB phone is NOT on the same Wi-Fi network.
#>
param(
    [switch]$BuildApk,
    [switch]$InstallApk,
    [switch]$UseUsbReverse
)

$ErrorActionPreference = 'Continue'

$RootDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$ApiDir = Join-Path $RootDir 'kaarigar-api'
$AppDir = Join-Path $RootDir 'kaarigar-app'
$EnvFile = Join-Path $ApiDir '.env'
$PidFile = Join-Path $RootDir '.kaarigar-pids.json'
$BuildMetaFile = Join-Path $RootDir '.kaarigar-build-meta.json'
$ApkPath = Join-Path $AppDir 'build\app\outputs\flutter-apk\app-release.apk'

function Read-DotEnvValue($filePath, $key, $defaultValue) {
    if (-not (Test-Path $filePath)) { return $defaultValue }
    $line = Get-Content $filePath | Where-Object { $_ -match "^\s*$key\s*=" } | Select-Object -First 1
    if (-not $line) { return $defaultValue }
    $val = ($line -split '=', 2)[1].Trim().Trim('"').Trim("'")
    if ([string]::IsNullOrWhiteSpace($val)) { return $defaultValue }
    return $val
}

function Get-AdbPath {
    $cmd = Get-Command adb -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $sdkAdb = Join-Path $env:LOCALAPPDATA 'Android\Sdk\platform-tools\adb.exe'
    if (Test-Path $sdkAdb) { return $sdkAdb }
    return $null
}

function Test-IsAdministrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Invoke-NativeCapture($filePath, $arguments, $workingDir) {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $filePath
    $psi.Arguments = $arguments
    $psi.WorkingDirectory = $workingDir
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true

    $proc = New-Object System.Diagnostics.Process
    $proc.StartInfo = $psi
    [void]$proc.Start()
    $stdout = $proc.StandardOutput.ReadToEnd()
    $stderr = $proc.StandardError.ReadToEnd()
    $proc.WaitForExit()
    return [PSCustomObject]@{
        ExitCode = $proc.ExitCode
        StdOut   = $stdout.Trim()
        StdErr   = $stderr.Trim()
    }
}

function Test-DbReady($apiDir) {
    $res = Invoke-NativeCapture 'node' 'src/utils/checkDb.js' $apiDir
    $ok = ($res.ExitCode -eq 0) -and ($res.StdOut -match 'DB OK')
    return [PSCustomObject]@{
        Ok     = $ok
        Detail = if ($ok) { 'SELECT 1 OK' } elseif ($res.StdErr) { $res.StdErr } else { $res.StdOut }
    }
}

function Test-HealthUrl($url) {
    try {
        $resp = Invoke-WebRequest -Uri $url -TimeoutSec 4 -UseBasicParsing -ErrorAction Stop
        $json = $resp.Content | ConvertFrom-Json
        $ok = ($resp.StatusCode -eq 200) -and ($json.success -eq $true) -and ($json.data.service -eq 'kaarigar-api') -and ($json.data.database -eq 'connected')
        return [PSCustomObject]@{
            Reachable  = $true
            Healthy    = $ok
            StatusCode = $resp.StatusCode
            Data       = $json.data
            Error      = $null
        }
    } catch {
        $code = $null
        if ($_.Exception.Response) {
            try { $code = $_.Exception.Response.StatusCode.value__ } catch {}
        }
        return [PSCustomObject]@{
            Reachable  = ($null -ne $code)
            Healthy    = $false
            StatusCode = $code
            Data       = $null
            Error      = $_.Exception.Message
        }
    }
}

function Get-ActiveLanInfo {
    $excludePattern = 'Loopback|vEthernet|Hyper-V|WSL|VMware|VirtualBox|Bluetooth|Tailscale|ZeroTier|Local Area Connection\*'
    $upAdapters = Get-NetAdapter -ErrorAction SilentlyContinue | Where-Object {
        $_.Status -eq 'Up' -and $_.Name -notmatch $excludePattern -and $_.InterfaceDescription -notmatch $excludePattern
    }
    $defaultRoutes = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Sort-Object RouteMetric
    $profiles = Get-NetConnectionProfile -ErrorAction SilentlyContinue

    $candidates = @()
    foreach ($adapter in $upAdapters) {
        $ips = Get-NetIPAddress -InterfaceIndex $adapter.ifIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object {
            $_.AddressState -eq 'Preferred' -and $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*'
        }
        foreach ($ip in $ips) {
            $hasRoute = $null -ne ($defaultRoutes | Where-Object { $_.InterfaceIndex -eq $adapter.ifIndex } | Select-Object -First 1)
            $isWifi = ($adapter.Name -match 'Wi-Fi|WLAN') -or ($adapter.InterfaceDescription -match 'Wi-Fi|Wireless|WLAN')
            $prof = $profiles | Where-Object { $_.InterfaceIndex -eq $adapter.ifIndex } | Select-Object -First 1
            $priority = 0
            if ($isWifi) { $priority += 100 }
            if ($hasRoute) { $priority += 50 }
            $candidates += [PSCustomObject]@{
                InterfaceAlias  = $adapter.Name
                IpAddress       = $ip.IPAddress
                IsWifi          = $isWifi
                HasDefaultRoute = $hasRoute
                NetworkCategory = if ($prof) { $prof.NetworkCategory.ToString() } else { 'Unknown' }
                ProfileName     = if ($prof) { $prof.Name } else { '' }
                Priority        = $priority
            }
        }
    }
    return ($candidates | Sort-Object Priority -Descending | Select-Object -First 1)
}

function Test-FirewallRule($port) {
    $ruleName = "Kaarigar API Port $port"
    $out = Invoke-NativeCapture 'netsh' "advfirewall firewall show rule name=`"$ruleName`"" $RootDir
    $exists = ($out.ExitCode -eq 0) -and ($out.StdOut -match 'Enabled:\s+Yes')
    return [PSCustomObject]@{
        RuleName = $ruleName
        Exists   = $exists
        Raw      = $out.StdOut
    }
}

$Warnings = @()
Write-Host ""
Write-Host "=== Kaarigar One-Command Startup ===" -ForegroundColor Cyan

# 1. Check required software and configuration
Write-Host "[1/10] Checking required tools and configuration..." -ForegroundColor White
$nodeCheck = Invoke-NativeCapture 'node' '-v' $RootDir
if ($nodeCheck.ExitCode -ne 0) {
    Write-Host "[FAIL] Node.js not found. Install Node.js LTS and reopen PowerShell." -ForegroundColor Red
    exit 1
}
$flutterCmd = Get-Command flutter -ErrorAction SilentlyContinue
if (-not $flutterCmd) {
    Write-Host "[FAIL] Flutter CLI not found in PATH." -ForegroundColor Red
    exit 1
}
if (-not (Test-Path $EnvFile)) {
    Write-Host "[FAIL] Missing kaarigar-api\.env. Copy kaarigar-api\.env.example to kaarigar-api\.env first." -ForegroundColor Red
    exit 1
}
if (-not (Test-Path (Join-Path $ApiDir 'node_modules'))) {
    Write-Host "[FAIL] kaarigar-api\node_modules missing. Run: cd kaarigar-api; npm install" -ForegroundColor Red
    exit 1
}

$BackendPort = [int](Read-DotEnvValue $EnvFile 'PORT' '5000')
$DbUrl = Read-DotEnvValue $EnvFile 'DATABASE_URL' ''
Write-Host "[PASS] Tools ready (Node $($nodeCheck.StdOut), Flutter found, PORT=$BackendPort)" -ForegroundColor Green

$pids = [ordered]@{
    backendPid = $null
    dbPid      = $null
    port       = $BackendPort
    startedAt  = (Get-Date).ToString('o')
}
if (Test-Path $PidFile) {
    try {
        $prev = Get-Content $PidFile -Raw | ConvertFrom-Json
        if ($prev.backendPid -and (Get-Process -Id $prev.backendPid -ErrorAction SilentlyContinue)) {
            $pids.backendPid = $prev.backendPid
        }
        if ($prev.dbPid -and (Get-Process -Id $prev.dbPid -ErrorAction SilentlyContinue)) {
            $pids.dbPid = $prev.dbPid
        }
    } catch {}
}

# 2 & 3. Check PostgreSQL and verify with real SELECT 1 query
Write-Host "[2/10] Checking PostgreSQL connectivity (SELECT 1)..." -ForegroundColor White
$dbResult = Test-DbReady $ApiDir
if (-not $dbResult.Ok) {
    if ($DbUrl -match 'localhost:51214|127\.0\.0\.1:51214') {
        Write-Host "       PostgreSQL not ready yet. Starting local Prisma Postgres (npm run db:local)..." -ForegroundColor Yellow
        $dbProc = Start-Process -FilePath 'powershell.exe' `
            -ArgumentList '-NoExit', '-Command', "Set-Location '$ApiDir'; npm run db:local" `
            -PassThru
        $pids.dbPid = $dbProc.Id

        for ($i = 0; $i -lt 25; $i++) {
            Start-Sleep -Seconds 2
            $dbResult = Test-DbReady $ApiDir
            if ($dbResult.Ok) { break }
        }
    }
}
if (-not $dbResult.Ok) {
    Write-Host "[FAIL] PostgreSQL database query failed: $($dbResult.Detail)" -ForegroundColor Red
    Write-Host "       Fix: Start your PostgreSQL service (or run 'cd kaarigar-api; npm run db:local') and check DATABASE_URL in kaarigar-api\.env." -ForegroundColor Yellow
    exit 1
}
Write-Host "[PASS] PostgreSQL connected (SELECT 1 OK)" -ForegroundColor Green

# 4 & 5. Start Express backend if not already healthy; verify 0.0.0.0 / wildcard listen
Write-Host "[3/10] Checking Express backend on port $BackendPort..." -ForegroundColor White
$localHealth = Test-HealthUrl "http://localhost:$BackendPort/health"
if ($localHealth.Healthy) {
    Write-Host "[PASS] Express backend already healthy on port $BackendPort (kept running; no duplicate started)" -ForegroundColor Green
} else {
    $existingListener = Get-NetTCPConnection -LocalPort $BackendPort -State Listen -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($existingListener) {
        $owner = Get-Process -Id $existingListener.OwningProcess -ErrorAction SilentlyContinue
        Write-Host "[FAIL] Port $BackendPort is already occupied by PID $($existingListener.OwningProcess) ($($owner.ProcessName)), and GET /health failed." -ForegroundColor Red
        Write-Host "       Fix: Stop the conflicting process on port $BackendPort (or run .\stop-kaarigar.ps1 if it is an old Kaarigar instance)." -ForegroundColor Yellow
        exit 1
    }

    Write-Host "       Starting Express backend (npm run dev) on 0.0.0.0:$BackendPort..." -ForegroundColor Yellow
    $apiProc = Start-Process -FilePath 'powershell.exe' `
        -ArgumentList '-NoExit', '-Command', "Set-Location '$ApiDir'; npm run dev" `
        -PassThru
    $pids.backendPid = $apiProc.Id

    for ($i = 0; $i -lt 25; $i++) {
        Start-Sleep -Seconds 1
        $localHealth = Test-HealthUrl "http://localhost:$BackendPort/health"
        if ($localHealth.Healthy) { break }
    }

    if (-not $localHealth.Healthy) {
        Write-Host "[FAIL] Express backend did not pass GET /health within 25s ($($localHealth.Error))." -ForegroundColor Red
        Write-Host "       Check the new backend PowerShell window for startup logs." -ForegroundColor Yellow
        exit 1
    }
    Write-Host "[PASS] Express backend started and healthy (env=$($localHealth.Data.environment))" -ForegroundColor Green
}

# Persist PIDs only for processes started by start-kaarigar.ps1
if ($pids.backendPid -or $pids.dbPid) {
    $pids | ConvertTo-Json | Set-Content -Path $PidFile -Encoding UTF8
}

$listenConns = Get-NetTCPConnection -LocalPort $BackendPort -State Listen -ErrorAction SilentlyContinue
$bindAddrs = @($listenConns | Select-Object -ExpandProperty LocalAddress -Unique)
if ($bindAddrs -contains '0.0.0.0' -or $bindAddrs -contains '::') {
    Write-Host "[PASS] Express listening on all interfaces ($($bindAddrs -join ', '):$BackendPort)" -ForegroundColor Green
} else {
    $Warnings += "Backend is bound to $($bindAddrs -join ', ') instead of 0.0.0.0. Restart backend so Android phones on Wi-Fi can connect."
    Write-Host "[WARN] Backend bound to $($bindAddrs -join ', ') (not 0.0.0.0). Restart kaarigar-api to accept LAN connections." -ForegroundColor Yellow
}

# 6 & 7. Detect active Wi-Fi IPv4 and verify localhost + LAN /health
Write-Host "[4/10] Detecting active laptop Wi-Fi IPv4 address..." -ForegroundColor White
$lan = Get-ActiveLanInfo
$LanApiUrl = $null
if ($lan) {
    $LanApiUrl = "http://$($lan.IpAddress):$BackendPort"
    Write-Host "[PASS] Active LAN interface: $($lan.InterfaceAlias) -> $($lan.IpAddress) (Profile: $($lan.NetworkCategory))" -ForegroundColor Green
    $lanHealth = Test-HealthUrl "$LanApiUrl/health"
    if ($lanHealth.Healthy) {
        Write-Host "[PASS] LAN health check succeeded on laptop ($LanApiUrl/health)" -ForegroundColor Green
    } else {
        $Warnings += "LAN health check failed at $LanApiUrl/health ($($lanHealth.Error))."
        Write-Host "[WARN] LAN health check failed at $LanApiUrl/health ($($lanHealth.Error))" -ForegroundColor Yellow
    }
} else {
    $Warnings += "No active Wi-Fi/LAN IPv4 address detected. Connect your laptop to Wi-Fi or a mobile hotspot."
    Write-Host "[WARN] No active Wi-Fi/Ethernet IPv4 address detected (check Wi-Fi connection)." -ForegroundColor Yellow
}

# 8. Check Windows Firewall & Network Profile
Write-Host "[5/10] Checking Windows Firewall & network profile..." -ForegroundColor White
$fw = Test-FirewallRule $BackendPort
$isAdmin = Test-IsAdministrator
if ($fw.Exists) {
    Write-Host "[PASS] Windows Firewall rule active: $($fw.RuleName)" -ForegroundColor Green
} else {
    if ($isAdmin) {
        try {
            New-NetFirewallRule -DisplayName $fw.RuleName -Direction Inbound -Protocol TCP -LocalPort $BackendPort -Action Allow -Profile Private -ErrorAction Stop | Out-Null
            Write-Host "[PASS] Created Windows Firewall inbound rule '$($fw.RuleName)' (Private profile)" -ForegroundColor Green
        } catch {
            $Warnings += "Could not create firewall rule automatically: $($_.Exception.Message)"
            Write-Host "[WARN] Could not create firewall rule: $($_.Exception.Message)" -ForegroundColor Yellow
        }
    } else {
        $Warnings += "Firewall rule '$($fw.RuleName)' not found. Run Admin PowerShell: New-NetFirewallRule -DisplayName `"$($fw.RuleName)`" -Direction Inbound -Protocol TCP -LocalPort $BackendPort -Action Allow -Profile Private"
        Write-Host "[WARN] Firewall rule '$($fw.RuleName)' not found (Administrator permission required to add it)." -ForegroundColor Yellow
        Write-Host "       Run in Administrator PowerShell:" -ForegroundColor Yellow
        Write-Host "       New-NetFirewallRule -DisplayName `"$($fw.RuleName)`" -Direction Inbound -Protocol TCP -LocalPort $BackendPort -Action Allow -Profile Private" -ForegroundColor Gray
    }
}

if ($lan -and $lan.NetworkCategory -eq 'Public') {
    $Warnings += "Active network '$($lan.ProfileName)' ($($lan.InterfaceAlias)) is set to Public. Switch it to Private so Android phones can reach port $BackendPort."
    Write-Host "[WARN] Wi-Fi '$($lan.ProfileName)' is set to PUBLIC! Private firewall rules will NOT allow phones on a Public profile." -ForegroundColor Yellow
    Write-Host "       Fix (Windows Settings): Settings -> Network & internet -> Wi-Fi -> $($lan.ProfileName) -> Network profile type -> Private" -ForegroundColor Gray
    Write-Host "       Or Admin PowerShell: Set-NetConnectionProfile -InterfaceAlias `"$($lan.InterfaceAlias)`" -NetworkCategory Private" -ForegroundColor Gray
}

# 9. Check connected ADB devices
Write-Host "[6/10] Checking Android devices via ADB..." -ForegroundColor White
$adbPath = Get-AdbPath
$readyDevices = @()
if ($adbPath) {
    $adbOut = Invoke-NativeCapture $adbPath 'devices' $RootDir
    $lines = $adbOut.StdOut -split "`r?`n"
    foreach ($l in $lines) {
        if ($l -match '^(\S+)\s+device$') { $readyDevices += $Matches[1] }
        elseif ($l -match '^(\S+)\s+unauthorized$') {
            $Warnings += "ADB device $($Matches[1]) is unauthorized. Unlock phone and tap Allow."
            Write-Host "[WARN] Device $($Matches[1]) is unauthorized (tap 'Allow USB debugging' on phone)." -ForegroundColor Yellow
        }
    }
    if ($readyDevices.Count -gt 0) {
        Write-Host "[PASS] Connected Android device(s): $($readyDevices -join ', ')" -ForegroundColor Green
        if ($UseUsbReverse) {
            foreach ($dev in $readyDevices) {
                if ($dev -notlike 'emulator-*') {
                    [void](Invoke-NativeCapture $adbPath "-s $dev reverse tcp:$BackendPort tcp:$BackendPort" $RootDir)
                    Write-Host "[PASS] Special-case USB reverse enabled for $dev (tcp:$BackendPort -> tcp:$BackendPort)" -ForegroundColor Green
                }
            }
        }
    } else {
        Write-Host "[INFO] No authorized ADB device connected right now (OK for Wi-Fi-only phones)." -ForegroundColor Cyan
    }
} else {
    Write-Host "[INFO] ADB not found (only needed for USB deployment/debugging)." -ForegroundColor Cyan
}

# 10 & 11. Determine common API URL, check existing APK URL match, and optionally build/install APK
$CommonApiUrl = if ($UseUsbReverse) {
    "http://localhost:$BackendPort"
} elseif ($LanApiUrl) {
    $LanApiUrl
} else {
    "http://localhost:$BackendPort"
}

Write-Host "[7/10] Selected Common API URL: $CommonApiUrl" -ForegroundColor Cyan

if ($BuildApk) {
    if (-not $LanApiUrl -and -not $UseUsbReverse) {
        Write-Host "[FAIL] Cannot build LAN release APK without an active Wi-Fi/LAN IPv4 address." -ForegroundColor Red
        exit 1
    }
    Write-Host "[8/10] Building release APK with API_BASE_URL=$CommonApiUrl..." -ForegroundColor Yellow
    Push-Location $AppDir
    & flutter build apk --release --dart-define="API_BASE_URL=$CommonApiUrl"
    $buildExit = $LASTEXITCODE
    Pop-Location
    if ($buildExit -ne 0 -or -not (Test-Path $ApkPath)) {
        Write-Host "[FAIL] Flutter release APK build failed (exit code $buildExit)." -ForegroundColor Red
        exit 1
    }
    $meta = [ordered]@{
        apiBaseUrl = $CommonApiUrl
        builtAt    = (Get-Date).ToString('o')
        apkPath    = $ApkPath
        mode       = if ($UseUsbReverse) { 'usb-reverse-localhost' } else { 'lan-multi-device' }
    }
    $meta | ConvertTo-Json | Set-Content -Path $BuildMetaFile -Encoding UTF8
    $apkSizeMb = [math]::Round((Get-Item $ApkPath).Length / 1MB, 1)
    Write-Host "[PASS] Release APK built ($apkSizeMb MB): $ApkPath" -ForegroundColor Green
} else {
    Write-Host "[8/10] Checking existing release APK configuration..." -ForegroundColor White
    if (Test-Path $ApkPath) {
        if (Test-Path $BuildMetaFile) {
            try {
                $meta = Get-Content $BuildMetaFile -Raw | ConvertFrom-Json
                if ($meta.apiBaseUrl -eq $CommonApiUrl) {
                    Write-Host "[PASS] Existing release APK matches current API URL ($($meta.apiBaseUrl))" -ForegroundColor Green
                } else {
                    $Warnings += "Existing APK uses $($meta.apiBaseUrl), but current LAN URL is $CommonApiUrl. Run .\start-kaarigar.ps1 -BuildApk to rebuild."
                    Write-Host "[WARN] Existing APK was built for $($meta.apiBaseUrl), NOT $CommonApiUrl!" -ForegroundColor Yellow
                    Write-Host "       Rebuild with: .\start-kaarigar.ps1 -BuildApk" -ForegroundColor Yellow
                }
            } catch {
                Write-Host "[WARN] Existing APK found, but .kaarigar-build-meta.json is unreadable. Rebuild with: .\start-kaarigar.ps1 -BuildApk" -ForegroundColor Yellow
            }
        } else {
            $Warnings += "Existing APK has no recorded API URL metadata (it may use localhost or an old IP). Run .\start-kaarigar.ps1 -BuildApk."
            Write-Host "[WARN] Existing APK found, but its API_BASE_URL was not recorded. Rebuild for current Wi-Fi IP with: .\start-kaarigar.ps1 -BuildApk" -ForegroundColor Yellow
        }
    } else {
        Write-Host "[INFO] No release APK built yet. Run .\start-kaarigar.ps1 -BuildApk when ready to share/install." -ForegroundColor Cyan
    }
}

if ($InstallApk) {
    Write-Host "[9/10] Installing release APK on connected ADB device(s)..." -ForegroundColor White
    if (-not (Test-Path $ApkPath)) {
        Write-Host "[FAIL] APK not found at $ApkPath. Run .\start-kaarigar.ps1 -BuildApk -InstallApk" -ForegroundColor Red
        exit 1
    }
    if ($adbPath -and $readyDevices.Count -gt 0) {
        foreach ($dev in $readyDevices) {
            Write-Host "       Installing on $dev..." -ForegroundColor Yellow
            $inst = Invoke-NativeCapture $adbPath "-s $dev install -r `"$ApkPath`"" $RootDir
            if ($inst.ExitCode -eq 0 -and $inst.StdOut -match 'Success') {
                Write-Host "[PASS] Installed APK on $dev" -ForegroundColor Green
            } else {
                Write-Host "[FAIL] Install failed on $dev : $($inst.StdOut) $($inst.StdErr)" -ForegroundColor Red
            }
        }
    } else {
        Write-Host "[WARN] -InstallApk requested, but no authorized ADB device is connected." -ForegroundColor Yellow
    }
} else {
    Write-Host "[9/10] Skipping automatic APK install (pass -InstallApk to install on connected USB phones)." -ForegroundColor Gray
}

# 12. Final Status Summary
Write-Host ""
Write-Host "[10/10] === Final Startup Summary ===" -ForegroundColor Cyan
Write-Host "  Database:      PostgreSQL connected (SELECT 1 OK)" -ForegroundColor Green
Write-Host "  Backend API:   Running on 0.0.0.0:$BackendPort (http://localhost:$BackendPort/health)" -ForegroundColor Green
Write-Host "  Common URL:    $CommonApiUrl" -ForegroundColor White
if (Test-Path $ApkPath) {
    Write-Host "  APK Location:  $ApkPath" -ForegroundColor White
}
Write-Host ""
Write-Host "  Run on any USB/Wi-Fi phone (same Wi-Fi): cd kaarigar-app; flutter run --dart-define=API_BASE_URL=$CommonApiUrl" -ForegroundColor White
Write-Host "  Build LAN APK for all phones:            .\start-kaarigar.ps1 -BuildApk" -ForegroundColor White
Write-Host "  Verify from phone browser first:         $CommonApiUrl/health" -ForegroundColor White
Write-Host "  Safe stop when done:                     .\stop-kaarigar.ps1" -ForegroundColor Gray

if ($Warnings.Count -gt 0) {
    Write-Host ""
    Write-Host "Status: READY WITH WARNINGS ($($Warnings.Count)) - review warnings above before multi-phone testing:" -ForegroundColor Yellow
    foreach ($w in $Warnings) {
        Write-Host "  - $w" -ForegroundColor Yellow
    }
} else {
    Write-Host ""
    Write-Host "Status: READY (verify $CommonApiUrl/health from a phone browser to confirm Wi-Fi allows device-to-device traffic)." -ForegroundColor Green
}

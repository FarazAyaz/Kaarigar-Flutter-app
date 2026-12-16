<#
.SYNOPSIS
  Kaarigar Preflight Check (Windows PowerShell)
.DESCRIPTION
  Verifies Node.js, Flutter, ADB, PostgreSQL (real SELECT 1 query without
  NativeCommandError on harmless stderr), Express 0.0.0.0 binding, localhost +
  LAN GET /health, Windows Firewall + network profile, APK URL match, and ADB devices.
#>

$ErrorActionPreference = 'Continue'

$RootDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$ApiDir = Join-Path $RootDir 'kaarigar-api'
$AppDir = Join-Path $RootDir 'kaarigar-app'
$EnvFile = Join-Path $ApiDir '.env'
$BuildMetaFile = Join-Path $RootDir '.kaarigar-build-meta.json'
$ApkPath = Join-Path $AppDir 'build\app\outputs\flutter-apk\app-release.apk'

$PassCount = 0
$FailCount = 0
$WarnCount = 0

function Write-Pass($msg) { $script:PassCount++; Write-Host "[PASS] $msg" -ForegroundColor Green }
function Write-Warn($msg, $fix) {
    $script:WarnCount++
    Write-Host "[WARN] $msg" -ForegroundColor Yellow
    if ($fix) { Write-Host "       Fix: $fix" -ForegroundColor Gray }
}
function Write-Fail($msg, $fix) {
    $script:FailCount++
    Write-Host "[FAIL] $msg" -ForegroundColor Red
    if ($fix) { Write-Host "       Fix: $fix" -ForegroundColor Yellow }
}
function Write-Info($msg) { Write-Host "[INFO] $msg" -ForegroundColor Cyan }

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
    return [PSCustomObject]@{ ExitCode = $proc.ExitCode; StdOut = $stdout.Trim(); StdErr = $stderr.Trim() }
}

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
                NetworkCategory = if ($prof) { $prof.NetworkCategory.ToString() } else { 'Unknown' }
                ProfileName     = if ($prof) { $prof.Name } else { '' }
                Priority        = $priority
            }
        }
    }
    return ($candidates | Sort-Object Priority -Descending | Select-Object -First 1)
}

Write-Host ""
Write-Host "=== Kaarigar Preflight Check ===" -ForegroundColor White
Write-Host "Workspace: $RootDir"
Write-Host ""

# 1. Node & npm
$nodeRes = Invoke-NativeCapture 'node' '-v' $RootDir
$npmCmd = Get-Command npm -ErrorAction SilentlyContinue
if ($nodeRes.ExitCode -eq 0 -and $npmCmd) {
    Write-Pass "Node.js ($($nodeRes.StdOut)) and npm installed"
} else {
    Write-Fail "Node.js or npm not found in PATH" "Install Node.js LTS from https://nodejs.org and reopen PowerShell."
}

# 2. Flutter
$flutterCmd = Get-Command flutter -ErrorAction SilentlyContinue
if ($flutterCmd) {
    Write-Pass "Flutter CLI found ($($flutterCmd.Source))"
} else {
    Write-Fail "Flutter CLI not found in PATH" "Add flutter\bin to Windows PATH."
}

# 3. ADB
$adbPath = Get-AdbPath
if ($adbPath) {
    Write-Pass "ADB found ($adbPath)"
} else {
    Write-Warn "ADB not found" "Install Android SDK Platform-Tools if you want USB deployment."
}

# 4. .env & Port
$BackendPort = [int](Read-DotEnvValue $EnvFile 'PORT' '5000')
$DbUrl = Read-DotEnvValue $EnvFile 'DATABASE_URL' ''
if (Test-Path $EnvFile) {
    Write-Pass "Backend .env found (PORT=$BackendPort)"
} else {
    Write-Fail "Missing kaarigar-api\.env" "Copy kaarigar-api\.env.example to kaarigar-api\.env."
}

# 5. PostgreSQL TCP + real Prisma SELECT 1
if ($DbUrl -match '@([^:/]+):(\d+)/') {
    $dbHost = $Matches[1]
    $dbPort = [int]$Matches[2]
    $tcp = Test-NetConnection -ComputerName $dbHost -Port $dbPort -WarningAction SilentlyContinue
    if ($tcp.TcpTestSucceeded) {
        Write-Pass "PostgreSQL port reachable ($dbHost`:$dbPort)"
    } else {
        Write-Fail "PostgreSQL port $dbHost`:$dbPort is unreachable" "Run .\start-kaarigar.ps1 or start PostgreSQL."
    }
} else {
    Write-Fail "Could not parse DATABASE_URL host/port" "Check DATABASE_URL in kaarigar-api\.env."
}

if (Test-Path (Join-Path $ApiDir 'node_modules\@prisma\client')) {
    $dbRes = Invoke-NativeCapture 'node' 'src/utils/checkDb.js' $ApiDir
    if ($dbRes.ExitCode -eq 0 -and $dbRes.StdOut -match 'DB OK') {
        Write-Pass "PostgreSQL connected (SELECT 1 OK)"
    } else {
        $errDetail = if ($dbRes.StdErr) { $dbRes.StdErr } else { $dbRes.StdOut }
        Write-Fail "Database query failed ($errDetail)" "Start PostgreSQL, then run: cd kaarigar-api; npx prisma migrate deploy"
    }
} else {
    Write-Fail "kaarigar-api dependencies not installed" "Run: cd kaarigar-api; npm install; npx prisma generate"
}

# 6. Express listener & localhost /health
$listenConns = Get-NetTCPConnection -LocalPort $BackendPort -State Listen -ErrorAction SilentlyContinue
if (-not $listenConns) {
    Write-Fail "Express backend is not listening on port $BackendPort" "Run .\start-kaarigar.ps1"
} else {
    $addrs = @($listenConns | Select-Object -ExpandProperty LocalAddress -Unique)
    if ($addrs -contains '0.0.0.0' -or $addrs -contains '::') {
        Write-Pass "Express listening on all interfaces ($($addrs -join ', '):$BackendPort)"
    } else {
        Write-Warn "Express listening only on $($addrs -join ', '):$BackendPort (not 0.0.0.0)" "Restart kaarigar-api so Android phones over Wi-Fi can reach it."
    }

    try {
        $r = Invoke-WebRequest -Uri "http://localhost:$BackendPort/health" -TimeoutSec 4 -UseBasicParsing -ErrorAction Stop
        $j = $r.Content | ConvertFrom-Json
        if ($r.StatusCode -eq 200 -and $j.success -eq $true -and $j.data.database -eq 'connected') {
            Write-Pass "Express backend running (env=$($j.data.environment), uptime=$($j.data.uptimeSeconds)s)"
            Write-Pass "Local API health check successful (http://localhost:$BackendPort/health -> $($j.data.databaseQuery))"
        } else {
            Write-Fail "Port $BackendPort responded, but health payload is unhealthy" "Restart kaarigar-api."
        }
    } catch {
        $code = $null
        if ($_.Exception.Response) { try { $code = $_.Exception.Response.StatusCode.value__ } catch {} }
        if ($code -eq 503) {
            Write-Fail "Backend running, but /health returned 503 DB_UNAVAILABLE" "Start PostgreSQL and retry."
        } else {
            Write-Fail "GET http://localhost:$BackendPort/health failed ($($_.Exception.Message))" "Run .\start-kaarigar.ps1"
        }
    }
}

# 7. Active Wi-Fi LAN IPv4, LAN /health & Firewall
$lan = Get-ActiveLanInfo
if ($lan) {
    $lanUrl = "http://$($lan.IpAddress):$BackendPort"
    Write-Pass "Active Wi-Fi/LAN IPv4 detected: $lanUrl ($($lan.InterfaceAlias), Profile=$($lan.NetworkCategory))"
    try {
        $lr = Invoke-WebRequest -Uri "$lanUrl/health" -TimeoutSec 4 -UseBasicParsing -ErrorAction Stop
        if ($lr.StatusCode -eq 200) {
            Write-Pass "LAN health check succeeded on laptop ($lanUrl/health)"
        }
    } catch {
        Write-Fail "LAN health check failed at $lanUrl/health ($($_.Exception.Message))" "Run .\check-lan-kaarigar.ps1"
    }

    $fwOut = Invoke-NativeCapture 'netsh' "advfirewall firewall show rule name=`"Kaarigar API Port $BackendPort`"" $RootDir
    if ($fwOut.ExitCode -eq 0 -and $fwOut.StdOut -match 'Enabled:\s+Yes') {
        Write-Pass "Windows Firewall rule active: Kaarigar API Port $BackendPort"
    } else {
        Write-Warn "Windows Firewall rule 'Kaarigar API Port $BackendPort' not found" "Run Admin PowerShell: .\check-lan-kaarigar.ps1 -FixFirewall"
    }
    if ($lan.NetworkCategory -eq 'Public') {
        Write-Warn "Wi-Fi '$($lan.ProfileName)' is set to Public (Private rules will not apply)" "Switch Wi-Fi network profile to Private in Windows Settings or Admin PowerShell."
    }
} else {
    Write-Warn "No active Wi-Fi/LAN IPv4 address detected" "Connect laptop to Wi-Fi or mobile hotspot for multi-phone testing."
}

# 8. Flutter config & APK URL match
$appConfigFile = Join-Path $AppDir 'lib\core\constants\app_constants.dart'
if (Test-Path $appConfigFile) {
    Write-Pass "Flutter central API configuration found (kaarigar-app\lib\core\constants\app_constants.dart)"
} else {
    Write-Fail "Missing Flutter app_constants.dart" "Run this script from C:\Users\Faraz\Desktop\kaarigar."
}

if (Test-Path $ApkPath) {
    if ((Test-Path $BuildMetaFile) -and $lan) {
        $meta = Get-Content $BuildMetaFile -Raw | ConvertFrom-Json
        $expected = "http://$($lan.IpAddress):$BackendPort"
        if ($meta.apiBaseUrl -eq $expected) {
            Write-Pass "Release APK API URL matches current laptop LAN IP ($expected)"
        } else {
            Write-Warn "Release APK was built for $($meta.apiBaseUrl), current LAN IP is $expected" "Run .\start-kaarigar.ps1 -BuildApk"
        }
    } else {
        Write-Warn "Release APK exists without matching LAN metadata" "Run .\start-kaarigar.ps1 -BuildApk"
    }
} else {
    Write-Info "No release APK built yet (build anytime with .\start-kaarigar.ps1 -BuildApk)."
}

# 9. ADB devices
if ($adbPath) {
    $adbRes = Invoke-NativeCapture $adbPath 'devices' $RootDir
    $ready = @($adbRes.StdOut -split "`r?`n" | Where-Object { $_ -match '^\S+\s+device$' })
    $unauth = @($adbRes.StdOut -split "`r?`n" | Where-Object { $_ -match '^\S+\s+unauthorized$' })
    if ($ready.Count -gt 0) {
        Write-Pass "Android device(s) connected: $((($ready | ForEach-Object { ($_ -split '\s+')[0] })) -join ', ')"
    } elseif ($unauth.Count -gt 0) {
        Write-Fail "Android device unauthorized" "Unlock phone and tap Allow on USB debugging popup."
    } else {
        Write-Info "No ADB device connected via USB (OK for Wi-Fi-only phones)."
    }
}

Write-Host ""
Write-Host "Summary: $PassCount passed, $WarnCount warnings, $FailCount failed." -ForegroundColor $(if ($FailCount -gt 0) { 'Red' } elseif ($WarnCount -gt 0) { 'Yellow' } else { 'Green' })
if ($FailCount -gt 0) { exit 1 } else { exit 0 }

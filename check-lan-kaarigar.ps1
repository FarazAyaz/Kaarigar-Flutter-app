<#
.SYNOPSIS
  Kaarigar LAN, Multi-Device & Windows Firewall Diagnostics (Windows PowerShell)
.DESCRIPTION
  Diagnoses Wi-Fi adapters, Express 0.0.0.0 binding, LAN /health reachability,
  Windows Firewall inbound rule, Wi-Fi Public/Private profile, and APK IP match.
  Run with -FixFirewall in Administrator PowerShell to safely add/update the
  Private-profile inbound rule for Kaarigar (never disables Windows Firewall).
#>
param(
    [switch]$FixFirewall,
    [switch]$SetPrivateProfile
)

$ErrorActionPreference = 'Continue'

$RootDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$ApiDir = Join-Path $RootDir 'kaarigar-api'
$EnvFile = Join-Path $ApiDir '.env'
$BuildMetaFile = Join-Path $RootDir '.kaarigar-build-meta.json'

function Read-DotEnvValue($filePath, $key, $defaultValue) {
    if (-not (Test-Path $filePath)) { return $defaultValue }
    $line = Get-Content $filePath | Where-Object { $_ -match "^\s*$key\s*=" } | Select-Object -First 1
    if (-not $line) { return $defaultValue }
    $val = ($line -split '=', 2)[1].Trim().Trim('"').Trim("'")
    if ([string]::IsNullOrWhiteSpace($val)) { return $defaultValue }
    return $val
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
    return [PSCustomObject]@{ ExitCode = $proc.ExitCode; StdOut = $stdout.Trim(); StdErr = $stderr.Trim() }
}

$Port = [int](Read-DotEnvValue $EnvFile 'PORT' '5000')
$RuleName = "Kaarigar API Port $Port"
$IsAdmin = Test-IsAdministrator

Write-Host ""
Write-Host "=== Kaarigar LAN & Firewall Diagnostics (Port $Port) ===" -ForegroundColor Cyan

# 1. Inspect network adapters & detect active Wi-Fi IPv4
$excludePattern = 'Loopback|vEthernet|Hyper-V|WSL|VMware|VirtualBox|Bluetooth|Tailscale|ZeroTier|Local Area Connection\*'
$allAdapters = Get-NetAdapter -ErrorAction SilentlyContinue
$disconnected = @($allAdapters | Where-Object { $_.Status -ne 'Up' -and $_.Name -notmatch $excludePattern })
if ($disconnected.Count -gt 0) {
    Write-Host "[INFO] Disconnected/inactive adapters ignored: $((($disconnected | Select-Object -ExpandProperty Name)) -join ', ')" -ForegroundColor Gray
}

$apipaIps = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue | Where-Object { $_.IPAddress -like '169.254.*' }
if ($apipaIps) {
    Write-Host "[INFO] Link-local (169.254.x.x) addresses ignored: $((($apipaIps | Select-Object -ExpandProperty IPAddress)) -join ', ')" -ForegroundColor Gray
}

$upAdapters = $allAdapters | Where-Object {
    $_.Status -eq 'Up' -and $_.Name -notmatch $excludePattern -and $_.InterfaceDescription -notmatch $excludePattern
}
$defaultRoutes = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Sort-Object RouteMetric
$profiles = Get-NetConnectionProfile -ErrorAction SilentlyContinue

$lanCandidates = @()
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
        $lanCandidates += [PSCustomObject]@{
            InterfaceAlias  = $adapter.Name
            IpAddress       = $ip.IPAddress
            IsWifi          = $isWifi
            NetworkCategory = if ($prof) { $prof.NetworkCategory.ToString() } else { 'Unknown' }
            ProfileName     = if ($prof) { $prof.Name } else { '' }
            Priority        = $priority
        }
    }
}

$lan = $lanCandidates | Sort-Object Priority -Descending | Select-Object -First 1
if (-not $lan) {
    Write-Host "[FAIL] No valid active Wi-Fi/LAN IPv4 address found." -ForegroundColor Red
    Write-Host "       Connect your laptop to Wi-Fi or a mobile hotspot, then rerun .\check-lan-kaarigar.ps1." -ForegroundColor Yellow
    exit 1
}

$LanUrl = "http://$($lan.IpAddress):$Port"
Write-Host "[PASS] Active LAN IPv4: $LanUrl (Adapter: $($lan.InterfaceAlias), Network: $($lan.ProfileName), Profile: $($lan.NetworkCategory))" -ForegroundColor Green

# 2. Check Express listener binding (0.0.0.0 vs 127.0.0.1)
$conns = Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue
if (-not $conns) {
    Write-Host "[FAIL] Nothing is listening on port $Port. Start Kaarigar first with .\start-kaarigar.ps1" -ForegroundColor Red
} else {
    $bindAddrs = @($conns | Select-Object -ExpandProperty LocalAddress -Unique)
    if ($bindAddrs -contains '0.0.0.0' -or $bindAddrs -contains '::') {
        Write-Host "[PASS] Backend listening on all interfaces ($($bindAddrs -join ', '):$Port)" -ForegroundColor Green
    } else {
        Write-Host "[FAIL] Backend listening ONLY on $($bindAddrs -join ', '):$Port. Android phones cannot reach 127.0.0.1!" -ForegroundColor Red
        Write-Host "       Ensure HOST=0.0.0.0 (default) in kaarigar-api and restart backend." -ForegroundColor Yellow
    }
}

# 3. Verify TCP & HTTP /health over LAN interface from laptop
$tcpLan = Test-NetConnection -ComputerName $lan.IpAddress -Port $Port -WarningAction SilentlyContinue
if ($tcpLan.TcpTestSucceeded) {
    Write-Host "[PASS] TCP port $Port reachable on LAN IP $($lan.IpAddress)" -ForegroundColor Green
} else {
    Write-Host "[FAIL] TCP port $Port NOT reachable on $($lan.IpAddress)" -ForegroundColor Red
}

try {
    $resp = Invoke-WebRequest -Uri "$LanUrl/health" -TimeoutSec 4 -UseBasicParsing -ErrorAction Stop
    $json = $resp.Content | ConvertFrom-Json
    if ($resp.StatusCode -eq 200 -and $json.data.database -eq 'connected') {
        Write-Host "[PASS] Laptop-side LAN health check passed ($LanUrl/health -> $($json.data.databaseQuery))" -ForegroundColor Green
    } else {
        Write-Host "[FAIL] LAN /health responded with unhealthy status." -ForegroundColor Red
    }
} catch {
    Write-Host "[FAIL] LAN HTTP health check failed ($($_.Exception.Message))" -ForegroundColor Red
}

# 4. Windows Firewall & Private/Public profile check
$fwShow = Invoke-NativeCapture 'netsh' "advfirewall firewall show rule name=`"$RuleName`"" $RootDir
$fwExists = ($fwShow.ExitCode -eq 0) -and ($fwShow.StdOut -match 'Enabled:\s+Yes')

if ($fwExists) {
    Write-Host "[PASS] Firewall rule active: $RuleName" -ForegroundColor Green
} else {
    if ($FixFirewall) {
        if (-not $IsAdmin) {
            Write-Host "[FAIL] -FixFirewall requires Administrator PowerShell (right-click PowerShell -> Run as Administrator)." -ForegroundColor Red
        } else {
            New-NetFirewallRule -DisplayName $RuleName -Direction Inbound -Protocol TCP -LocalPort $Port -Action Allow -Profile Private | Out-Null
            Write-Host "[PASS] Created Windows Firewall inbound rule '$RuleName' (TCP $Port, Private profile)." -ForegroundColor Green
        }
    } else {
        Write-Host "[WARN] Windows Firewall rule '$RuleName' is missing." -ForegroundColor Yellow
        Write-Host "       Run in Administrator PowerShell:" -ForegroundColor Gray
        Write-Host "       .\check-lan-kaarigar.ps1 -FixFirewall" -ForegroundColor White
    }
}

if ($lan.NetworkCategory -eq 'Public') {
    if ($SetPrivateProfile -and $IsAdmin) {
        Set-NetConnectionProfile -InterfaceAlias $lan.InterfaceAlias -NetworkCategory Private
        Write-Host "[PASS] Switched '$($lan.ProfileName)' ($($lan.InterfaceAlias)) from Public to Private." -ForegroundColor Green
    } else {
        Write-Host "[WARN] Wi-Fi '$($lan.ProfileName)' is currently PUBLIC!" -ForegroundColor Yellow
        Write-Host "       Windows blocks inbound LAN requests on Public Wi-Fi even when a Private firewall rule exists." -ForegroundColor Yellow
        Write-Host "       Fix: Settings -> Network & internet -> Wi-Fi -> $($lan.ProfileName) -> Private network" -ForegroundColor Gray
        Write-Host "       Or Admin PowerShell: .\check-lan-kaarigar.ps1 -FixFirewall -SetPrivateProfile" -ForegroundColor White
    }
} else {
    Write-Host "[PASS] Wi-Fi network profile is $($lan.NetworkCategory)" -ForegroundColor Green
}

# 5. Check APK metadata match
if (Test-Path $BuildMetaFile) {
    $meta = Get-Content $BuildMetaFile -Raw | ConvertFrom-Json
    if ($meta.apiBaseUrl -eq $LanUrl) {
        Write-Host "[PASS] Last built release APK matches current LAN URL ($LanUrl)" -ForegroundColor Green
    } else {
        Write-Host "[WARN] Last built APK uses $($meta.apiBaseUrl), but your current LAN IP is $LanUrl." -ForegroundColor Yellow
        Write-Host "       Rebuild APK with: .\start-kaarigar.ps1 -BuildApk" -ForegroundColor White
    }
}

# 6. Honest notice about client isolation / physical phone check
Write-Host ""
Write-Host "IMPORTANT (Multi-Phone & Router Client Isolation Check):" -ForegroundColor Cyan
Write-Host "  Passing laptop-side checks does NOT prove Android phones can reach your laptop yet." -ForegroundColor White
Write-Host "  1. Connect each Android phone to the SAME Wi-Fi ('$($lan.ProfileName)') or mobile hotspot." -ForegroundColor White
Write-Host "  2. Open this URL in the phone's Chrome browser:" -ForegroundColor White
Write-Host "     $LanUrl/health" -ForegroundColor Green
Write-Host "  3. If the phone browser times out while laptop /health works:" -ForegroundColor White
Write-Host "     - Confirm Wi-Fi profile is Private and '$RuleName' is allowed." -ForegroundColor Gray
Write-Host "     - University/public Wi-Fi often enables AP/Client Isolation (blocking phone-to-laptop traffic)." -ForegroundColor Gray
Write-Host "       Switch both laptop and phones to your own phone's Mobile Hotspot and rerun .\start-kaarigar.ps1 -BuildApk." -ForegroundColor Gray

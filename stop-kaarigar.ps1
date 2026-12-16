<#
.SYNOPSIS
  Safe Shutdown Script for Kaarigar Services (Windows PowerShell)
.DESCRIPTION
  Stops ONLY the Kaarigar backend and local Prisma Postgres processes recorded
  in .kaarigar-pids.json by start-kaarigar.ps1. Never terminates unrelated
  Node.js apps or system PostgreSQL services used by other projects.
#>

$ErrorActionPreference = 'Continue'
$RootDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$PidFile = Join-Path $RootDir '.kaarigar-pids.json'

function Stop-ProcessTreeSafely($parentId, $label) {
    if (-not $parentId) { return }
    $proc = Get-CimInstance Win32_Process -Filter "ProcessId = $parentId" -ErrorAction SilentlyContinue
    if (-not $proc) {
        Write-Host "[INFO] $label (PID $parentId) is already stopped." -ForegroundColor Gray
        return
    }
    $cmdLine = [string]$proc.CommandLine
    if ($cmdLine -and ($cmdLine -notmatch 'kaarigar-api|prisma|nodemon|src[/\\]server\.js')) {
        Write-Host "[SKIP] PID $parentId does not appear to be a Kaarigar process ($($proc.Name)); leaving it untouched." -ForegroundColor Yellow
        return
    }

    $children = Get-CimInstance Win32_Process -Filter "ParentProcessId = $parentId" -ErrorAction SilentlyContinue
    foreach ($child in $children) {
        Stop-ProcessTreeSafely $child.ProcessId "$label child ($($child.Name))"
    }
    Stop-Process -Id $parentId -Force -ErrorAction SilentlyContinue
    Write-Host "[OK] Stopped $label (PID $parentId)." -ForegroundColor Green
}

Write-Host ""
Write-Host "=== Safe Shutdown of Kaarigar Services ===" -ForegroundColor Cyan

if (-not (Test-Path $PidFile)) {
    Write-Host "[INFO] No .kaarigar-pids.json found (no background windows recorded by start-kaarigar.ps1)." -ForegroundColor Yellow
    Write-Host "       Unrelated Node.js apps and system PostgreSQL services were NOT touched." -ForegroundColor Gray
    exit 0
}

try {
    $pids = Get-Content $PidFile -Raw | ConvertFrom-Json
    if ($pids.backendPid) {
        Stop-ProcessTreeSafely ([int]$pids.backendPid) 'Kaarigar Express Backend'
    }
    if ($pids.dbPid) {
        Stop-ProcessTreeSafely ([int]$pids.dbPid) 'Kaarigar Local Prisma Postgres'
    }
} catch {
    Write-Host "[WARN] Could not parse .kaarigar-pids.json: $($_.Exception.Message)" -ForegroundColor Yellow
}

Remove-Item $PidFile -Force -ErrorAction SilentlyContinue
Write-Host "Done. Only Kaarigar processes started by start-kaarigar.ps1 were stopped." -ForegroundColor White

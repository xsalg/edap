param(
    [switch]$DryRun
)

$ErrorActionPreference = "Stop"

$root = (Resolve-Path $PSScriptRoot).Path
$backendDir = Join-Path $root "edap-backend"
$adminDir = Join-Path $root "edap-vue-admin"
$dashboardDir = Join-Path $root "edap-vue-dashboard"
$venvPython = Join-Path $root ".venv\Scripts\python.exe"

function Assert-Directory {
    param(
        [string]$PathValue
    )

    if (-not (Test-Path -LiteralPath $PathValue -PathType Container)) {
        throw "Missing directory: $PathValue"
    }
}

function Test-ListeningPort {
    param(
        [int]$Port
    )

    return [bool](Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction SilentlyContinue)
}

function Start-ServiceWindow {
    param(
        [int]$Port,
        [string]$Title,
        [string]$Directory,
        [string]$CommandLine
    )

    if (Test-ListeningPort -Port $Port) {
        Write-Host "[SKIP] Port $Port is already listening. $Title"
        return
    }

    $argumentLine = "cd /d `"$Directory`" && $CommandLine"

    if ($DryRun) {
        Write-Host "[DRY ] cmd.exe /k $argumentLine"
        return
    }

    Write-Host "[START] $Title"
    Start-Process -FilePath "cmd.exe" -WorkingDirectory $Directory -ArgumentList "/k", $argumentLine
}

Assert-Directory -PathValue $backendDir
Assert-Directory -PathValue $adminDir
Assert-Directory -PathValue $dashboardDir

if (Test-Path -LiteralPath $venvPython -PathType Leaf) {
    $pythonExe = $venvPython
} else {
    $pythonExe = (Get-Command python -ErrorAction Stop).Source
}

$null = Get-Command "npm.cmd" -ErrorAction Stop

Write-Host "Root: $root"
Write-Host ""

Start-ServiceWindow -Port 5000 -Title "EDAP Backend :5000" -Directory $backendDir -CommandLine "`"$pythonExe`" main.py"
Start-ServiceWindow -Port 3000 -Title "EDAP Admin :3000" -Directory $adminDir -CommandLine "npm.cmd run dev -- --host 127.0.0.1 --port 3000"
Start-ServiceWindow -Port 8080 -Title "EDAP Dashboard :8080" -Directory $dashboardDir -CommandLine "npm.cmd run dev -- --host 127.0.0.1 --port 8080"

Write-Host ""
Write-Host "Admin     http://127.0.0.1:3000"
Write-Host "Dashboard http://127.0.0.1:8080"
Write-Host "Backend   http://127.0.0.1:5000"
Write-Host ""
Write-Host "Use Ctrl+C in each service window to stop it."

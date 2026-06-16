param(
    [string]$StatDate = (Get-Date -Format "yyyy-MM-dd")
)

$ErrorActionPreference = "Stop"

$Root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$Toolkit = Join-Path $Root "scripts\edap-toolkit.ps1"
$LogDir = Join-Path $Root "logs"
$LogFile = Join-Path $LogDir ("offline-" + $StatDate + ".log")

if (-not (Test-Path -LiteralPath $LogDir -PathType Container)) {
    New-Item -ItemType Directory -Path $LogDir | Out-Null
}

if (-not (Test-Path -LiteralPath $Toolkit -PathType Leaf)) {
    throw "Missing toolkit script: $Toolkit"
}

"[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] Start OfflineApp for $StatDate" | Tee-Object -FilePath $LogFile -Append

$TempOut = Join-Path $LogDir ("offline-" + $StatDate + ".stdout.tmp.log")
$TempErr = Join-Path $LogDir ("offline-" + $StatDate + ".stderr.tmp.log")

try {
    $process = Start-Process -FilePath "powershell.exe" `
        -ArgumentList @("-ExecutionPolicy", "Bypass", "-File", $Toolkit, "-Action", "rerun-offline", "-StartDate", $StatDate) `
        -NoNewWindow `
        -Wait `
        -PassThru `
        -RedirectStandardOutput $TempOut `
        -RedirectStandardError $TempErr

    if (Test-Path -LiteralPath $TempOut -PathType Leaf) {
        Get-Content -LiteralPath $TempOut | Tee-Object -FilePath $LogFile -Append
        Remove-Item -LiteralPath $TempOut -Force
    }
    if (Test-Path -LiteralPath $TempErr -PathType Leaf) {
        Get-Content -LiteralPath $TempErr | Tee-Object -FilePath $LogFile -Append
        Remove-Item -LiteralPath $TempErr -Force
    }

    if ($process.ExitCode -ne 0) {
        throw "OfflineApp exited with code $($process.ExitCode)"
    }

    "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] OfflineApp completed for $StatDate" |
        Tee-Object -FilePath $LogFile -Append
} catch {
    "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] OfflineApp failed: $($_.Exception.Message)" |
        Tee-Object -FilePath $LogFile -Append
    throw
}

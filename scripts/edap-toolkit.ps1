param(
    [ValidateSet(
        "init-db",
        "reset-admin",
        "start-services",
        "stop-services",
        "reset-runtime",
        "restart-streaming",
        "generate-batch",
        "load-dwd-batch",
        "backfill-realtime",
        "send-sample",
        "send-batch",
        "rerun-offline",
        "verify",
        "clean-bad-windows"
    )]
    [string]$Action,
    [string]$StartDate,
    [string]$EndDate,
    [string[]]$BadWindows = @("2026-05-17 15:50:00", "2026-05-17 16:00:00", "2026-05-17 16:05:00"),
    [int]$AllCount = 2000,
    [int]$Seed = 20260518
)

$ErrorActionPreference = "Stop"

$Root = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$BackendDir = Join-Path $Root "edap-backend"
$AnalysisDir = Join-Path $Root "edap-data-analysis"
$DataDir = Join-Path $Root "data-generator"
$VenvPython = Join-Path $Root ".venv\Scripts\python.exe"
$SystemPython = "D:\python\python.exe"
$SchemaFile = Join-Path $Root "database\schema.sql"
$StreamingOutLog = Join-Path $Root "streaming-app.out.log"
$StreamingErrLog = Join-Path $Root "streaming-app.err.log"

function Require-File($PathValue) {
    if (-not (Test-Path -LiteralPath $PathValue -PathType Leaf)) {
        throw "Missing file: $PathValue"
    }
}

function Require-Directory($PathValue) {
    if (-not (Test-Path -LiteralPath $PathValue -PathType Container)) {
        throw "Missing directory: $PathValue"
    }
}

function Invoke-PythonInline {
    param(
        [string]$PythonExe,
        [string]$Script
    )
    $Script | & $PythonExe -
}

function Get-StreamingProcess {
    Get-CimInstance Win32_Process |
        Where-Object { $_.Name -eq "java.exe" -and $_.CommandLine -like "*com.edap.streaming.StreamingApp*" }
}

function Build-AnalysisClasspath {
    Push-Location $AnalysisDir
    try {
        & mvn.cmd --% -q dependency:build-classpath -Dmdep.outputFile=target\classpath.txt | Out-Null
        $dependencyCp = (Get-Content (Join-Path $AnalysisDir "target\classpath.txt") -Raw).Trim()
        return (Join-Path $AnalysisDir "target\classes") + ";" + $dependencyCp
    } finally {
        Pop-Location
    }
}

function Invoke-OfflineApp {
    param(
        [string[]]$ArgsList
    )
    Push-Location $AnalysisDir
    try {
        & mvn.cmd -q -DskipTests package | Out-Null
        $fullCp = Build-AnalysisClasspath
        & "D:\javaJDK\bin\java.exe" -cp $fullCp com.edap.offline.OfflineApp @ArgsList
    } finally {
        Pop-Location
    }
}

function Initialize-Database {
    Require-File $SchemaFile
    $script = @"
from pathlib import Path
import pymysql

schema_path = Path(r"$SchemaFile")
sql = schema_path.read_text(encoding="utf-8")
conn = pymysql.connect(host="localhost", port=3306, user="root", password="123456", charset="utf8mb4", autocommit=True)
try:
    with conn.cursor() as cur:
        for statement in sql.split(';'):
            stmt = statement.strip()
            if not stmt or stmt.startswith('DELIMITER') or stmt.startswith('CREATE PROCEDURE') or stmt.startswith('END //'):
                continue
            cur.execute(stmt)
    print("SCHEMA_APPLIED")
finally:
    conn.close()
"@
    Invoke-PythonInline -PythonExe $VenvPython -Script $script
}

function Reset-Admin {
    $script = @"
from flask_bcrypt import Bcrypt
import pymysql

b = Bcrypt()
hash_value = b.generate_password_hash("admin123").decode("utf-8")
conn = pymysql.connect(host="localhost", port=3306, user="root", password="123456", database="business_db", charset="utf8mb4", autocommit=True)
try:
    with conn.cursor() as cur:
        cur.execute("UPDATE sys_user SET password_hash=%s, status=1 WHERE username='admin'", (hash_value,))
        print("ADMIN_UPDATED", cur.rowcount)
finally:
    conn.close()
"@
    Invoke-PythonInline -PythonExe $SystemPython -Script $script
}

function Start-Services {
    & (Join-Path $Root "start-edap-all.ps1")
}

function Stop-Services {
    $streaming = Get-StreamingProcess
    if ($streaming) {
        $streaming | ForEach-Object {
            Stop-Process -Id $_.ProcessId -Force -ErrorAction SilentlyContinue
            Write-Host "[STOP] StreamingApp PID=$($_.ProcessId)"
        }
    }

    foreach ($port in 5000, 3000, 8080) {
        $listening = Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($listening) {
            Stop-Process -Id $listening.OwningProcess -Force -ErrorAction SilentlyContinue
            Write-Host "[STOP] Port $port PID=$($listening.OwningProcess)"
        }
    }
}

function Restart-Streaming {
    Push-Location $AnalysisDir
    try {
        & mvn.cmd -q -DskipTests package | Out-Null
        $existing = Get-StreamingProcess
        if ($existing) {
            $existing | ForEach-Object { Stop-Process -Id $_.ProcessId -Force }
            Start-Sleep -Seconds 3
        }
        Remove-Item -LiteralPath $StreamingOutLog -Force -ErrorAction SilentlyContinue
        Remove-Item -LiteralPath $StreamingErrLog -Force -ErrorAction SilentlyContinue
        $args = @("-q", "-DskipTests", "org.codehaus.mojo:exec-maven-plugin:3.5.0:java", "-Dexec.mainClass=com.edap.streaming.StreamingApp")
        Start-Process -FilePath "mvn.cmd" -WorkingDirectory $AnalysisDir -ArgumentList $args -RedirectStandardOutput $StreamingOutLog -RedirectStandardError $StreamingErrLog -WindowStyle Hidden
        Start-Sleep -Seconds 15
        Get-StreamingProcess | Select-Object ProcessId, CommandLine | Format-List
    } finally {
        Pop-Location
    }
}

function Reset-Runtime {
    Stop-Services
    foreach ($path in @($StreamingOutLog, $StreamingErrLog)) {
        if (Test-Path -LiteralPath $path) {
            Remove-Item -LiteralPath $path -Force
            Write-Host "[CLEAN] $path"
        }
    }
}

function Send-SampleMessages {
    & $VenvPython (Join-Path $DataDir "send_verified_messages.py")
}

function Generate-BatchMessages {
    & $VenvPython (Join-Path $DataDir "generate_mock_data.py") --all-count $AllCount --seed $Seed --output (Join-Path $DataDir "data")
}

function Load-DwdBatch {
    & $VenvPython (Join-Path $DataDir "import_to_dwd.py") --truncate --batch-size 500
}

function Send-BatchMessages {
    & $VenvPython (Join-Path $DataDir "send_to_kafka.py") --batch-size 200 --pause-ms 100
}

function Clean-BadWindows {
    param(
        [string[]]$Windows
    )
    $joined = ($Windows | ForEach-Object { "'$_'" }) -join ", "
    $script = @"
import pymysql

windows = [$joined]
config = dict(host="localhost", port=3306, user="root", password="123456", database="realtime_db", charset="utf8mb4", autocommit=False)
conn = pymysql.connect(**config)
try:
    with conn.cursor() as cur:
        for table in ["real_time_hot_products","real_time_region_sales","real_time_category_pv","real_time_category_uv","real_time_conversion_funnel","real_time_channel_stats"]:
            for window in windows:
                cur.execute(f"DELETE FROM {table} WHERE window_time = %s", (window,))
                print(table, window, cur.rowcount)
        for window in windows:
            cur.execute("DELETE FROM real_time_sales_summary WHERE window_start = %s", (window,))
            print("real_time_sales_summary", window, cur.rowcount)
            cur.execute("DELETE FROM real_time_user_activity WHERE window_time = %s", (window,))
            print("real_time_user_activity", window, cur.rowcount)
    conn.commit()
    print("CLEAN_WINDOWS_OK")
finally:
    conn.close()
"@
    Invoke-PythonInline -PythonExe $VenvPython -Script $script
}

function Verify-Endpoints {
    $script = @"
import json
import requests

base = "http://127.0.0.1:5000/api/v1"
login = requests.post(base + "/auth/login", json={"username":"admin","password":"admin123"}, timeout=15)
print("LOGIN", login.status_code)
login.raise_for_status()
token = login.json()["data"]["accessToken"]
headers = {"Authorization": f"Bearer {token}"}

for path in [
    "/realtime/sales-summary",
    "/realtime/region-sales",
    "/realtime/conversion-funnel",
    "/realtime/hot-products",
    "/realtime/category-stats",
    "/offline/daily-report",
    "/offline/user-retention",
    "/offline/product-sales?limit=5",
    "/offline/rfm-analysis",
]:
    resp = requests.get(base + path, headers=headers, timeout=20)
    print(path, resp.status_code)
    print(json.dumps(resp.json(), ensure_ascii=False, indent=2)[:2000])
"@
    Invoke-PythonInline -PythonExe $VenvPython -Script $script
}

Require-Directory $BackendDir
Require-Directory $AnalysisDir
Require-Directory $DataDir
Require-File $VenvPython
Require-File $SystemPython

switch ($Action) {
    "init-db" { Initialize-Database; break }
    "reset-admin" { Reset-Admin; break }
    "start-services" { Start-Services; break }
    "stop-services" { Stop-Services; break }
    "reset-runtime" { Reset-Runtime; break }
    "restart-streaming" { Restart-Streaming; break }
    "generate-batch" { Generate-BatchMessages; break }
    "load-dwd-batch" { Load-DwdBatch; break }
    "backfill-realtime" {
        if ($StartDate -and $EndDate) {
            Invoke-OfflineApp -ArgsList @($StartDate, $EndDate)
        } elseif ($StartDate) {
            Invoke-OfflineApp -ArgsList @($StartDate)
        } else {
            throw "backfill-realtime requires -StartDate, optionally -EndDate"
        }
        break
    }
    "send-sample" { Send-SampleMessages; break }
    "send-batch" { Send-BatchMessages; break }
    "clean-bad-windows" { Clean-BadWindows -Windows $BadWindows; break }
    "rerun-offline" {
        if ($StartDate -and $EndDate) {
            Invoke-OfflineApp -ArgsList @($StartDate, $EndDate)
        } elseif ($StartDate) {
            Invoke-OfflineApp -ArgsList @($StartDate)
        } else {
            throw "rerun-offline requires -StartDate, optionally -EndDate"
        }
        break
    }
    "verify" { Verify-Endpoints; break }
    default { throw "Unsupported action: $Action" }
}

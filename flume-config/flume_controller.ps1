#===============================================================================
# 电商实时数据分析平台 - 一键启停脚本 (Windows PowerShell)
# 【仅供测试使用】
#
# 功能:
#   1. 启动/关闭模拟数据生成 (Python -> Kafka)
#   2. 启动/关闭 Flume 数据采集
#
# 使用方法:
#   .\flume_controller.ps1 start    # 启动所有服务
#   .\flume_controller.ps1 stop     # 停止所有服务
#   .\flume_controller.ps1 status  # 查看服务状态
#   .\flume_controller.ps1 restart  # 重启所有服务
#
#===============================================================================

# ==================== 配置区 ====================

$KAFKA_BOOTSTRAP_SERVERS = "node1:9092"
$KAFKA_TOPIC_USER_BEHAVIOR = "user_behavior"
$KAFKA_TOPIC_ORDERS = "orders"

$FLUME_HOME = "C:\flume"
$FLUME_CONF_DIR = "$FLUME_HOME\conf"
$FLUME_AGENT_NAME = "all-data-agent"
$FLUME_CONFIG_FILE = "flume-all-in-one.properties"

# 数据文件路径 - 实际数据目录
$SCRIPT_DIR = $PSScriptRoot
$DATA_DIR = "/export/data/mock_data_BD2"

$PYTHON_SCRIPT = "$SCRIPT_DIR\send_data_to_kafka.py"

$LOG_DIR = "$PSScriptRoot\logs"
$PID_DIR = "$PSScriptRoot\pids"

# 创建必要目录
if (-not (Test-Path $LOG_DIR)) { New-Item -ItemType Directory -Path $LOG_DIR -Force | Out-Null }
if (-not (Test-Path $PID_DIR)) { New-Item -ItemType Directory -Path $PID_DIR -Force | Out-Null }
if (-not (Test-Path $DATA_DIR)) { New-Item -ItemType Directory -Path $DATA_DIR -Force | Out-Null }

# ==================== 颜色定义 ====================

function Write-Msg {
    param($Color, $Msg)
    switch ($Color) {
        "Red" { Write-Host $Msg -ForegroundColor Red }
        "Green" { Write-Host $Msg -ForegroundColor Green }
        "Yellow" { Write-Host $Msg -ForegroundColor Yellow }
        "Blue" { Write-Host $Msg -ForegroundColor Cyan }
        default { Write-Host $Msg }
    }
}

# ==================== 函数定义 ====================

function Check-Process {
    param($PidFile)
    if (Test-Path $PidFile) {
        $pid = Get-Content $PidFile -Raw
        if ($pid -match '^\d+$') {
            $process = Get-Process -Id $pid -ErrorAction SilentlyContinue
            if ($process) { return $true }
        }
    }
    return $false
}

function Check-Prerequisites {
    Write-Msg "Blue" "=== 检查前置条件 ==="

    # 检查Flume
    if (Test-Path $FLUME_HOME) {
        Write-Msg "Green" "  [OK] Flume已安装: $FLUME_HOME"
    } else {
        Write-Msg "Yellow" "  [WARN] Flume未安装: $FLUME_HOME"
    }

    # 检查Python
    try {
        $pythonVersion = python --version 2>&1
        Write-Msg "Green" "  [OK] Python已安装: $pythonVersion"
    } catch {
        Write-Msg "Red" "  [ERROR] Python未安装"
    }

    # 检查kafka-python
    try {
        python -c "import kafka" 2>$null
        Write-Msg "Green" "  [OK] kafka-python已安装"
    } catch {
        Write-Msg "Yellow" "  [WARN] kafka-python未安装 (pip install kafka-python)"
    }

    Write-Host ""
}

function Start-DataSender {
    Write-Msg "Blue" "=== 启动数据发送服务 ==="

    $pidFile = "$PID_DIR\data_sender.pid"

    if (Check-Process $pidFile) {
        Write-Msg "Yellow" "  数据发送服务已在运行 (PID: $(Get-Content $pidFile))"
        return
    }

    if (-not (Test-Path $PYTHON_SCRIPT)) {
        Write-Msg "Red" "  [ERROR] Python发送脚本不存在: $PYTHON_SCRIPT"
        return
    }

    # 启动数据发送
    Write-Msg "Green" "  启动数据发送进程..."
    $process = Start-Process -FilePath "python" -ArgumentList $PYTHON_SCRIPT -WindowStyle Hidden -PassThru -RedirectStandardOutput "$LOG_DIR\data_sender.log"
    $process.Id | Set-Content $pidFile

    Start-Sleep -Seconds 1

    if (Check-Process $pidFile) {
        Write-Msg "Green" "  [OK] 数据发送服务已启动 (PID: $($process.Id))"
    } else {
        Write-Msg "Red" "  [ERROR] 数据发送服务启动失败"
    }
}

function Stop-DataSender {
    Write-Msg "Blue" "=== 停止数据发送服务 ==="

    $pidFile = "$PID_DIR\data_sender.pid"

    if (-not (Check-Process $pidFile)) {
        Write-Msg "Yellow" "  数据发送服务未运行"
        return
    }

    $pid = Get-Content $pidFile -Raw
    Write-Msg "Yellow" "  停止数据发送服务 (PID: $pid)..."

    try {
        Stop-Process -Id $pid -Force -ErrorAction SilentlyContinue
    } catch {}

    Start-Sleep -Seconds 1

    if (-not (Check-Process $pidFile)) {
        Write-Msg "Green" "  [OK] 数据发送服务已停止"
        Remove-Item $pidFile -Force -ErrorAction SilentlyContinue
    }
}

function Generate-MockData {
    Write-Msg "Blue" "=== 生成模拟数据 ==="

    $mockScript = "$PSScriptRoot\generate_mock_data.py"

    if (-not (Test-Path $mockScript)) {
        Write-Msg "Red" "  [ERROR] 模拟数据生成脚本不存在: $mockScript"
        return $false
    }

    Write-Msg "Green" "  执行模拟数据生成..."
    Push-Location $PSScriptRoot
    & python generate_mock_data.py --output $DATA_DIR
    $result = $LASTEXITCODE
    Pop-Location

    if ($result -eq 0) {
        Write-Msg "Green" "  [OK] 模拟数据生成完成"
        Write-Msg "Green" "  [OK] 数据文件已保存到: $DATA_DIR"
        return $true
    } else {
        Write-Msg "Red" "  [ERROR] 模拟数据生成失败"
        return $false
    }
}

function Start-Flume {
    Write-Msg "Blue" "=== 启动Flume ==="

    $pidFile = "$PID_DIR\flume.pid"

    if (Check-Process $pidFile) {
        Write-Msg "Yellow" "  Flume已在运行 (PID: $(Get-Content $pidFile))"
        return
    }

    $configFile = "$FLUME_CONF_DIR\$FLUME_CONFIG_FILE"
    if (-not (Test-Path $configFile)) {
        Write-Msg "Red" "  [ERROR] Flume配置文件不存在: $configFile"
        return
    }

    # 检查数据文件
    if (-not (Test-Path "$DATA_DIR\user_behavior.json") -or -not (Test-Path "$DATA_DIR\orders.json")) {
        Write-Msg "Yellow" "  [WARN] 数据文件不存在，将生成模拟数据..."
        Generate-MockData | Out-Null
    }

    # 启动Flume
    Write-Msg "Green" "  启动Flume Agent..."
    $flumeExe = "$FLUME_HOME\bin\flume-ng.ps1"
    if (-not (Test-Path $flumeExe)) {
        $flumeExe = "$FLUME_HOME\bin\flume-ng.cmd"
    }

    $process = Start-Process -FilePath $flumeExe `
        -ArgumentList "agent --name $FLUME_AGENT_NAME --conf $FLUME_CONF_DIR --conf-file $configFile -Dflume.root.logger=INFO,console" `
        -WorkingDirectory $FLUME_HOME `
        -WindowStyle Hidden `
        -PassThru `
        -RedirectStandardOutput "$LOG_DIR\flume.log"

    $process.Id | Set-Content $pidFile
    Start-Sleep -Seconds 3

    if (Check-Process $pidFile) {
        Write-Msg "Green" "  [OK] Flume已启动 (PID: $($process.Id))"
        Write-Msg "Green" "  日志文件: $LOG_DIR\flume.log"
    } else {
        Write-Msg "Red" "  [ERROR] Flume启动失败，请检查日志: $LOG_DIR\flume.log"
    }
}

function Stop-Flume {
    Write-Msg "Blue" "=== 停止Flume ==="

    $pidFile = "$PID_DIR\flume.pid"

    if (-not (Check-Process $pidFile)) {
        Write-Msg "Yellow" "  Flume未运行"
        return
    }

    $pid = Get-Content $pidFile -Raw
    Write-Msg "Yellow" "  停止Flume (PID: $pid)..."

    try {
        Stop-Process -Id $pid -Force -ErrorAction SilentlyContinue
    } catch {}

    Start-Sleep -Seconds 2

    if (-not (Check-Process $pidFile)) {
        Write-Msg "Green" "  [OK] Flume已停止"
        Remove-Item $pidFile -Force -ErrorAction SilentlyContinue
    }
}

function Get-Status {
    Write-Msg "Blue" "=== 服务状态 ==="
    Write-Host ""

    # Flume状态
    $flumePidFile = "$PID_DIR\flume.pid"
    if (Check-Process $flumePidFile) {
        Write-Msg "Green" "  [OK] Flume: 运行中 (PID: $(Get-Content $flumePidFile))"
    } else {
        Write-Msg "Red" "  [ERROR] Flume: 未运行"
    }

    # 数据发送服务状态
    $senderPidFile = "$PID_DIR\data_sender.pid"
    if (Check-Process $senderPidFile) {
        Write-Msg "Green" "  [OK] 数据发送: 运行中 (PID: $(Get-Content $senderPidFile))"
    } else {
        Write-Msg "Red" "  [ERROR] 数据发送: 未运行"
    }

    Write-Host ""
    Write-Msg "Blue" "=== 日志查看 ==="
    Write-Host "  Flume日志: Get-Content $LOG_DIR\flume.log -Wait"
    Write-Host "  数据发送日志: Get-Content $LOG_DIR\data_sender.log -Wait"
    Write-Host ""
}

function Start-All {
    Write-Msg "Green" "========================================="
    Write-Msg "Green" "  启动所有服务"
    Write-Msg "Green" "========================================="
    Write-Host ""

    Check-Prerequisites
    Generate-MockData
    Start-Flume
    Start-DataSender

    Write-Host ""
    Write-Msg "Green" "========================================="
    Write-Msg "Green" "  所有服务已启动!"
    Write-Msg "Green" "========================================="
    Write-Host ""
    Write-Host "查看日志:"
    Write-Host "  Flume: Get-Content $LOG_DIR\flume.log -Wait"
    Write-Host "  数据发送: Get-Content $LOG_DIR\data_sender.log -Wait"
    Write-Host ""
    Write-Host "查看状态:"
    Write-Host "  .\flume_controller.ps1 status"
    Write-Host ""
}

function Stop-All {
    Write-Msg "Yellow" "========================================="
    Write-Msg "Yellow" "  停止所有服务"
    Write-Msg "Yellow" "========================================="
    Write-Host ""

    Stop-DataSender
    Stop-Flume

    Write-Host ""
    Write-Msg "Green" "[OK] 所有服务已停止"
}

function Show-Help {
    Write-Host @"
===============================================================================
  电商实时数据分析平台 - Flume控制器 (Windows PowerShell)
===============================================================================

  使用方法:
    .\flume_controller.ps1 <command>

  命令:
    start     启动所有服务 (模拟数据 + Flume)
    stop      停止所有服务
    restart   重启所有服务
    status    查看服务状态
    generate  仅生成模拟数据
    help      显示帮助信息

  示例:
    .\flume_controller.ps1 start      启动所有服务
    .\flume_controller.ps1 stop      停止所有服务
    .\flume_controller.ps1 status    查看状态

===============================================================================
"@
}

# ==================== 主逻辑 ====================

switch ($args[0]) {
    "start" { Start-All }
    "stop" { Stop-All }
    "restart" { Stop-All; Start-Sleep -Seconds 2; Start-All }
    "status" { Get-Status }
    "generate" { Generate-MockData }
    "help" { Show-Help }
    "--help" { Show-Help }
    "-h" { Show-Help }
    default {
        if ($args[0]) {
            Write-Host "未知命令: $($args[0])" -ForegroundColor Red
            Write-Host "使用 '.\flume_controller.ps1 help' 查看帮助"
        } else {
            Show-Help
        }
    }
}
#!/bin/bash
#===============================================================================
# 电商实时数据分析平台 - 一键启停脚本
# 【仅供测试使用】
#
# 功能:
#   1. 启动/关闭模拟数据生成 (Python -> Kafka)
#   2. 启动/关闭 Flume 数据采集
#
# 使用方法:
#   ./flume_controller.sh start    # 启动所有服务
#   ./flume_controller.sh stop    # 停止所有服务
#   ./flume_controller.sh status  # 查看服务状态
#   ./flume_controller.sh restart # 重启所有服务
#
#===============================================================================

# ==================== 配置区 ====================

# Kafka配置
KAFKA_BOOTSTRAP_SERVERS="node1:9092"
KAFKA_TOPIC_USER_BEHAVIOR="user_behavior"
KAFKA_TOPIC_ORDERS="orders"

# Flume配置
FLUME_HOME="/usr/local/flume"
FLUME_JOB_DIR="/usr/local/flume/job/trae"
FLUME_AGENT_NAME="all-data-agent"
FLUME_CONFIG_FILE="flume-all-in-one.properties"

# 配置文件和数据目录都放在job目录下
FLUME_CONF_DIR="${FLUME_JOB_DIR}"

# 数据文件路径 - 实际数据目录
SCRIPT_DIR="${FLUME_JOB_DIR}"
DATA_DIR="/export/data/mock_data_BD2"

# Python脚本路径 (用于发送模拟数据到Kafka)
PYTHON_SCRIPT="${SCRIPT_DIR}/send_data_to_kafka.py"

# 日志目录
LOG_DIR="${SCRIPT_DIR}/logs"
mkdir -p ${LOG_DIR}

# 进程ID文件
PID_DIR="${SCRIPT_DIR}/pids"
mkdir -p ${PID_DIR}

# ==================== 颜色定义 ====================
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# ==================== 函数定义 ====================

# 打印带颜色的消息
print_msg() {
    local color=$1
    local msg=$2
    echo -e "${color}${msg}${NC}"
}

# 检查服务是否运行
check_process() {
    local pid_file=$1
    if [ -f "$pid_file" ]; then
        local pid=$(cat "$pid_file")
        if ps -p "$pid" > /dev/null 2>&1; then
            return 0
        else
            return 1
        fi
    fi
    return 1
}

# 检查前置条件
check_prerequisites() {
    print_msg "$BLUE" "=== 检查前置条件 ==="

    # 检查Flume是否安装
    if [ -d "$FLUME_HOME" ]; then
        print_msg "$GREEN" "  ✓ Flume已安装: $FLUME_HOME"
    else
        print_msg "$YELLOW" "  ⚠ Flume未安装: $FLUME_HOME"
        print_msg "$YELLOW" "    请安装Flume: https://flume.apache.org/download.html"
    fi

    # 检查Python3
    if command -v python3 &> /dev/null; then
        print_msg "$GREEN" "  ✓ Python3已安装: $(python3 --version)"
    else
        print_msg "$RED" "  ✗ Python3未安装"
    fi

    # 检查kafka-python
    if python3 -c "import kafka" 2>/dev/null; then
        print_msg "$GREEN" "  ✓ kafka-python已安装"
    else
        print_msg "$YELLOW" "  ⚠ kafka-python未安装 (如需发送模拟数据需安装)"
        print_msg "$YELLOW" "    安装命令: pip3 install kafka-python"
    fi

    # 检查数据目录
    if [ -d "$DATA_DIR" ]; then
        print_msg "$GREEN" "  ✓ 数据目录存在: $DATA_DIR"
    else
        print_msg "$YELLOW" "  ⚠ 数据目录不存在: $DATA_DIR"
        print_msg "$YELLOW" "    将创建数据目录..."
        mkdir -p "$DATA_DIR"
    fi

    echo
}

# 启动数据发送服务
start_data_sender() {
    print_msg "$BLUE" "=== 启动数据发送服务 ==="

    local pid_file="${PID_DIR}/data_sender.pid"

    if check_process "$pid_file"; then
        print_msg "$YELLOW" "  数据发送服务已在运行 (PID: $(cat $pid_file))"
        return 0
    fi

    # 检查Python脚本是否存在
    if [ ! -f "$PYTHON_SCRIPT" ]; then
        print_msg "$RED" "  ✗ Python发送脚本不存在: $PYTHON_SCRIPT"
        return 1
    fi

    # 检查数据文件
    if [ ! -f "${DATA_DIR}/user_behavior.json" ]; then
        print_msg "$YELLOW" "  ⚠ 数据文件不存在，将生成模拟数据..."
        generate_mock_data
    fi

    # 启动数据发送
    print_msg "$GREEN" "  启动数据发送进程..."
    nohup python3 "$PYTHON_SCRIPT" > "${LOG_DIR}/data_sender.log" 2>&1 &
    local pid=$!
    echo $pid > "$pid_file"

    sleep 1

    if check_process "$pid_file"; then
        print_msg "$GREEN" "  ✓ 数据发送服务已启动 (PID: $pid)"
    else
        print_msg "$RED" "  ✗ 数据发送服务启动失败"
        return 1
    fi
}

# 停止数据发送服务
stop_data_sender() {
    print_msg "$BLUE" "=== 停止数据发送服务 ==="

    local pid_file="${PID_DIR}/data_sender.pid"

    if ! check_process "$pid_file"; then
        print_msg "$YELLOW" "  数据发送服务未运行"
        return 0
    fi

    local pid=$(cat "$pid_file")
    print_msg "$YELLOW" "  停止数据发送服务 (PID: $pid)..."
    kill "$pid" 2>/dev/null

    sleep 1

    if ! check_process "$pid_file"; then
        print_msg "$GREEN" "  ✓ 数据发送服务已停止"
        rm -f "$pid_file"
    else
        print_msg "$RED" "  ✗ 停止失败，强制终止..."
        kill -9 "$pid" 2>/dev/null
        rm -f "$pid_file"
    fi
}

# 生成模拟数据
generate_mock_data() {
    print_msg "$BLUE" "=== 生成模拟数据 ==="

    local mock_data_script="${SCRIPT_DIR}/generate_mock_data.py"

    if [ ! -f "$mock_data_script" ]; then
        print_msg "$RED" "  ✗ 模拟数据生成脚本不存在: $mock_data_script"
        return 1
    fi

    print_msg "$GREEN" "  执行模拟数据生成..."
    cd "$SCRIPT_DIR"
    python3 generate_mock_data.py --output "$DATA_DIR"

    if [ $? -eq 0 ]; then
        print_msg "$GREEN" "  ✓ 模拟数据生成完成"
        print_msg "$GREEN" "  ✓ 数据文件已保存到: $DATA_DIR"
    else
        print_msg "$RED" "  ✗ 模拟数据生成失败"
        return 1
    fi
}

# 启动Flume
start_flume() {
    print_msg "$BLUE" "=== 启动Flume ==="

    local pid_file="${PID_DIR}/flume.pid"

    if check_process "$pid_file"; then
        print_msg "$YELLOW" "  Flume已在运行 (PID: $(cat $pid_file))"
        return 0
    fi

    # 检查Flume配置
    if [ ! -f "${FLUME_CONF_DIR}/${FLUME_CONFIG_FILE}" ]; then
        print_msg "$RED" "  ✗ Flume配置文件不存在: ${FLUME_CONF_DIR}/${FLUME_CONFIG_FILE}"
        return 1
    fi

    # 检查数据文件
    if [ ! -f "${DATA_DIR}/user_behavior.json" ] || [ ! -f "${DATA_DIR}/orders.json" ]; then
        print_msg "$YELLOW" "  ⚠ 数据文件不存在先生成模拟数据..."
        generate_mock_data
    fi

    # 启动Flume
    print_msg "$GREEN" "  启动Flume Agent..."
    cd "$FLUME_HOME"
    nohup ./bin/flume-ng agent \
        --name "$FLUME_AGENT_NAME" \
        --conf "$FLUME_CONF_DIR" \
        --conf-file "${FLUME_CONF_DIR}/${FLUME_CONFIG_FILE}" \
        -Dflume.root.logger=INFO,console \
        > "${LOG_DIR}/flume.log" 2>&1 &

    local pid=$!
    echo $pid > "$pid_file"

    sleep 3

    if check_process "$pid_file"; then
        print_msg "$GREEN" "  ✓ Flume已启动 (PID: $pid)"
        print_msg "$GREEN" "  日志文件: ${LOG_DIR}/flume.log"
    else
        print_msg "$RED" "  ✗ Flume启动失败，请检查日志: ${LOG_DIR}/flume.log"
        return 1
    fi
}

# 停止Flume
stop_flume() {
    print_msg "$BLUE" "=== 停止Flume ==="

    local pid_file="${PID_DIR}/flume.pid"

    if ! check_process "$pid_file"; then
        print_msg "$YELLOW" "  Flume未运行"
        return 0
    fi

    local pid=$(cat "$pid_file")
    print_msg "$YELLOW" "  停止Flume (PID: $pid)..."
    kill "$pid" 2>/dev/null

    sleep 2

    if ! check_process "$pid_file"; then
        print_msg "$GREEN" "  ✓ Flume已停止"
        rm -f "$pid_file"
    else
        print_msg "$RED" "  ✗ 停止失败，强制终止..."
        kill -9 "$pid" 2>/dev/null
        rm -f "$pid_file"
    fi
}

# 查看服务状态
status() {
    print_msg "$BLUE" "=== 服务状态 ==="
    echo

    # Flume状态
    local flume_pid_file="${PID_DIR}/flume.pid"
    if check_process "$flume_pid_file"; then
        print_msg "$GREEN" "  ✓ Flume: 运行中 (PID: $(cat $flume_pid_file))"
    else
        print_msg "$RED" "  ✗ Flume: 未运行"
    fi

    # 数据发送服务状态
    local sender_pid_file="${PID_DIR}/data_sender.pid"
    if check_process "$sender_pid_file"; then
        print_msg "$GREEN" "  ✓ 数据发送: 运行中 (PID: $(cat $sender_pid_file))"
    else
        print_msg "$RED" "  ✗ 数据发送: 未运行"
    fi

    echo
    print_msg "$BLUE" "=== 日志查看 ==="
    echo "  Flume日志: tail -f ${LOG_DIR}/flume.log"
    echo "  数据发送日志: tail -f ${LOG_DIR}/data_sender.log"
    echo
}

# 停止所有服务
stop_all() {
    print_msg "$YELLOW" "========================================="
    print_msg "$YELLOW" "  停止所有服务"
    print_msg "$YELLOW" "========================================="
    echo

    stop_data_sender
    stop_flume

    echo
    print_msg "$GREEN" "✓ 所有服务已停止"
}

# 启动所有服务
start_all() {
    print_msg "$GREEN" "========================================="
    print_msg "$GREEN" "  启动所有服务"
    print_msg "$GREEN" "========================================="
    echo

    # 检查前置条件
    check_prerequisites

    # 生成模拟数据
    generate_mock_data

    # 启动Flume
    start_flume

    # 启动数据发送
    start_data_sender

    echo
    print_msg "$GREEN" "========================================="
    print_msg "$GREEN" "  所有服务已启动!"
    print_msg "$GREEN" "========================================="
    echo
    echo "查看日志:"
    echo "  Flume: tail -f ${LOG_DIR}/flume.log"
    echo "  数据发送: tail -f ${LOG_DIR}/data_sender.log"
    echo
    echo "查看状态:"
    echo "  $0 status"
    echo
}

# 重启所有服务
restart_all() {
    print_msg "$YELLOW" "========================================="
    print_msg "$YELLOW" "  重启所有服务"
    print_msg "$YELLOW" "========================================="
    echo

    stop_all
    sleep 2
    start_all
}

# 显示帮助
show_help() {
    echo "
===============================================================================
  电商实时数据分析平台 - Flume控制器
===============================================================================

  使用方法:
    $0 <command>

  命令:
    start     启动所有服务 (模拟数据 + Flume)
    stop      停止所有服务
    restart   重启所有服务
    status    查看服务状态
    generate  仅生成模拟数据
    help      显示帮助信息

  示例:
    $0 start      # 启动所有服务
    $0 stop       # 停止所有服务
    $0 status     # 查看状态

===============================================================================
"
}

# ==================== 主逻辑 ====================

case "$1" in
    start)
        start_all
        ;;
    stop)
        stop_all
        ;;
    restart)
        restart_all
        ;;
    status)
        status
        ;;
    generate)
        generate_mock_data
        ;;
    help|--help|-h)
        show_help
        ;;
    *)
        echo "未知命令: $1"
        echo "使用 '$0 help' 查看帮助"
        exit 1
        ;;
esac

exit 0
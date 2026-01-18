#!/bin/bash

###############################################################################
# TCP/UDP 数据包发送脚本
# 功能：使用TCP和UDP协议发送数据包
# 使用方法：bash send_packet.sh [选项]
# 依赖：nc (netcat) 或 socat
###############################################################################

set -uo pipefail

readonly SCRIPT_NAME="$(basename "$0")"
readonly SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

# 颜色定义
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly CYAN='\033[0;36m'
readonly NC='\033[0m' # No Color

# 默认配置
PROTOCOL="tcp"
TARGET_HOST=""
TARGET_PORT=""
DATA=""
TIMEOUT=5
COUNT=1
INTERVAL=1
VERBOSE=false
USE_SOCAT=false

# 日志函数
log_info() {
    echo -e "${GREEN}[INFO]${NC} $*"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $*"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $*"
}

log_success() {
    echo -e "${CYAN}[SUCCESS]${NC} $*"
}

# 显示帮助信息
show_help() {
    cat << EOF
${CYAN}TCP/UDP 数据包发送脚本${NC}

用法: $SCRIPT_NAME [选项]

选项:
  -p, --protocol PROTOCOL    协议类型 (tcp|udp)，默认: tcp
  -h, --host HOST            目标主机IP或域名，必需
  -P, --port PORT            目标端口，必需
  -d, --data DATA            要发送的数据，默认: "Hello from send_packet.sh"
  -t, --timeout SECONDS      连接超时时间（秒），默认: 5
  -c, --count NUMBER         发送次数，默认: 1
  -i, --interval SECONDS     发送间隔（秒），默认: 1
  -v, --verbose              详细输出模式
  -s, --socat                使用socat而不是nc (netcat)
  --help                     显示此帮助信息

示例:
  # TCP发送单次数据包
  $SCRIPT_NAME -p tcp -h 192.168.1.1 -P 80 -d "GET / HTTP/1.1\r\n\r\n"

  # UDP发送多次数据包
  $SCRIPT_NAME -p udp -h 8.8.8.8 -P 53 -d "test" -c 5 -i 2

  # 使用socat发送TCP数据包
  $SCRIPT_NAME -p tcp -h example.com -P 443 -d "test" -s

  # 交互式TCP连接
  $SCRIPT_NAME -p tcp -h 192.168.1.1 -P 22 -d "" -v

EOF
}

# 检查依赖工具
check_dependencies() {
    local missing_tools=()
    
    if [ "$USE_SOCAT" = true ]; then
        if ! command -v socat &> /dev/null; then
            missing_tools+=("socat")
        fi
    else
        if ! command -v nc &> /dev/null && ! command -v netcat &> /dev/null; then
            missing_tools+=("nc/netcat")
        fi
    fi
    
    if [ ${#missing_tools[@]} -gt 0 ]; then
        log_error "缺少必需的依赖工具: ${missing_tools[*]}"
        echo ""
        echo "安装方法:"
        echo "  Ubuntu/Debian: sudo apt-get install netcat-openbsd socat"
        echo "  CentOS/RHEL:   sudo yum install nc socat"
        echo "  Alpine:        sudo apk add netcat-openbsd socat"
        exit 1
    fi
    
    # 检测nc命令名称
    if [ "$USE_SOCAT" = false ]; then
        if command -v nc &> /dev/null; then
            NC_CMD="nc"
        elif command -v netcat &> /dev/null; then
            NC_CMD="netcat"
        fi
    fi
}

# 使用nc发送TCP数据包
send_tcp_nc() {
    local host=$1
    local port=$2
    local data=$3
    local timeout=$4
    local count=$5
    local interval=$6
    
    local success_count=0
    local fail_count=0
    
    for ((i=1; i<=count; i++)); do
        if [ "$VERBOSE" = true ]; then
            log_info "发送第 $i/$count 次TCP数据包到 $host:$port"
        fi
        
        if [ -n "$data" ]; then
            # 发送指定数据
            if echo -e "$data" | timeout "$timeout" "$NC_CMD" -w "$timeout" "$host" "$port" 2>/dev/null; then
                ((success_count++))
                if [ "$VERBOSE" = true ]; then
                    log_success "第 $i 次发送成功"
                fi
            else
                ((fail_count++))
                log_error "第 $i 次发送失败"
            fi
        else
            # 交互式连接
            if timeout "$timeout" "$NC_CMD" -w "$timeout" "$host" "$port" 2>/dev/null; then
                ((success_count++))
                if [ "$VERBOSE" = true ]; then
                    log_success "第 $i 次连接成功"
                fi
            else
                ((fail_count++))
                log_error "第 $i 次连接失败"
            fi
        fi
        
        if [ $i -lt $count ] && [ $interval -gt 0 ]; then
            sleep "$interval"
        fi
    done
    
    echo ""
    log_info "TCP发送完成: 成功 $success_count 次, 失败 $fail_count 次"
}

# 使用nc发送UDP数据包
send_udp_nc() {
    local host=$1
    local port=$2
    local data=$3
    local timeout=$4
    local count=$5
    local interval=$6
    
    local success_count=0
    local fail_count=0
    
    for ((i=1; i<=count; i++)); do
        if [ "$VERBOSE" = true ]; then
            log_info "发送第 $i/$count 次UDP数据包到 $host:$port"
        fi
        
        if [ -n "$data" ]; then
            # 发送指定数据
            if echo -e "$data" | timeout "$timeout" "$NC_CMD" -u -w "$timeout" "$host" "$port" 2>/dev/null; then
                ((success_count++))
                if [ "$VERBOSE" = true ]; then
                    log_success "第 $i 次发送成功"
                fi
            else
                ((fail_count++))
                log_error "第 $i 次发送失败"
            fi
        else
            # 发送空数据包
            if echo "" | timeout "$timeout" "$NC_CMD" -u -w "$timeout" "$host" "$port" 2>/dev/null; then
                ((success_count++))
                if [ "$VERBOSE" = true ]; then
                    log_success "第 $i 次发送成功"
                fi
            else
                ((fail_count++))
                log_error "第 $i 次发送失败"
            fi
        fi
        
        if [ $i -lt $count ] && [ $interval -gt 0 ]; then
            sleep "$interval"
        fi
    done
    
    echo ""
    log_info "UDP发送完成: 成功 $success_count 次, 失败 $fail_count 次"
}

# 使用socat发送TCP数据包
send_tcp_socat() {
    local host=$1
    local port=$2
    local data=$3
    local timeout=$4
    local count=$5
    local interval=$6
    
    local success_count=0
    local fail_count=0
    
    for ((i=1; i<=count; i++)); do
        if [ "$VERBOSE" = true ]; then
            log_info "发送第 $i/$count 次TCP数据包到 $host:$port (使用socat)"
        fi
        
        if [ -n "$data" ]; then
            # 发送指定数据
            if echo -e "$data" | timeout "$timeout" socat - TCP:"$host":"$port",connect-timeout="$timeout" 2>/dev/null; then
                ((success_count++))
                if [ "$VERBOSE" = true ]; then
                    log_success "第 $i 次发送成功"
                fi
            else
                ((fail_count++))
                log_error "第 $i 次发送失败"
            fi
        else
            # 交互式连接
            if timeout "$timeout" socat - TCP:"$host":"$port",connect-timeout="$timeout" 2>/dev/null; then
                ((success_count++))
                if [ "$VERBOSE" = true ]; then
                    log_success "第 $i 次连接成功"
                fi
            else
                ((fail_count++))
                log_error "第 $i 次连接失败"
            fi
        fi
        
        if [ $i -lt $count ] && [ $interval -gt 0 ]; then
            sleep "$interval"
        fi
    done
    
    echo ""
    log_info "TCP发送完成: 成功 $success_count 次, 失败 $fail_count 次"
}

# 使用socat发送UDP数据包
send_udp_socat() {
    local host=$1
    local port=$2
    local data=$3
    local timeout=$4
    local count=$5
    local interval=$6
    
    local success_count=0
    local fail_count=0
    
    for ((i=1; i<=count; i++)); do
        if [ "$VERBOSE" = true ]; then
            log_info "发送第 $i/$count 次UDP数据包到 $host:$port (使用socat)"
        fi
        
        if [ -n "$data" ]; then
            # 发送指定数据
            if echo -e "$data" | timeout "$timeout" socat - UDP:"$host":"$port" 2>/dev/null; then
                ((success_count++))
                if [ "$VERBOSE" = true ]; then
                    log_success "第 $i 次发送成功"
                fi
            else
                ((fail_count++))
                log_error "第 $i 次发送失败"
            fi
        else
            # 发送空数据包
            if echo "" | timeout "$timeout" socat - UDP:"$host":"$port" 2>/dev/null; then
                ((success_count++))
                if [ "$VERBOSE" = true ]; then
                    log_success "第 $i 次发送成功"
                fi
            else
                ((fail_count++))
                log_error "第 $i 次发送失败"
            fi
        fi
        
        if [ $i -lt $count ] && [ $interval -gt 0 ]; then
            sleep "$interval"
        fi
    done
    
    echo ""
    log_info "UDP发送完成: 成功 $success_count 次, 失败 $fail_count 次"
}

# 解析命令行参数
parse_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            -p|--protocol)
                PROTOCOL="$2"
                shift 2
                ;;
            -h|--host)
                TARGET_HOST="$2"
                shift 2
                ;;
            -P|--port)
                TARGET_PORT="$2"
                shift 2
                ;;
            -d|--data)
                DATA="$2"
                shift 2
                ;;
            -t|--timeout)
                TIMEOUT="$2"
                shift 2
                ;;
            -c|--count)
                COUNT="$2"
                shift 2
                ;;
            -i|--interval)
                INTERVAL="$2"
                shift 2
                ;;
            -v|--verbose)
                VERBOSE=true
                shift
                ;;
            -s|--socat)
                USE_SOCAT=true
                shift
                ;;
            --help)
                show_help
                exit 0
                ;;
            *)
                log_error "未知选项: $1"
                show_help
                exit 1
                ;;
        esac
    done
}

# 验证参数
validate_args() {
    if [ -z "$TARGET_HOST" ]; then
        log_error "必须指定目标主机 (-h 或 --host)"
        show_help
        exit 1
    fi
    
    if [ -z "$TARGET_PORT" ]; then
        log_error "必须指定目标端口 (-P 或 --port)"
        show_help
        exit 1
    fi
    
    # 验证端口号范围
    if ! [[ "$TARGET_PORT" =~ ^[0-9]+$ ]] || [ "$TARGET_PORT" -lt 1 ] || [ "$TARGET_PORT" -gt 65535 ]; then
        log_error "无效的端口号: $TARGET_PORT (必须是1-65535之间的数字)"
        exit 1
    fi
    
    # 验证协议类型
    if [ "$PROTOCOL" != "tcp" ] && [ "$PROTOCOL" != "udp" ]; then
        log_error "无效的协议类型: $PROTOCOL (必须是 tcp 或 udp)"
        exit 1
    fi
    
    # 验证超时时间
    if ! [[ "$TIMEOUT" =~ ^[0-9]+$ ]] || [ "$TIMEOUT" -lt 1 ]; then
        log_error "无效的超时时间: $TIMEOUT (必须是大于0的整数)"
        exit 1
    fi
    
    # 验证发送次数
    if ! [[ "$COUNT" =~ ^[0-9]+$ ]] || [ "$COUNT" -lt 1 ]; then
        log_error "无效的发送次数: $COUNT (必须是大于0的整数)"
        exit 1
    fi
    
    # 验证发送间隔
    if ! [[ "$INTERVAL" =~ ^[0-9]+(\.[0-9]+)?$ ]]; then
        log_error "无效的发送间隔: $INTERVAL (必须是数字)"
        exit 1
    fi
    # 使用awk进行浮点数比较（更通用）
    if command -v awk &> /dev/null; then
        if awk "BEGIN {exit !($INTERVAL < 0)}"; then
            log_error "无效的发送间隔: $INTERVAL (必须是非负数)"
            exit 1
        fi
    fi
    
    # 设置默认数据
    if [ -z "$DATA" ]; then
        DATA="Hello from send_packet.sh\nTimestamp: $(date '+%Y-%m-%d %H:%M:%S')"
    fi
}

# 主函数
main() {
    echo -e "${CYAN}========================================${NC}"
    echo -e "${CYAN}  TCP/UDP 数据包发送工具${NC}"
    echo -e "${CYAN}========================================${NC}"
    echo ""
    
    parse_args "$@"
    validate_args
    check_dependencies
    
    log_info "配置信息:"
    echo "  协议类型: $PROTOCOL"
    echo "  目标主机: $TARGET_HOST"
    echo "  目标端口: $TARGET_PORT"
    echo "  发送数据: ${DATA:0:50}${DATA:50:+...}"
    echo "  超时时间: ${TIMEOUT}秒"
    echo "  发送次数: $COUNT"
    echo "  发送间隔: ${INTERVAL}秒"
    echo "  使用工具: $([ "$USE_SOCAT" = true ] && echo "socat" || echo "nc/netcat")"
    echo ""
    
    # 根据协议和工具选择发送函数
    if [ "$PROTOCOL" = "tcp" ]; then
        if [ "$USE_SOCAT" = true ]; then
            send_tcp_socat "$TARGET_HOST" "$TARGET_PORT" "$DATA" "$TIMEOUT" "$COUNT" "$INTERVAL"
        else
            send_tcp_nc "$TARGET_HOST" "$TARGET_PORT" "$DATA" "$TIMEOUT" "$COUNT" "$INTERVAL"
        fi
    else
        if [ "$USE_SOCAT" = true ]; then
            send_udp_socat "$TARGET_HOST" "$TARGET_PORT" "$DATA" "$TIMEOUT" "$COUNT" "$INTERVAL"
        else
            send_udp_nc "$TARGET_HOST" "$TARGET_PORT" "$DATA" "$TIMEOUT" "$COUNT" "$INTERVAL"
        fi
    fi
}

# 执行主函数
main "$@"

#!/bin/bash
# ============================================================
#  中文诗词API 一键安装脚本
#  支持: 全新安装 / 拷贝即用 / 更新部署
#  适用: Ubuntu/Debian/CentOS 等 Linux 发行版
# ============================================================
set -e

# === 颜色定义 ===
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
BLUE='\033[0;34m'; CYAN='\033[0;36m'; NC='\033[0m'

# === 配置 ===
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_NAME="chinese-poetry-api"
SERVICE_NAME="chinese-poetry-api"
DEFAULT_PORT=9100
BACKUP_DIR="$HOME/${PROJECT_NAME}-backups"
MIN_NODE_VERSION=14

# === 工具函数 ===
log_info()  { echo -e "${BLUE}[INFO]${NC} $1"; }
log_ok()    { echo -e "${GREEN}[OK]${NC}   $1"; }
log_warn()  { echo -e "${YELLOW}[WARN]${NC} $1"; }
log_error() { echo -e "${RED}[ERR]${NC}  $1"; }
banner()    { echo -e "\n${CYAN}========================================${NC}\n${CYAN}  $1${NC}\n${CYAN}========================================${NC}"; }

press_enter() {
    echo ""
    read -p "按 Enter 键继续..." -r
}

# === 环境检测 ===
check_environment() {
    banner "🔍 环境检测"

    # 检测操作系统
    if [[ "$OSTYPE" == "linux-gnu"* ]]; then
        if [ -f /etc/os-release ]; then
            . /etc/os-release
            log_ok "操作系统: $NAME $VERSION_ID"
        else
            log_ok "操作系统: Linux"
        fi
    else
        log_error "当前仅支持 Linux 系统"
        exit 1
    fi

    # 检测 Node.js
    if command -v node &>/dev/null; then
        NODE_VER=$(node -v | sed 's/v//')
        NODE_MAJOR=$(echo "$NODE_VER" | cut -d. -f1)
        if [ "$NODE_MAJOR" -ge "$MIN_NODE_VERSION" ]; then
            log_ok "Node.js: v$NODE_VER"
        else
            log_error "Node.js 版本过低 (v$NODE_VER), 需要 >= v${MIN_NODE_VERSION}"
            exit 1
        fi
    else
        log_error "Node.js 未安装，请先安装 Node.js >= v${MIN_NODE_VERSION}"
        log_info "Ubuntu/Debian: curl -fsSL https://deb.nodesource.com/setup_18.x | sudo -E bash - && sudo apt install -y nodejs"
        log_info "CentOS/RHEL:   curl -fsSL https://rpm.nodesource.com/setup_18.x | sudo bash - && sudo yum install -y nodejs"
        exit 1
    fi

    # 检测 npm
    if command -v npm &>/dev/null; then
        NPM_VER=$(npm -v)
        log_ok "npm: v$NPM_VER"
    else
        log_error "npm 未安装"
        exit 1
    fi

    # 检测磁盘空间
    AVAIL_GB=$(df -BG "$HOME" | tail -1 | awk '{print $4}' | sed 's/G//')
    if [ "$AVAIL_GB" -lt 2 ]; then
        log_warn "磁盘可用空间不足 2GB (当前: ${AVAIL_GB}GB)，可能无法正常安装"
    else
        log_ok "磁盘可用空间: ${AVAIL_GB}GB"
    fi

    # 检测内存
    if [ -f /proc/meminfo ]; then
        MEM_TOTAL=$(free -m | awk 'NR==2{print $2}')
        if [ "$MEM_TOTAL" -lt 512 ]; then
            log_warn "内存不足 512MB (当前: ${MEM_TOTAL}MB)，服务可能不稳定"
        else
            log_ok "内存: ${MEM_TOTAL}MB"
        fi
    fi

    # 检测端口是否被占用
    if command -v ss &>/dev/null; then
        if ss -tlnp | grep -q ":${DEFAULT_PORT} "; then
            log_warn "端口 ${DEFAULT_PORT} 已被占用"
            ss -tlnp | grep ":${DEFAULT_PORT} "
        else
            log_ok "端口 ${DEFAULT_PORT}: 可用"
        fi
    elif command -v netstat &>/dev/null; then
        if netstat -tlnp 2>/dev/null | grep -q ":${DEFAULT_PORT} "; then
            log_warn "端口 ${DEFAULT_PORT} 已被占用"
        else
            log_ok "端口 ${DEFAULT_PORT}: 可用"
        fi
    fi

    log_ok "环境检测通过"
    press_enter
}

# === 安装依赖 ===
install_dependencies() {
    banner "📦 安装依赖"

    cd "$SCRIPT_DIR"

    if [ ! -f "package.json" ]; then
        log_error "未找到 package.json，请确认在项目根目录运行"
        exit 1
    fi

    # 安装 npm 依赖
    log_info "安装 npm 包..."
    npm install --no-audit --no-fund 2>&1 | tail -5

    if [ -d "node_modules/express" ]; then
        log_ok "依赖安装完成"
    else
        log_error "依赖安装失败"
        exit 1
    fi

    press_enter
}

# === 数据目录检查 ===
check_data() {
    banner "📊 数据目录检查"

    DATA_DIR="$SCRIPT_DIR/data"

    if [ ! -d "$DATA_DIR" ]; then
        log_warn "data/ 目录不存在"
        log_info "尝试查找备用数据路径..."

        ALT_PATHS=(
            "$HOME/share/chinese-poetry-api/data"
            "$HOME/chinese-poetry-api/data"
            "/opt/chinese-poetry-api/data"
        )
        FOUND=0
        for alt in "${ALT_PATHS[@]}"; do
            if [ -d "$alt" ]; then
                log_info "找到数据: $alt，正在链接..."
                ln -sf "$alt" "$DATA_DIR"
                log_ok "数据目录已链接"
                FOUND=1
                break
            fi
        done

        if [ "$FOUND" -eq 0 ]; then
            log_warn "未找到已有数据，将创建空数据目录"
            mkdir -p "$DATA_DIR"
            log_info "如需下载数据，请运行: bash download_poetry_data_api.sh all"
        fi
    else
        JSON_COUNT=$(find "$DATA_DIR" -name "*.json" 2>/dev/null | wc -l)
        DATA_SIZE=$(du -sh "$DATA_DIR" 2>/dev/null | cut -f1)

        if [ "$JSON_COUNT" -gt 0 ]; then
            log_ok "数据文件: ${JSON_COUNT} 个 JSON, 总大小: ${DATA_SIZE}"
        else
            log_warn "数据目录为空"
        fi
    fi

    # 检查关键数据文件
    echo ""
    log_info "关键数据文件检查:"
    check_file() {
        if [ -f "$1" ] || [ -d "$1" ]; then
            echo -e "  ${GREEN}✓${NC} $2"
        else
            echo -e "  ${YELLOW}○${NC} $2 (未找到，部分功能不可用)"
        fi
    }
    check_file "$DATA_DIR/全唐诗"         "唐诗数据"
    check_file "$DATA_DIR/宋词"           "宋词数据"
    check_file "$DATA_DIR/诗经/shijing.json" "诗经数据"
    check_file "$DATA_DIR/论语/lunyu.json"   "论语数据"
    check_file "$DATA_DIR/楚辞/chuci.json"   "楚辞数据"
    check_file "$DATA_DIR/蒙学"           "蒙学数据"

    press_enter
}

# === 配置 systemd 用户服务 ===
setup_systemd() {
    banner "⚙️ 配置开机自启"

    # 检查是否支持 systemd 用户服务
    if ! command -v systemctl &>/dev/null; then
        log_warn "系统不支持 systemd，跳过自启配置"
        log_info "可以使用 cron 替代: @reboot cd $SCRIPT_DIR && node server.js &"
        return
    fi

    USER_SERVICE_DIR="$HOME/.config/systemd/user"
    SERVICE_FILE="$USER_SERVICE_DIR/${SERVICE_NAME}.service"

    mkdir -p "$USER_SERVICE_DIR"

    NODE_BIN=$(which node)

    log_info "创建 systemd 用户服务..."

    cat > "$SERVICE_FILE" << SERVICE_EOF
[Unit]
Description=Chinese Poetry API Server
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
WorkingDirectory=$SCRIPT_DIR
ExecStart=$NODE_BIN $SCRIPT_DIR/server.js
ExecReload=/bin/kill -HUP \$MAINPID
Restart=always
RestartSec=10
StandardOutput=journal
StandardError=journal
SyslogIdentifier=${SERVICE_NAME}

# 环境变量
Environment=NODE_ENV=production
Environment=PORT=${DEFAULT_PORT}
Environment=HOST=0.0.0.0

# 资源限制
MemoryMax=2G
CPUQuota=200%

[Install]
WantedBy=default.target
SERVICE_EOF

    log_ok "服务文件已创建: $SERVICE_FILE"

    # 启用 linger（允许用户服务在登出后继续运行）
    if command -v loginctl &>/dev/null; then
        sudo loginctl enable-linger "$USER" 2>/dev/null || log_warn "无法启用 linger（非 sudo 用户），登出后服务可能停止"
    fi

    # 重新加载并启用
    systemctl --user daemon-reload
    systemctl --user enable "$SERVICE_NAME" 2>/dev/null || log_warn "服务启用失败"

    # 检查是否有旧服务在运行
    if systemctl --user is-active --quiet "$SERVICE_NAME" 2>/dev/null; then
        log_info "停止旧服务..."
        systemctl --user stop "$SERVICE_NAME" 2>/dev/null
    fi

    log_ok "systemd 用户服务配置完成"
    log_info "管理命令:"
    echo "  启动: systemctl --user start $SERVICE_NAME"
    echo "  停止: systemctl --user stop $SERVICE_NAME"
    echo "  状态: systemctl --user status $SERVICE_NAME"
    echo "  日志: journalctl --user -u $SERVICE_NAME -f"

    press_enter
}

# === 创建备份目录 ===
setup_backup() {
    banner "💾 配置备份系统"

    mkdir -p "$BACKUP_DIR"
    log_ok "备份目录: $BACKUP_DIR"

    # 让备份脚本可执行
    if [ -f "$SCRIPT_DIR/backup.sh" ]; then
        chmod +x "$SCRIPT_DIR/backup.sh"
    fi
    if [ -f "$SCRIPT_DIR/restore.sh" ]; then
        chmod +x "$SCRIPT_DIR/restore.sh"
    fi

    log_info "手动备份: bash $SCRIPT_DIR/backup.sh"
    log_info "手动恢复: bash $SCRIPT_DIR/restore.sh"

    # 询问是否设置定时备份
    echo ""
    read -p "是否设置每日自动备份？(y/N): " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        # 添加 cron 任务
        CRON_ENTRY="0 3 * * * cd $SCRIPT_DIR && bash backup.sh --auto >> $BACKUP_DIR/backup-cron.log 2>&1"
        (crontab -l 2>/dev/null | grep -v "backup.sh"; echo "$CRON_ENTRY") | crontab -
        log_ok "已添加每日凌晨3点自动备份"
        log_info "备份日志: $BACKUP_DIR/backup-cron.log"
    fi

    press_enter
}

# === 启动服务 ===
start_service() {
    banner "🚀 启动服务"

    # 获取 IP
    SERVER_IP=$(hostname -I 2>/dev/null | awk '{print $1}')
    [ -z "$SERVER_IP" ] && SERVER_IP="localhost"

    echo ""
    echo -e "${GREEN}  服务访问地址:${NC}"
    echo -e "  📖 首页:      ${CYAN}http://localhost:${DEFAULT_PORT}${NC}"
    echo -e "  📚 API 文档:  ${CYAN}http://localhost:${DEFAULT_PORT}/docs${NC}"
    echo -e "  🛠️ 管理后台:  ${CYAN}http://localhost:${DEFAULT_PORT}/admin.html${NC}"
    if [ "$SERVER_IP" != "localhost" ]; then
        echo -e "  🌐 网络访问:  ${CYAN}http://${SERVER_IP}:${DEFAULT_PORT}${NC}"
    fi
    echo ""

    # 询问启动方式
    echo "请选择启动方式:"
    echo "  1) 使用 systemd 服务（推荐，开机自启）"
    echo "  2) 直接前台运行（查看日志，Ctrl+C 停止）"
    echo "  3) 后台运行（nohup）"
    echo "  4) 暂不启动"
    echo ""
    read -p "请选择 (1-4): " -n 1 -r
    echo ""

    case $REPLY in
        1)
            if systemctl --user start "$SERVICE_NAME" 2>/dev/null; then
                sleep 2
                if systemctl --user is-active --quiet "$SERVICE_NAME" 2>/dev/null; then
                    log_ok "服务已通过 systemd 启动"
                    echo ""
                    log_info "查看状态: systemctl --user status $SERVICE_NAME"
                    log_info "查看日志: journalctl --user -u $SERVICE_NAME -f"
                else
                    log_error "服务启动失败，查看日志: journalctl --user -u $SERVICE_NAME -n 20"
                fi
            else
                log_warn "systemd 启动失败，尝试直接启动..."
                cd "$SCRIPT_DIR" && nohup node server.js > /tmp/${SERVICE_NAME}.log 2>&1 &
                log_ok "服务已在后台启动 (PID: $!)"
            fi
            ;;
        2)
            log_info "前台启动中... 按 Ctrl+C 停止"
            cd "$SCRIPT_DIR"
            NODE_ENV=production node server.js
            ;;
        3)
            cd "$SCRIPT_DIR"
            nohup node server.js > /tmp/${SERVICE_NAME}.log 2>&1 &
            log_ok "服务已在后台启动 (PID: $!)"
            log_info "日志文件: /tmp/${SERVICE_NAME}.log"
            ;;
        4)
            log_info "已跳过启动，稍后可手动启动:"
            echo "  systemctl --user start $SERVICE_NAME"
            echo "  或 cd $SCRIPT_DIR && node server.js"
            ;;
    esac
}

# === 生成状态信息 ===
show_summary() {
    banner "📋 安装摘要"

    SERVER_IP=$(hostname -I 2>/dev/null | awk '{print $1}')
    [ -z "$SERVER_IP" ] && SERVER_IP="localhost"

    cat << SUMMARY

  ${GREEN}项目信息${NC}
  ├─ 安装路径: ${SCRIPT_DIR}
  ├─ 数据路径: ${SCRIPT_DIR}/data
  ├─ 备份路径: ${BACKUP_DIR}
  └─ 端口:     ${DEFAULT_PORT}

  ${GREEN}访问地址${NC}
  ├─ 首页:     http://localhost:${DEFAULT_PORT}
  ├─ API 文档: http://localhost:${DEFAULT_PORT}/docs
  ├─ 管理后台: http://localhost:${DEFAULT_PORT}/admin.html
  └─ 网络访问: http://${SERVER_IP}:${DEFAULT_PORT}

  ${GREEN}常用命令${NC}
  ├─ 启动服务: systemctl --user start ${SERVICE_NAME}
  ├─ 停止服务: systemctl --user stop ${SERVICE_NAME}
  ├─ 查看状态: systemctl --user status ${SERVICE_NAME}
  ├─ 查看日志: journalctl --user -u ${SERVICE_NAME} -f
  ├─ 手动备份: bash ${SCRIPT_DIR}/backup.sh
  └─ 手动恢复: bash ${SCRIPT_DIR}/restore.sh

SUMMARY

    # 保存安装信息
    cat > "$SCRIPT_DIR/.install-info" << EOF
INSTALL_TIME="$(date '+%Y-%m-%d %H:%M:%S')"
INSTALL_DIR="$SCRIPT_DIR"
DATA_DIR="$SCRIPT_DIR/data"
BACKUP_DIR="$BACKUP_DIR"
PORT="$DEFAULT_PORT"
SERVICE_NAME="$SERVICE_NAME"
EOF
    log_ok "安装信息已保存到 .install-info"
}

# === 主流程 ===
main() {
    clear
    echo ""
    echo -e "${CYAN}╔══════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║       中文诗词API - 一键安装向导           ║${NC}"
    echo -e "${CYAN}║       Chinese Poetry API Installer          ║${NC}"
    echo -e "${CYAN}╚══════════════════════════════════════════════╝${NC}"
    echo ""

    check_environment
    install_dependencies
    check_data
    setup_systemd
    setup_backup
    show_summary
    start_service

    echo ""
    echo -e "${GREEN}🎉 安装完成！${NC}"
    echo ""
}

# === 入口 ===
main "$@"

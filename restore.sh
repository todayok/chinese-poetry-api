#!/bin/bash
# ============================================================
#  中文诗词API 恢复脚本
#  功能: 列出备份、校验完整性、安全恢复、自动重启服务
#  用法: bash restore.sh              # 交互式
#        bash restore.sh --list       # 仅列出备份
#        bash restore.sh --auto       # 自动恢复最新备份
# ============================================================
set -e

# === 颜色定义 ===
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
BLUE='\033[0;34m'; CYAN='\033[0;36m'; NC='\033[0m'

# === 配置 ===
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_NAME="chinese-poetry-api"
BACKUP_ROOT="${BACKUP_DIR:-$HOME/${PROJECT_NAME}-backups}"
TEMP_DIR="/tmp/${PROJECT_NAME}-restore-$$"
SERVICE_NAME="chinese-poetry-api"

# === 工具函数 ===
log_info()  { echo -e "${BLUE}[$(date '+%H:%M:%S')]${NC} $1"; }
log_ok()    { echo -e "${GREEN}[$(date '+%H:%M:%S')]${NC} ✓ $1"; }
log_warn()  { echo -e "${YELLOW}[$(date '+%H:%M:%S')]${NC} ⚠ $1"; }
log_error() { echo -e "${RED}[$(date '+%H:%M:%S')]${NC} ✗ $1"; }
banner()    { echo -e "\n${CYAN}========================================${NC}\n${CYAN}  $1${NC}\n${CYAN}========================================${NC}"; }

# === 清理临时文件 ===
cleanup() {
    if [ -d "$TEMP_DIR" ]; then
        rm -rf "$TEMP_DIR"
    fi
}
trap cleanup EXIT

# === 列出备份 ===
list_backups() {
    echo ""
    echo -e "${CYAN}📋 可用备份列表${NC}"
    echo -e "${CYAN}========================================${NC}"

    if [ ! -d "$BACKUP_ROOT" ] || [ -z "$(ls -A "$BACKUP_ROOT" 2>/dev/null)" ]; then
        echo -e "  ${RED}(没有可用的备份)${NC}"
        return 1
    fi

    local count=0
    declare -g -a BACKUP_PATHS=()

    for backup in $(ls -1dt "$BACKUP_ROOT"/backup_* 2>/dev/null); do
        count=$((count + 1))
        BACKUP_PATHS[$count]="$backup"
        local name=$(basename "$backup")
        local time_str="${name#backup_}"
        local year="${time_str:0:4}"; local month="${time_str:4:2}"; local day="${time_str:6:2}"
        local hour="${time_str:9:2}"; local min="${time_str:11:2}"; local sec="${time_str:13:2}"
        local size=$(du -sh "$backup" 2>/dev/null | cut -f1)

        # 读取备份类型
        local type=""
        local json_count=""
        if [ -f "$backup/backup_info.json" ]; then
            type=$(grep -o '"type":"[^"]*"' "$backup/backup_info.json" 2>/dev/null | cut -d'"' -f4 || echo "")
            json_count=$(grep -o '"json_files":[0-9]*' "$backup/backup_info.json" 2>/dev/null | cut -d: -f2 || echo "")
        fi
        [ -n "$type" ] && type="[${type}]" || type=""
        [ -n "$json_count" ] && json_count="(${json_count} 文件)" || json_count=""

        # 检查备份完整性
        local integrity="✓"
        if [ -f "$backup/project.tar.gz" ] || [ -f "$backup/data.tar.gz" ]; then
            integrity="${GREEN}✓${NC}"
        else
            integrity="${RED}✗${NC}"
        fi

        printf "  %2d. %s-%s-%s %s:%s:%s  %6s  %-10s  %-12s  %s\n" \
            "$count" "$year" "$month" "$day" "$hour" "$min" "$sec" \
            "$size" "$type" "$json_count" "$integrity"
    done

    echo ""
    echo -e "  共 ${GREEN}${count}${NC} 个备份"
    return 0
}

# === 验证备份完整性 ===
verify_backup() {
    local backup_dir="$1"

    log_info "验证备份完整性..."

    # 检查备份信息文件
    if [ ! -f "$backup_dir/backup_info.json" ]; then
        log_warn "缺少 backup_info.json，但备份可能仍然可用"
    fi

    # 检查是否有可用压缩包
    local has_data=0
    if [ -f "$backup_dir/project.tar.gz" ]; then
        log_ok "找到完整备份包: project.tar.gz"
        has_data=1
    fi
    if [ -f "$backup_dir/data.tar.gz" ]; then
        log_ok "找到数据备份包: data.tar.gz"
        has_data=$((has_data + 1))
    fi

    if [ "$has_data" -eq 0 ]; then
        log_error "备份中没有找到数据包"
        return 1
    fi

    # 测试压缩包完整性
    for tar_file in "$backup_dir/project.tar.gz" "$backup_dir/data.tar.gz"; do
        if [ -f "$tar_file" ]; then
            if tar -tzf "$tar_file" >/dev/null 2>&1; then
                local entries=$(tar -tzf "$tar_file" 2>/dev/null | wc -l)
                log_ok "$(basename "$tar_file"): 包含 ${entries} 个条目，格式正常"
            else
                log_error "$(basename "$tar_file"): 压缩包损坏"
                return 1
            fi
        fi
    done

    log_ok "备份完整性验证通过"
    return 0
}

# === 停止服务 ===
stop_service() {
    log_info "停止服务..."

    local stopped=0

    # 尝试 systemd 用户服务
    if systemctl --user is-active --quiet "$SERVICE_NAME" 2>/dev/null; then
        systemctl --user stop "$SERVICE_NAME" 2>/dev/null && stopped=1
    fi

    # 尝试 systemd 系统服务
    if systemctl is-active --quiet "$SERVICE_NAME" 2>/dev/null; then
        sudo systemctl stop "$SERVICE_NAME" 2>/dev/null && stopped=1
    fi

    # kill 进程
    if pkill -f "node.*server.js" 2>/dev/null; then
        stopped=1
        sleep 2
    fi

    if [ "$stopped" -eq 1 ]; then
        log_ok "服务已停止"
    else
        log_info "没有运行中的服务"
    fi
}

# === 启动服务 ===
start_service() {
    log_info "启动服务..."

    # 优先 systemd
    if systemctl --user is-enabled "$SERVICE_NAME" 2>/dev/null; then
        systemctl --user start "$SERVICE_NAME" 2>/dev/null && {
            log_ok "服务已通过 systemd 启动"
            return
        }
    fi

    # 直接后台启动
    cd "$SCRIPT_DIR"
    nohup node server.js > /tmp/${SERVICE_NAME}.log 2>&1 &
    sleep 2
    if pgrep -f "node.*server.js" >/dev/null; then
        log_ok "服务已在后台启动 (PID: $!)"
    else
        log_warn "服务启动可能失败，请检查日志"
    fi
}

# === 执行恢复 ===
perform_restore() {
    local backup_dir="$1"
    local backup_name=$(basename "$backup_dir")

    banner "🔄 恢复备份: $backup_name"

    # 验证备份
    if ! verify_backup "$backup_dir"; then
        log_error "备份验证失败，终止恢复"
        return 1
    fi

    # 创建当前数据的备份（安全措施）
    banner "🛡️ 创建安全快照"
    local safety_backup="$BACKUP_ROOT/backup_before_restore_$(date '+%Y%m%d_%H%M%S')"
    mkdir -p "$safety_backup"

    if [ -d "$SCRIPT_DIR/data" ]; then
        log_info "备份当前数据到: $safety_backup"
        cp -r "$SCRIPT_DIR/data" "$safety_backup/data" 2>/dev/null || true
        log_ok "当前数据已备份（如有需要可从此恢复）"
    fi

    # 恢复确认
    echo ""
    echo -e "${YELLOW}⚠️  即将从以下备份恢复数据:${NC}"
    echo -e "  ${CYAN}$backup_name${NC}"
    echo ""
    echo -e "${YELLOW}⚠️  当前数据已备份到:${NC}"
    echo -e "  ${CYAN}$safety_backup${NC}"
    echo ""

    # 解压恢复
    banner "📥 解压恢复"

    # 判断备份类型
    if [ -f "$backup_dir/project.tar.gz" ]; then
        # 完整项目备份：解压到项目目录（排除 node_modules）
        log_info "恢复完整项目文件..."

        # 先清空临时目录
        rm -rf "$TEMP_DIR"
        mkdir -p "$TEMP_DIR"
        tar -xzf "$backup_dir/project.tar.gz" -C "$TEMP_DIR" 2>/dev/null

        # 备份现有的 server.js 和 package.json 等重要文件
        local config_backup="$BACKUP_ROOT/config_backup_$(date '+%Y%m%d_%H%M%S')"
        mkdir -p "$config_backup"
        for f in server.js package.json; do
            [ -f "$SCRIPT_DIR/$f" ] && cp "$SCRIPT_DIR/$f" "$config_backup/"
        done

        # 同步数据目录
        if [ -d "$TEMP_DIR/data" ]; then
            rsync -av --delete "$TEMP_DIR/data/" "$SCRIPT_DIR/data/" 2>/dev/null
            log_ok "数据目录已恢复"
        fi

        # 同步其他文件（保留 node_modules）
        if [ -d "$TEMP_DIR/public" ]; then
            rsync -av --delete "$TEMP_DIR/public/" "$SCRIPT_DIR/public/" 2>/dev/null
            log_ok "前端文件已恢复"
        fi

        # 恢复 server.js
        if [ -f "$TEMP_DIR/server.js" ]; then
            cp "$TEMP_DIR/server.js" "$SCRIPT_DIR/server.js"
            log_ok "server.js 已恢复"
        fi

        # 恢复脚本
        for script in "$TEMP_DIR"/*.sh; do
            if [ -f "$script" ] && [ "$(basename "$script")" != "restore.sh" ]; then
                cp "$script" "$SCRIPT_DIR/"
                chmod +x "$SCRIPT_DIR/$(basename "$script")"
            fi
        done
        log_ok "脚本文件已恢复"

    elif [ -f "$backup_dir/data.tar.gz" ]; then
        # 仅数据备份
        log_info "恢复数据文件..."

        # 备份当前数据
        if [ -d "$SCRIPT_DIR/data" ]; then
            local data_backup="${SCRIPT_DIR}/data.bak.$(date '+%Y%m%d_%H%M%S')"
            mv "$SCRIPT_DIR/data" "$data_backup"
            log_info "当前数据已移动到: $data_backup"
        fi

        # 解压数据
        mkdir -p "$SCRIPT_DIR/data"
        tar -xzf "$backup_dir/data.tar.gz" -C "$SCRIPT_DIR" 2>/dev/null
        log_ok "数据已恢复"
    fi

    # 修复权限
    find "$SCRIPT_DIR/data" -type d -exec chmod 755 {} \; 2>/dev/null
    find "$SCRIPT_DIR/data" -type f -exec chmod 644 {} \; 2>/dev/null
    find "$SCRIPT_DIR" -name "*.sh" -exec chmod +x {} \; 2>/dev/null
    log_ok "文件权限已修复"

    # 统计恢复结果
    local json_count=$(find "$SCRIPT_DIR/data" -name "*.json" 2>/dev/null | wc -l)
    local data_size=$(du -sh "$SCRIPT_DIR/data" 2>/dev/null | cut -f1)
    log_ok "恢复完成: ${json_count} 个 JSON 文件, ${data_size}"

    # 自动重启服务
    echo ""
    read -p "是否重启服务？(Y/n): " -n 1 -r
    echo
    if [[ ! $REPLY =~ ^[Nn]$ ]]; then
        start_service
    else
        log_info "请手动启动服务: systemctl --user start $SERVICE_NAME 或 cd $SCRIPT_DIR && node server.js"
    fi

    echo ""
    echo -e "${GREEN}🎉 恢复完成！${NC}"

    return 0
}

# === 自动恢复最新备份 ===
auto_restore() {
    banner "🤖 自动恢复最新备份"

    local latest=$(ls -1dt "$BACKUP_ROOT"/backup_* 2>/dev/null | head -1)
    if [ -z "$latest" ]; then
        log_error "没有可用的备份"
        exit 1
    fi

    log_info "自动选择最新备份: $(basename "$latest")"
    stop_service
    perform_restore "$latest"
}

# === 交互式恢复 ===
interactive_restore() {
    clear
    echo ""
    echo -e "${CYAN}╔══════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║       中文诗词API - 备份恢复               ║${NC}"
    echo -e "${CYAN}║       Chinese Poetry API Restore            ║${NC}"
    echo -e "${CYAN}╚══════════════════════════════════════════════╝${NC}"
    echo ""

    if ! list_backups; then
        log_info "请先执行备份: bash backup.sh"
        exit 0
    fi

    echo ""
    echo -e "${CYAN}操作选项:${NC}"
    echo "  [数字]  选择对应编号的备份进行恢复"
    echo "  v       验证某个备份的完整性"
    echo "  q       退出"
    echo ""

    read -p "请选择: " choice

    case "$choice" in
        q|Q)
            echo -e "${GREEN}👋 再见${NC}"
            exit 0
            ;;
        v|V)
            echo ""
            read -p "输入要验证的备份编号: " verify_num
            if [ -n "${BACKUP_PATHS[$verify_num]}" ]; then
                verify_backup "${BACKUP_PATHS[$verify_num]}"
            else
                log_error "无效的编号"
            fi
            ;;
        *)
            if [[ "$choice" =~ ^[0-9]+$ ]] && [ -n "${BACKUP_PATHS[$choice]}" ]; then
                local target="${BACKUP_PATHS[$choice]}"
                echo ""
                echo -e "将恢复备份: ${CYAN}$(basename "$target")${NC}"
                echo ""
                read -p "确认恢复？(yes/no): " confirm
                if [ "$confirm" = "yes" ]; then
                    stop_service
                    perform_restore "$target"
                else
                    log_info "已取消恢复"
                fi
            else
                log_error "无效的选择: $choice"
            fi
            ;;
    esac
}

# === 主流程 ===
if [ $# -gt 0 ]; then
    case "$1" in
        --auto|-a)
            auto_restore
            exit $?
            ;;
        --list|-l)
            list_backups
            exit 0
            ;;
        --help|-h)
            echo "用法: $0 [选项]"
            echo ""
            echo "选项:"
            echo "  --auto, -a   自动恢复最新备份"
            echo "  --list, -l   列出所有备份"
            echo "  --help, -h   显示帮助"
            echo ""
            echo "无参数运行将进入交互式恢复界面"
            exit 0
            ;;
        *)
            log_error "未知参数: $1"
            exit 1
            ;;
    esac
else
    interactive_restore
fi

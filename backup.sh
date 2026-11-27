#!/bin/bash
# ============================================================
#  中文诗词API 备份脚本
#  功能: 完整项目备份 / 仅数据备份 / 自动清理旧备份
#  用法: bash backup.sh              # 交互式
#        bash backup.sh --auto       # 自动模式（用于 cron）
#        bash backup.sh --full       # 完整备份
#        bash backup.sh --data-only  # 仅数据
#        bash backup.sh --list       # 列出已有备份
# ============================================================
set -e

# === 颜色定义 ===
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
BLUE='\033[0;34m'; CYAN='\033[0;36m'; NC='\033[0m'

# === 配置 ===
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_NAME="chinese-poetry-api"
BACKUP_ROOT="${BACKUP_DIR:-$HOME/${PROJECT_NAME}-backups}"
TIMESTAMP=$(date '+%Y%m%d_%H%M%S')
MAX_BACKUPS=30        # 最多保留备份数
MIN_FREE_SPACE_MB=500 # 最低磁盘空间 MB

# === 工具函数 ===
log_info()  { echo -e "${BLUE}[$(date '+%H:%M:%S')]${NC} $1"; }
log_ok()    { echo -e "${GREEN}[$(date '+%H:%M:%S')]${NC} ✓ $1"; }
log_warn()  { echo -e "${YELLOW}[$(date '+%H:%M:%S')]${NC} ⚠ $1"; }
log_error() { echo -e "${RED}[$(date '+%H:%M:%S')]${NC} ✗ $1"; }

# === 计算目录大小 ===
dir_size() {
    du -sh "$1" 2>/dev/null | cut -f1
}

# === 检查磁盘空间 ===
check_disk_space() {
    local dir="$1"
    local required_mb="$2"
    mkdir -p "$dir"
    local avail_kb=$(df -k "$dir" 2>/dev/null | tail -1 | awk '{print $4}')
    local avail_mb=$((avail_kb / 1024))
    if [ "$avail_mb" -lt "$required_mb" ]; then
        log_error "磁盘空间不足: 需要 ${required_mb}MB, 可用 ${avail_mb}MB"
        return 1
    fi
    return 0
}

# === 列出已有备份 ===
list_backups() {
    echo ""
    echo -e "${CYAN}📋 已有备份列表${NC}"
    echo -e "${CYAN}========================================${NC}"

    if [ ! -d "$BACKUP_ROOT" ] || [ -z "$(ls -A "$BACKUP_ROOT" 2>/dev/null)" ]; then
        echo -e "  ${YELLOW}(暂无备份)${NC}"
        return
    fi

    # 列出按时间排序的备份
    local count=0
    for backup in $(ls -1dt "$BACKUP_ROOT"/backup_* 2>/dev/null); do
        count=$((count + 1))
        local name=$(basename "$backup")
        local time_str="${name#backup_}"
        # 格式化时间
        local year="${time_str:0:4}"; local month="${time_str:4:2}"; local day="${time_str:6:2}"
        local hour="${time_str:9:2}"; local min="${time_str:11:2}"; local sec="${time_str:13:2}"

        local size=$(dir_size "$backup")
        local type=""
        if [ -f "$backup/backup_info.json" ]; then
            type=$(grep -o '"type":"[^"]*"' "$backup/backup_info.json" 2>/dev/null | cut -d'"' -f4 || echo "")
        fi
        [ -n "$type" ] && type="($type)" || type=""

        printf "  %2d. %s-%s-%s %s:%s:%s  %6s  %s\n" \
            "$count" "$year" "$month" "$day" "$hour" "$min" "$sec" "$size" "$type"
    done
    echo ""
    echo -e "  共 ${GREEN}${count}${NC} 个备份, 存放于 ${CYAN}${BACKUP_ROOT}${NC}"
}

# === 清理旧备份 ===
cleanup_old_backups() {
    local keep=$MAX_BACKUPS
    local backups=($(ls -1dt "$BACKUP_ROOT"/backup_* 2>/dev/null))
    local total=${#backups[@]}

    if [ "$total" -le "$keep" ]; then
        return
    fi

    log_info "清理旧备份 (保留最近 ${keep} 个)..."

    local deleted=0
    for ((i=keep; i<total; i++)); do
        rm -rf "${backups[$i]}"
        deleted=$((deleted + 1))
    done

    if [ "$deleted" -gt 0 ]; then
        log_ok "已清理 ${deleted} 个旧备份"
    fi
}

# === 完整项目备份 ===
backup_full() {
    banner "📦 完整项目备份"

    local backup_dir="$BACKUP_ROOT/backup_${TIMESTAMP}"
    mkdir -p "$backup_dir"

    cd "$SCRIPT_DIR"

    # 备份信息
    local data_size=$(dir_size "data" 2>/dev/null || echo "无")
    local json_count=$(find data -name "*.json" 2>/dev/null | wc -l || echo "0")

    cat > "$backup_dir/backup_info.json" << INFO
{
  "type": "full",
  "timestamp": "$(date -Iseconds)",
  "project_dir": "$SCRIPT_DIR",
  "data_size": "$data_size",
  "json_files": $json_count,
  "node_version": "$(node -v 2>/dev/null || echo 'unknown')"
}
INFO

    # 打包整个项目（排除 node_modules 和已有备份）
    local tar_file="$backup_dir/project.tar.gz"
    log_info "打包项目文件..."

    tar -czf "$tar_file" \
        --exclude='node_modules' \
        --exclude='.git' \
        --exclude='*.log' \
        --exclude='backup_*' \
        --exclude='.workbuddy' \
        --exclude='.install-info' \
        . 2>/dev/null

    local tar_size=$(ls -lh "$tar_file" | awk '{print $5}')
    log_ok "打包完成: ${tar_size}"

    # 备份摘要
    local backup_size=$(dir_size "$backup_dir")
    log_ok "备份位置: $backup_dir"
    log_ok "备份大小: $backup_size"

    cleanup_old_backups
    echo "$backup_dir"
}

# === 仅数据备份 ===
backup_data_only() {
    banner "📊 数据备份"

    local backup_dir="$BACKUP_ROOT/backup_${TIMESTAMP}"
    mkdir -p "$backup_dir"

    cd "$SCRIPT_DIR"

    if [ ! -d "data" ]; then
        log_error "data/ 目录不存在"
        return 1
    fi

    local json_count=$(find data -name "*.json" 2>/dev/null | wc -l)
    local data_size=$(dir_size "data" 2>/dev/null || echo "未知")

    cat > "$backup_dir/backup_info.json" << INFO
{
  "type": "data_only",
  "timestamp": "$(date -Iseconds)",
  "project_dir": "$SCRIPT_DIR",
  "data_size": "$data_size",
  "json_files": $json_count
}
INFO

    local tar_file="$backup_dir/data.tar.gz"
    log_info "打包数据文件 (${json_count} 个 JSON)..."

    tar -czf "$tar_file" data/ 2>/dev/null

    local tar_size=$(ls -lh "$tar_file" | awk '{print $5}')
    log_ok "打包完成: ${tar_size}"

    local backup_size=$(dir_size "$backup_dir")
    log_ok "备份位置: $backup_dir"
    log_ok "备份大小: $backup_size"

    cleanup_old_backups
    echo "$backup_dir"
}

# === 增量备份 ===
backup_incremental() {
    banner "🔄 增量备份"

    # 找到最近一次备份
    local last_backup=$(ls -1dt "$BACKUP_ROOT"/backup_* 2>/dev/null | head -1)

    if [ -z "$last_backup" ]; then
        log_info "未找到已有备份，执行完整备份..."
        backup_full
        return
    fi

    local backup_dir="$BACKUP_ROOT/backup_${TIMESTAMP}"
    mkdir -p "$backup_dir"

    cd "$SCRIPT_DIR"

    # 使用 tar 的 --newer 选项
    local last_time=""
    if [ -f "$last_backup/backup_info.json" ]; then
        last_time=$(grep -o '"timestamp":"[^"]*"' "$last_backup/backup_info.json" | cut -d'"' -f4 || echo "")
    fi

    local json_count=$(find data -name "*.json" -newer "$last_backup" 2>/dev/null | wc -l)
    local changed_count=$(find . -newer "$last_backup" -not -path './node_modules/*' -not -path './.git/*' -not -path './backup_*' -not -path '*.log' 2>/dev/null | wc -l)

    cat > "$backup_dir/backup_info.json" << INFO
{
  "type": "incremental",
  "timestamp": "$(date -Iseconds)",
  "project_dir": "$SCRIPT_DIR",
  "based_on": "$(basename "$last_backup")",
  "changed_files": $changed_count
}
INFO

    if [ "$changed_count" -eq 0 ]; then
        log_info "自上次备份以来无变更，跳过备份"
        rm -rf "$backup_dir"
        return
    fi

    log_info "打包 ${changed_count} 个变更文件..."

    # 仅打包变更的 .json 文件和非 node_modules 文件
    find . -newer "$last_backup" \
        -not -path './node_modules/*' \
        -not -path './.git/*' \
        -not -path './backup_*' \
        -not -name '*.log' \
        -type f 2>/dev/null | \
        tar -czf "$backup_dir/data.tar.gz" -T - 2>/dev/null

    local tar_size=$(ls -lh "$backup_dir/data.tar.gz" 2>/dev/null | awk '{print $5}')
    log_ok "打包完成: ${tar_size}"

    local backup_size=$(dir_size "$backup_dir")
    log_ok "备份位置: $backup_dir"
    log_ok "备份大小: $backup_size"
    log_ok "基于: $(basename "$last_backup")"

    echo "$backup_dir"
}

# === 主界面 ===
main_menu() {
    clear
    echo ""
    echo -e "${CYAN}╔══════════════════════════════════════════════╗${NC}"
    echo -e "${CYAN}║       中文诗词API - 备份管理               ║${NC}"
    echo -e "${CYAN}║       Chinese Poetry API Backup             ║${NC}"
    echo -e "${CYAN}╚══════════════════════════════════════════════╝${NC}"
    echo ""

    echo -e "  项目目录: ${GREEN}$SCRIPT_DIR${NC}"
    echo -e "  备份目录: ${GREEN}$BACKUP_ROOT${NC}"
    echo ""

    # 磁盘空间
    local avail=$(df -h "$BACKUP_ROOT" 2>/dev/null | tail -1 | awk '{print $4}')
    echo -e "  磁盘可用: ${GREEN}${avail}${NC}"
    echo ""

    list_backups

    echo ""
    echo -e "${CYAN}操作选项:${NC}"
    echo "  1) 完整备份（项目全部文件，不含 node_modules）"
    echo "  2) 仅数据备份（只备份 data/ 目录）"
    echo "  3) 增量备份（仅备份上次以来的变更）"
    echo "  0) 退出"
    echo ""

    read -p "请选择 (0-3): " -n 1 -r
    echo ""

    case $REPLY in
        1) backup_full ;;
        2) backup_data_only ;;
        3) backup_incremental ;;
        0)
            echo -e "${GREEN}👋 再见${NC}"
            exit 0
            ;;
        *)
            echo -e "${RED}无效选择${NC}"
            ;;
    esac
}

# === 命令行参数处理 ===
banner() {
    echo ""
    echo -e "${CYAN}========================================${NC}"
    echo -e "${CYAN}  $1${NC}"
    echo -e "${CYAN}========================================${NC}"
}

if [ $# -gt 0 ]; then
    case "$1" in
        --auto|-a)
            # 自动模式：检查空间后直接备份
            check_disk_space "$BACKUP_ROOT" "$MIN_FREE_SPACE_MB" || exit 1
            backup_data_only > /dev/null
            exit $?
            ;;
        --full|-f)
            check_disk_space "$BACKUP_ROOT" "$MIN_FREE_SPACE_MB" || exit 1
            backup_full
            exit $?
            ;;
        --data-only|-d)
            check_disk_space "$BACKUP_ROOT" "$MIN_FREE_SPACE_MB" || exit 1
            backup_data_only
            exit $?
            ;;
        --incremental|-i)
            check_disk_space "$BACKUP_ROOT" "$MIN_FREE_SPACE_MB" || exit 1
            backup_incremental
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
            echo "  --auto, -a       自动模式（用于 cron 定时任务）"
            echo "  --full, -f       完整项目备份"
            echo "  --data-only, -d  仅备份数据目录"
            echo "  --incremental, -i 增量备份"
            echo "  --list, -l       列出已有备份"
            echo "  --help, -h       显示帮助"
            exit 0
            ;;
        *)
            log_error "未知参数: $1"
            log_info "使用 --help 查看帮助"
            exit 1
            ;;
    esac
else
    # 交互模式
    main_menu
fi

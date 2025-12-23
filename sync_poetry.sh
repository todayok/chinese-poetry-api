#!/bin/bash

# 配置变量
SOURCE_DIR="$HOME/share/chinese-poetry-api"
TARGET_DIR="$HOME/chinese-poetry-api"
LOG_FILE="$HOME/sync-poetry-api.log"

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# 日志函数
log_message() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

# 检查目录是否存在
check_directories() {
    if [ ! -d "$SOURCE_DIR" ]; then
        log_message "${RED}错误：源目录不存在 $SOURCE_DIR${NC}"
        return 1
    fi
    
    if [ ! -d "$TARGET_DIR" ]; then
        log_message "${YELLOW}警告：目标目录不存在，正在创建...${NC}"
        mkdir -p "$TARGET_DIR"
    fi
    
    return 0
}

# 同步函数
sync_project() {
    local direction="$1"
    
    case $direction in
        "dev-to-prod")
            log_message "${GREEN}同步：开发 → 生产环境${NC}"
            rsync -avh --progress --delete \
                --exclude={'.git','node_modules','.env','*.log','*.tmp','temp/','cache/'} \
                --exclude='*.sqlite' \
                --exclude='*.db' \
                "$SOURCE_DIR/" "$TARGET_DIR/"
            ;;
        "prod-to-dev")
            log_message "${GREEN}同步：生产 → 开发环境${NC}"
            rsync -avh --progress --delete \
                --exclude={'.git','node_modules','.env','*.log','*.tmp','temp/','cache/'} \
                --exclude='*.sqlite' \
                --exclude='*.db' \
                "$TARGET_DIR/" "$SOURCE_DIR/"
            ;;
        *)
            log_message "${RED}错误：未知的同步方向${NC}"
            echo "用法: $0 [dev-to-prod|prod-to-dev]"
            return 1
            ;;
    esac
    
    return $?
}

# 显示差异
show_differences() {
    log_message "${YELLOW}显示文件差异（仅前10个文件）...${NC}"
    diff -rq --exclude=".git" --exclude="node_modules" \
        "$SOURCE_DIR" "$TARGET_DIR" | head -20
}

# 主函数
main() {
    log_message "========== 开始同步脚本 =========="
    
    # 检查目录
    if ! check_directories; then
        exit 1
    fi
    
    # 获取同步方向
    SYNC_DIRECTION="${1:-dev-to-prod}"
    
    # 执行同步
    sync_project "$SYNC_DIRECTION"
    SYNC_STATUS=$?
    
    # 显示差异
    if [ $SYNC_STATUS -eq 0 ]; then
        log_message "${GREEN}✅ 同步成功完成！${NC}"
        show_differences
    else
        log_message "${RED}❌ 同步失败！${NC}"
    fi
    
    log_message "========== 同步脚本结束 =========="
    
    return $SYNC_STATUS
}

# 执行主函数
main "$@"

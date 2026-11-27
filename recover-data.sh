#!/bin/bash

# 🛡️ 中文诗词API数据恢复脚本
# 用于恢复意外删除的诗词数据

set -e

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m'

# 配置
DEV_DIR="$HOME/share/chinese-poetry-api"
DEPLOY_DIR="$HOME/chinese-poetry-api"
BACKUP_DIR="$HOME/chinese-poetry-api-backup"
TEMP_DIR="/tmp/poetry-recovery-$(date +%s)"

echo "🛡️ 中文诗词API数据恢复工具"
echo "=========================="

# 检查数据目录状态
check_data_status() {
    echo -e "${BLUE}📊 检查数据目录状态...${NC}"
    
    if [ -d "$DEPLOY_DIR/data" ]; then
        local file_count=$(find "$DEPLOY_DIR/data" -name "*.json" 2>/dev/null | wc -l)
        local dir_size=$(du -sh "$DEPLOY_DIR/data" 2>/dev/null | cut -f1)
        echo -e "${GREEN}✅ 部署目录数据: $file_count 个文件, $dir_size${NC}"
    else
        echo -e "${RED}❌ 部署目录数据不存在${NC}"
    fi
    
    if [ -d "$DEV_DIR/data" ]; then
        local file_count=$(find "$DEV_DIR/data" -name "*.json" 2>/dev/null | wc -l)
        local dir_size=$(du -sh "$DEV_DIR/data" 2>/dev/null | cut -f1)
        echo -e "${GREEN}✅ 开发目录数据: $file_count 个文件, $dir_size${NC}"
    else
        echo -e "${RED}❌ 开发目录数据不存在${NC}"
    fi
    
    if [ -d "$BACKUP_DIR" ]; then
        local backup_count=$(ls -1d "$BACKUP_DIR"/backup_* 2>/dev/null | wc -l)
        echo -e "${GREEN}✅ 备份目录: $backup_count 个备份${NC}"
    else
        echo -e "${YELLOW}⚠️ 备份目录不存在${NC}"
    fi
    echo ""
}

# 从开发目录恢复
recover_from_dev() {
    echo -e "${YELLOW}🔄 从开发目录恢复数据...${NC}"
    
    if [ ! -d "$DEV_DIR/data" ]; then
        echo -e "${RED}❌ 开发目录没有数据文件${NC}"
        return 1
    fi
    
    # 备份现有数据（如果存在）
    if [ -d "$DEPLOY_DIR/data" ]; then
        echo -e "${BLUE}💾 备份现有数据...${NC}"
        local backup_name="data_backup_$(date +%Y%m%d_%H%M%S)"
        cp -r "$DEPLOY_DIR/data" "$BACKUP_DIR/$backup_name" 2>/dev/null || true
    fi
    
    # 恢复数据
    cp -r "$DEV_DIR/data" "$DEPLOY_DIR/"
    echo -e "${GREEN}✅ 数据已从开发目录恢复${NC}"
    
    # 验证恢复
    local file_count=$(find "$DEPLOY_DIR/data" -name "*.json" 2>/dev/null | wc -l)
    local dir_size=$(du -sh "$DEPLOY_DIR/data" 2>/dev/null | cut -f1)
    echo -e "${GREEN}📊 恢复结果: $file_count 个文件, $dir_size${NC}"
}

# 从备份恢复
recover_from_backup() {
    echo -e "${YELLOW}🔄 从备份恢复数据...${NC}"
    
    if [ ! -d "$BACKUP_DIR" ]; then
        echo -e "${RED}❌ 备份目录不存在${NC}"
        return 1
    fi
    
    # 显示可用备份
    local backups=($(ls -1d "$BACKUP_DIR"/backup_* 2>/dev/null | sort -r))
    if [ ${#backups[@]} -eq 0 ]; then
        echo -e "${RED}❌ 没有找到备份文件${NC}"
        return 1
    fi
    
    echo -e "${BLUE}📋 可用备份:${NC}"
    for i in "${!backups[@]}"; do
        local backup_name=$(basename "${backups[$i]}")
        local backup_time=$(stat -c %y "${backups[$i]}/data" 2>/dev/null | cut -d' ' -f1,2 | cut -d'.' -f1)
        local file_count=$(find "${backups[$i]}/data" -name "*.json" 2>/dev/null | wc -l 2>/dev/null || echo "0")
        echo "  $((i+1)). $backup_name (时间: $backup_time, 文件: $file_count)"
    done
    
    echo ""
    echo -n -e "${CYAN}选择备份 (1-${#backups[@]}): ${NC}"
    read -r choice
    
    if [[ $choice =~ ^[0-9]+$ ]] && [ $choice -ge 1 ] && [ $choice -le ${#backups[@]} ]; then
        local selected_backup="${backups[$((choice-1))]}"
        
        if [ ! -d "$selected_backup/data" ]; then
            echo -e "${RED}❌ 选择的备份中没有数据目录${NC}"
            return 1
        fi
        
        # 备份现有数据
        if [ -d "$DEPLOY_DIR/data" ]; then
            echo -e "${BLUE}💾 备份现有数据...${NC}"
            local backup_name="data_backup_$(date +%Y%m%d_%H%M%S)"
            cp -r "$DEPLOY_DIR/data" "$BACKUP_DIR/$backup_name"
        fi
        
        # 恢复数据
        echo -e "${BLUE}🔄 恢复数据中...${NC}"
        cp -r "$selected_backup/data" "$DEPLOY_DIR/"
        
        echo -e "${GREEN}✅ 数据已从备份恢复${NC}"
        
        # 验证恢复
        local file_count=$(find "$DEPLOY_DIR/data" -name "*.json" 2>/dev/null | wc -l)
        local dir_size=$(du -sh "$DEPLOY_DIR/data" 2>/dev/null | cut -f1)
        echo -e "${GREEN}📊 恢复结果: $file_count 个文件, $dir_size${NC}"
    else
        echo -e "${RED}❌ 无效选择${NC}"
        return 1
    fi
}

# 重新下载数据
download_new_data() {
    echo -e "${YELLOW}🔄 重新下载诗词数据...${NC}"
    
    # 创建临时目录
    mkdir -p "$TEMP_DIR"
    cd "$TEMP_DIR"
    
    echo -e "${BLUE}📥 下载诗经数据...${NC}"
    if curl -fsSL "https://raw.githubusercontent.com/chinese-poetry/chinese-poetry/master/诗经/shijing.json" > shijing.json; then
        echo -e "${GREEN}✅ 诗经数据下载成功${NC}"
    else
        echo -e "${RED}❌ 诗经数据下载失败${NC}"
        return 1
    fi
    
    echo -e "${BLUE}📥 下载唐诗数据...${NC}"
    if curl -fsSL "https://raw.githubusercontent.com/chinese-poetry/chinese-poetry/master/全唐诗/authors.tang.json" > authors.tang.json; then
        echo -e "${GREEN}✅ 唐诗作者数据下载成功${NC}"
    else
        echo -e "${RED}❌ 唐诗作者数据下载失败${NC}"
        return 1
    fi
    
    if curl -fsSL "https://raw.githubusercontent.com/chinese-poetry/chinese-poetry/master/全唐诗/poet.tang.0.json" > poet.tang.0.json; then
        echo -e "${GREEN}✅ 唐诗数据下载成功${NC}"
    else
        echo -e "${RED}❌ 唐诗数据下载失败${NC}"
        return 1
    fi
    
    echo -e "${BLUE}📥 下载宋词数据...${NC}"
    if curl -fsSL "https://raw.githubusercontent.com/chinese-poetry/chinese-poetry/master/宋词/authors.song.json" > authors.song.json; then
        echo -e "${GREEN}✅ 宋词作者数据下载成功${NC}"
    else
        echo -e "${RED}❌ 宋词作者数据下载失败${NC}"
        return 1
    fi
    
    if curl -fsSL "https://raw.githubusercontent.com/chinese-poetry/chinese-poetry/master/宋词/ci.song.0.json" > ci.song.0.json; then
        echo -e "${GREEN}✅ 宋词数据下载成功${NC}"
    else
        echo -e "${RED}❌ 宋词数据下载失败${NC}"
        return 1
    fi
    
    # 备份现有数据
    if [ -d "$DEPLOY_DIR/data" ]; then
        echo -e "${BLUE}💾 备份现有数据...${NC}"
        local backup_name="data_backup_$(date +%Y%m%d_%H%M%S)"
        cp -r "$DEPLOY_DIR/data" "$BACKUP_DIR/$backup_name"
    fi
    
    # 创建数据目录结构
    mkdir -p "$DEPLOY_DIR/data/shijing"
    mkdir -p "$DEPLOY_DIR/data/tangshi"
    mkdir -p "$DEPLOY_DIR/data/songci"
    
    # 移动下载的文件
    if [ -f "shijing.json" ]; then
        mv shijing.json "$DEPLOY_DIR/data/shijing/"
    fi
    
    if [ -f "authors.tang.json" ] || [ -f "poet.tang.0.json" ]; then
        mv authors.tang.json poet.tang.0.json "$DEPLOY_DIR/data/tangshi/"
    fi
    
    if [ -f "authors.song.json" ] || [ -f "ci.song.0.json" ]; then
        mv authors.song.json ci.song.0.json "$DEPLOY_DIR/data/songci/"
    fi
    
    echo -e "${GREEN}✅ 数据下载和安装完成${NC}"
    
    # 验证结果
    local file_count=$(find "$DEPLOY_DIR/data" -name "*.json" 2>/dev/null | wc -l)
    local dir_size=$(du -sh "$DEPLOY_DIR/data" 2>/dev/null | cut -f1)
    echo -e "${GREEN}📊 下载结果: $file_count 个文件, $dir_size${NC}"
    
    # 清理临时文件
    cd / && rm -rf "$TEMP_DIR"
}

# 修复数据权限
fix_data_permissions() {
    echo -e "${BLUE}🔧 修复数据权限...${NC}"
    
    if [ -d "$DEPLOY_DIR/data" ]; then
        find "$DEPLOY_DIR/data" -type f -name "*.json" -exec chmod 644 {} \;
        find "$DEPLOY_DIR/data" -type d -exec chmod 755 {} \;
        echo -e "${GREEN}✅ 权限修复完成${NC}"
    fi
}

# 主菜单
main_menu() {
    while true; do
        echo ""
        echo -e "${PURPLE}🛡️ 数据恢复选项:${NC}"
        echo "1. 检查数据状态"
        echo "2. 从开发目录恢复"
        echo "3. 从备份恢复"
        echo "4. 重新下载数据"
        echo "5. 修复数据权限"
        echo "6. 退出"
        echo ""
        echo -n -e "${CYAN}选择操作 (1-6): ${NC}"
        read -r choice
        
        case $choice in
            1)
                check_data_status
                ;;
            2)
                recover_from_dev
                ;;
            3)
                recover_from_backup
                ;;
            4)
                download_new_data
                ;;
            5)
                fix_data_permissions
                ;;
            6)
                echo -e "${GREEN}👋 退出恢复工具${NC}"
                break
                ;;
            *)
                echo -e "${RED}❌ 无效选择，请重试${NC}"
                ;;
        esac
        
        echo ""
        echo -n -e "${BLUE}按回车键继续...${NC}"
        read -r
    done
}

# 显示恢复后的状态
show_recovery_result() {
    echo ""
    echo -e "${GREEN}🎉 数据恢复完成！${NC}"
    echo "=================="
    
    if [ -d "$DEPLOY_DIR/data" ]; then
        echo -e "${GREEN}📊 数据目录状态:${NC}"
        local file_count=$(find "$DEPLOY_DIR/data" -name "*.json" 2>/dev/null | wc -l)
        local dir_size=$(du -sh "$DEPLOY_DIR/data" 2>/dev/null | cut -f1)
        echo "   📁 位置: $DEPLOY_DIR/data"
        echo "   📊 文件数: $file_count"
        echo "   💾 大小: $dir_size"
        
        echo ""
        echo -e "${GREEN}📋 数据类型:${NC}"
        
        if [ -d "$DEPLOY_DIR/data/shijing" ]; then
            local shijing_count=$(find "$DEPLOY_DIR/data/shijing" -name "*.json" 2>/dev/null | wc -l)
            echo "   📖 诗经: $shijing_count 个文件"
        fi
        
        if [ -d "$DEPLOY_DIR/data/tangshi" ]; then
            local tang_count=$(find "$DEPLOY_DIR/data/tangshi" -name "*.json" 2>/dev/null | wc -l)
            echo "   📜 唐诗: $tang_count 个文件"
        fi
        
        if [ -d "$DEPLOY_DIR/data/songci" ]; then
            local ci_count=$(find "$DEPLOY_DIR/data/songci" -name "*.json" 2>/dev/null | wc -l)
            echo "   🎵 宋词: $ci_count 个文件"
        fi
        
        echo ""
        echo -e "${BLUE}🌐 验证服务:${NC}"
        cd "$DEPLOY_DIR"
        if [ -f "status.sh" ]; then
            ./status.sh
        fi
    fi
}

# 检查并创建备份目录
mkdir -p "$BACKUP_DIR"

# 检查当前状态
check_data_status

# 如果数据目录不存在或为空，直接显示主菜单
if [ ! -d "$DEPLOY_DIR/data" ] || [ -z "$(find "$DEPLOY_DIR/data" -name "*.json" 2>/dev/null)" ]; then
    echo -e "${RED}❌ 检测到数据异常！${NC}"
    echo -e "${YELLOW}💡 请选择恢复方式:${NC}"
    
    # 快速恢复选项
    if [ -d "$DEV_DIR/data" ] && [ -n "$(find "$DEV_DIR/data" -name "*.json" 2>/dev/null)" ]; then
        echo -n -e "${CYAN}是否从开发目录快速恢复？(Y/n): ${NC}"
        read -r quick_recover
        if [[ ! $quick_recover =~ ^[Nn]$ ]]; then
            recover_from_dev
            show_recovery_result
            exit 0
        fi
    fi
fi

# 显示主菜单
main_menu

# 如果执行了恢复操作，显示结果
if [ -d "$DEPLOY_DIR/data" ] && [ -n "$(find "$DEPLOY_DIR/data" -name "*.json" 2>/dev/null)" ]; then
    show_recovery_result
fi

echo ""
echo -e "${GREEN}🔧 提示: 如果服务运行异常，请重启服务${NC}"
echo "  ./restart.sh 或 poetry-restart"
echo ""
echo -e "${GREEN}📚 更多帮助: 查看 DEPLOYMENT_GUIDE.md${NC}"
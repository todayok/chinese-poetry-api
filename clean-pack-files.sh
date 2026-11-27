#!/bin/bash

# 清理 pack-*.pack 文件的安全脚本
# 支持多种 pack 文件类型的安全清理

set -e

echo "🧹 清理 pack-*.pack 文件"
echo "=================================="

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 安全检查函数
check_safety() {
    local file="$1"
    local dir=$(dirname "$file")
    
    # 检查是否在关键目录中
    if [[ "$dir" == *".git"* ]]; then
        echo -e "${YELLOW}⚠️  Git pack 文件: $file${NC}"
        return 1 # 不安全删除
    fi
    
    if [[ "$dir" == *"node_modules"* ]]; then
        echo -e "${GREEN}✅ npm pack 文件: $file${NC}"
        return 0 # 安全删除
    fi
    
    if [[ "$dir" == *"data"* ]] || [[ "$dir" == *"backup"* ]]; then
        echo -e "${YELLOW}⚠️  数据 pack 文件: $file${NC}"
        return 2 # 需要确认
    fi
    
    echo -e "${GREEN}✅ 普通 pack 文件: $file${NC}"
    return 0 # 安全删除
}

# 统计函数
show_stats() {
    echo -e "${BLUE}📊 pack 文件统计:${NC}"
    
    local total_files=0
    local total_size=0
    local git_files=0
    local npm_files=0
    local data_files=0
    
    while IFS= read -r -d '' file; do
        if [ -f "$file" ]; then
            ((total_files++))
            local size=$(stat -f%z "$file" 2>/dev/null || stat -c%s "$file" 2>/dev/null || echo 0)
            ((total_size += size))
            
            if [[ "$file" == *".git"* ]]; then
                ((git_files++))
            elif [[ "$file" == *"node_modules"* ]]; then
                ((npm_files++))
            else
                ((data_files++))
            fi
        fi
    done < <(find . -name "*.pack" -o -name "pack-*.pack" -print0 2>/dev/null)
    
    # 显示统计
    echo "   总文件数: $total_files"
    echo "   总大小: $(echo $total_size | awk '{printf "%.2f MB", $1/1024/1024}')"
    echo "   Git pack: $git_files"
    echo "   npm pack: $npm_files"
    echo "   数据 pack: $data_files"
    echo ""
}

# 扫描 pack 文件
scan_pack_files() {
    echo -e "${BLUE}🔍 扫描 pack 文件...${NC}"
    echo ""
    
    local found_files=false
    
    while IFS= read -r -d '' file; do
        if [ -f "$file" ]; then
            found_files=true
            local size=$(du -h "$file" 2>/dev/null | cut -f1)
            echo "📦 $file (大小: $size)"
            
            check_safety "$file"
            echo ""
        fi
    done < <(find . -name "*.pack" -o -name "pack-*.pack" -print0 2>/dev/null)
    
    if [ "$found_files" = false ]; then
        echo -e "${GREEN}✅ 未找到任何 pack 文件${NC}"
        echo ""
        echo "🔍 可能的原因："
        echo "1. pack 文件已被清理"
        echo "2. pack 文件在其他目录中"
        echo "3. pack 文件名格式不同"
        echo ""
        echo "💡 建议检查："
        echo "   - .git/objects/pack/ 目录"
        echo "   - npm 缓存目录"
        echo "   - 项目的临时目录"
        return 0
    fi
}

# 安全清理函数
safe_clean() {
    local confirm="$1"
    
    echo -e "${BLUE}🧹 开始安全清理...${NC}"
    echo ""
    
    local cleaned_files=0
    local cleaned_size=0
    
    while IFS= read -r -d '' file; do
        if [ -f "$file" ]; then
            check_safety "$file"
            local safety=$?
            
            # 如果是安全文件，或者用户确认删除
            if [ $safety -eq 0 ] || [ "$confirm" = "yes" ]; then
                local size=$(stat -f%z "$file" 2>/dev/null || stat -c%s "$file" 2>/dev/null || echo 0)
                
                echo -e "${GREEN}🗑️  删除: $file${NC}"
                rm -f "$file"
                
                ((cleaned_files++))
                ((cleaned_size += size))
            else
                echo -e "${YELLOW}⏭️  跳过: $file${NC}"
            fi
        fi
    done < <(find . -name "*.pack" -o -name "pack-*.pack" -print0 2>/dev/null)
    
    echo ""
    echo -e "${GREEN}✅ 清理完成:${NC}"
    echo "   删除文件数: $cleaned_files"
    echo "   释放空间: $(echo $cleaned_size | awk '{printf "%.2f MB", $1/1024/1024}')"
}

# 清理 npm 缓存
clean_npm_cache() {
    if command -v npm &> /dev/null; then
        echo -e "${BLUE}🧹 清理 npm 缓存...${NC}"
        
        NPM_CACHE=$(npm config get cache 2>/dev/null || echo "")
        if [ -n "$NPM_CACHE" ] && [ -d "$NPM_CACHE" ]; then
            echo "npm 缓存目录: $NPM_CACHE"
            npm cache clean --force
            echo -e "${GREEN}✅ npm 缓存清理完成${NC}"
        else
            echo -e "${YELLOW}⚠️  未找到 npm 缓存目录${NC}"
        fi
    else
        echo -e "${YELLOW}⚠️  npm 未安装${NC}"
    fi
}

# Git 优化
optimize_git() {
    if [ -d ".git" ]; then
        echo -e "${BLUE}🔧 Git 优化...${NC}"
        
        echo "执行 git gc..."
        git gc --aggressive --prune=now
        
        echo -e "${GREEN}✅ Git 优化完成${NC}"
    else
        echo -e "${YELLOW}⚠️  不是 Git 仓库${NC}"
    fi
}

# 主菜单
show_menu() {
    echo -e "${BLUE}📋 清理选项:${NC}"
    echo "1. 扫描 pack 文件"
    echo "2. 安全清理 pack 文件"
    echo "3. 强制清理所有 pack 文件"
    echo "4. 清理 npm 缓存"
    echo "5. Git 优化"
    echo "6. 显示统计信息"
    echo "7. 全部清理 (安全)"
    echo "0. 退出"
    echo ""
}

# 主程序
main() {
    cd "$(dirname "$0")"
    
    echo -e "${GREEN}🧹 pack 文件清理工具${NC}"
    echo "=================================="
    echo ""
    
    # 显示初始统计
    show_stats
    
    while true; do
        show_menu
        read -p "请选择操作 (0-7): " choice
        echo ""
        
        case $choice in
            1)
                scan_pack_files
                ;;
            2)
                safe_clean "no"
                ;;
            3)
                echo -e "${RED}⚠️  警告: 将删除所有 pack 文件！${NC}"
                read -p "确认继续？(yes/no): " confirm
                if [ "$confirm" = "yes" ]; then
                    safe_clean "yes"
                else
                    echo "已取消操作"
                fi
                ;;
            4)
                clean_npm_cache
                ;;
            5)
                optimize_git
                ;;
            6)
                show_stats
                ;;
            7)
                echo -e "${BLUE}🧹 执行全部清理...${NC}"
                clean_npm_cache
                optimize_git
                safe_clean "no"
                echo -e "${GREEN}✅ 全部清理完成${NC}"
                ;;
            0)
                echo -e "${GREEN}👋 退出${NC}"
                exit 0
                ;;
            *)
                echo -e "${RED}❌ 无效选择: $choice${NC}"
                ;;
        esac
        
        echo ""
        read -p "按回车继续..." -r
        clear
    done
}

# 运行主程序
main
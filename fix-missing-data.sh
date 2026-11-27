#!/bin/bash

# 🔧 修复缺失数据脚本
# 检查并补全缺失的诗词数据文件

set -e

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m'

DATA_DIR="./data"
LOG_FILE="./data_fix.log"

echo "🔧 中文诗词API数据修复工具"
echo "=========================="

# 日志函数
log_message() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

# 检查数据完整性
check_data_integrity() {
    echo -e "${BLUE}🔍 检查数据完整性...${NC}"
    
    local missing_files=()
    local total_required=0
    local found_files=0
    
    # 检查诗经
    if [ ! -f "$DATA_DIR/shijing/shijing.json" ]; then
        missing_files+=("诗经/shijing.json")
        echo -e "${RED}❌ 诗经数据缺失${NC}"
    else
        local shijing_size=$(stat -f%z "$DATA_DIR/shijing/shijing.json" 2>/dev/null || stat -c%s "$DATA_DIR/shijing/shijing.json" 2>/dev/null || echo "0")
        if [ "$shijing_size" -lt 100000 ]; then
            missing_files+=("诗经/shijing.json")
            echo -e "${RED}❌ 诗经数据过小${NC}"
        else
            echo -e "${GREEN}✅ 诗经数据正常${NC}"
            found_files=$((found_files + 1))
        fi
        total_required=$((total_required + 1))
    fi
    
    # 检查唐诗作者
    if [ ! -f "$DATA_DIR/tangshi/authors.tang.json" ]; then
        missing_files+=("全唐诗/authors.tang.json")
        echo -e "${RED}❌ 唐诗作者数据缺失${NC}"
    else
        local tang_authors_size=$(stat -f%z "$DATA_DIR/tangshi/authors.tang.json" 2>/dev/null || stat -c%s "$DATA_DIR/tangshi/authors.tang.json" 2>/dev/null || echo "0")
        if [ "$tang_authors_size" -lt 100000 ]; then
            missing_files+=("全唐诗/authors.tang.json")
            echo -e "${RED}❌ 唐诗作者数据过小${NC}"
        else
            echo -e "${GREEN}✅ 唐诗作者数据正常${NC}"
            found_files=$((found_files + 1))
        fi
        total_required=$((total_required + 1))
    fi
    
    # 检查唐诗内容
    local tang_files_count=$(find "$DATA_DIR/tangshi" -name "poet.tang.*.json" 2>/dev/null | wc -l)
    if [ "$tang_files_count" -eq 0 ]; then
        missing_files+=("全唐诗/poet.tang.0.json")
        echo -e "${RED}❌ 唐诗内容数据缺失${NC}"
    else
        echo -e "${GREEN}✅ 唐诗内容数据正常 ($tang_files_count 个文件)${NC}"
        found_files=$((found_files + 1))
    fi
    total_required=$((total_required + 1))
    
    # 检查宋词作者
    if [ ! -f "$DATA_DIR/songci/authors.song.json" ]; then
        missing_files+=("宋词/authors.song.json")
        echo -e "${RED}❌ 宋词作者数据缺失${NC}"
    else
        local song_authors_size=$(stat -f%z "$DATA_DIR/songci/authors.song.json" 2>/dev/null || stat -c%s "$DATA_DIR/songci/authors.song.json" 2>/dev/null || echo "0")
        if [ "$song_authors_size" -lt 100000 ]; then
            missing_files+=("宋词/authors.song.json")
            echo -e "${RED}❌ 宋词作者数据过小${NC}"
        else
            echo -e "${GREEN}✅ 宋词作者数据正常${NC}"
            found_files=$((found_files + 1))
        fi
        total_required=$((total_required + 1))
    fi
    
    # 检查宋词内容
    local song_files_count=$(find "$DATA_DIR/songci" -name "ci.song.*.json" 2>/dev/null | wc -l)
    if [ "$song_files_count" -eq 0 ]; then
        missing_files+=("宋词/ci.song.0.json")
        echo -e "${RED}❌ 宋词内容数据缺失${NC}"
    else
        echo -e "${GREEN}✅ 宋词内容数据正常 ($song_files_count 个文件)${NC}"
        found_files=$((found_files + 1))
    fi
    total_required=$((total_required + 1))
    
    echo ""
    echo -e "${CYAN}📊 数据完整性: $found_files/$total_required${NC}"
    
    if [ ${#missing_files[@]} -gt 0 ]; then
        echo -e "${YELLOW}📋 缺失的文件:${NC}"
        for file in "${missing_files[@]}"; do
            echo "  - $file"
        done
        return 1
    else
        echo -e "${GREEN}✅ 所有数据完整${NC}"
        return 0
    fi
}

# 修复单个文件
fix_single_file() {
    local file_path="$1"
    local output_path="$2"
    local description="$3"
    
    echo -e "${BLUE}📥 下载 $description...${NC}"
    
    # 创建目录
    mkdir -p "$(dirname "$output_path")"
    
    # 尝试多种下载方式
    local raw_url="https://raw.githubusercontent.com/chinese-poetry/chinese-poetry/master/$file_path"
    
    # 方式1：直接下载
    if curl -fsSL --max-time 60 "$raw_url" -o "$output_path" --progress-bar; then
        local file_size=$(stat -f%z "$output_path" 2>/dev/null || stat -c%s "$output_path" 2>/dev/null || echo "0")
        if [ "$file_size" -gt 100 ]; then
            echo -e "${GREEN}✅ 成功下载: $description${NC}"
            log_message "成功下载: $description ($file_size bytes)"
            return 0
        fi
    fi
    
    # 方式2：使用备用URL
    local alt_url="https://cdn.jsdelivr.net/gh/chinese-poetry/chinese-poetry@$file_path"
    echo -e "${YELLOW}⚠️ 尝试备用下载源...${NC}"
    
    if curl -fsSL --max-time 60 "$alt_url" -o "$output_path" --progress-bar; then
        local file_size=$(stat -f%z "$output_path" 2>/dev/null || stat -c%s "$output_path" 2>/dev/null || echo "0")
        if [ "$file_size" -gt 100 ]; then
            echo -e "${GREEN}✅ 备用源下载成功: $description${NC}"
            log_message "备用源下载: $description ($file_size bytes)"
            return 0
        fi
    fi
    
    echo -e "${RED}❌ 下载失败: $description${NC}"
    log_message "下载失败: $description"
    return 1
}

# 修复缺失数据
fix_missing_data() {
    echo -e "${PURPLE}🔧 开始修复缺失数据...${NC}"
    
    # 定义需要修复的文件
    declare -A files_to_fix=(
        ["诗经/shijing.json"]="$DATA_DIR/shijing/shijing.json|诗经数据"
        ["全唐诗/authors.tang.json"]="$DATA_DIR/tangshi/authors.tang.json|唐诗作者数据"
        ["全唐诗/poet.tang.0.json"]="$DATA_DIR/tangshi/poet.tang.0.json|唐诗内容数据"
        ["宋词/authors.song.json"]="$DATA_DIR/songci/authors.song.json|宋词作者数据"
        ["宋词/ci.song.0.json"]="$DATA_DIR/songci/ci.song.0.json|宋词内容数据"
    )
    
    local fixed_count=0
    local total_count=0
    
    for file_path in "${!files_to_fix[@]}"; do
        IFS='|' read -r output_path description <<< "${files_to_fix[$file_path]}"
        
        # 检查文件是否存在且大小正常
        if [ ! -f "$output_path" ]; then
            total_count=$((total_count + 1))
            echo -e "${YELLOW}📥 修复: $description${NC}"
            if fix_single_file "$file_path" "$output_path" "$description"; then
                fixed_count=$((fixed_count + 1))
            fi
        else
            local file_size=$(stat -f%z "$output_path" 2>/dev/null || stat -c%s "$output_path" 2>/dev/null || echo "0")
            if [ "$file_size" -lt 100 ]; then
                total_count=$((total_count + 1))
                echo -e "${YELLOW}📥 重新下载: $description (文件过小)${NC}"
                if fix_single_file "$file_path" "$output_path" "$description"; then
                    fixed_count=$((fixed_count + 1))
                fi
            fi
        fi
    done
    
    echo ""
    echo -e "${GREEN}📊 修复结果: $fixed_count/$total_count 成功${NC}"
    
    if [ $fixed_count -gt 0 ]; then
        return 0
    else
        return 1
    fi
}

# 验证修复结果
verify_fix() {
    echo -e "${BLUE}🔍 验证修复结果...${NC}"
    
    # 重新检查数据完整性
    if check_data_integrity; then
        echo -e "${GREEN}🎉 数据修复成功！${NC}"
        return 0
    else
        echo -e "${RED}❌ 数据修复不完整${NC}"
        return 1
    fi
}

# 显示统计信息
show_statistics() {
    if [ -d "$DATA_DIR" ]; then
        echo ""
        echo -e "${PURPLE}📊 当前数据统计:${NC}"
        echo "=================="
        
        local total_files=$(find "$DATA_DIR" -name "*.json" 2>/dev/null | wc -l)
        local total_size=$(du -sh "$DATA_DIR" 2>/dev/null | cut -f1)
        
        echo -e "${GREEN}📁 数据目录: $DATA_DIR${NC}"
        echo -e "${GREEN}📊 JSON文件数: $total_files${NC}"
        echo -e "${GREEN}💾 总大小: $total_size${NC}"
        
        # 按类型统计
        for dir_type in "shijing" "tangshi" "songci"; do
            if [ -d "$DATA_DIR/$dir_type" ]; then
                local dir_files=$(find "$DATA_DIR/$dir_type" -name "*.json" 2>/dev/null | wc -l)
                local dir_size=$(du -sh "$DATA_DIR/$dir_type" 2>/dev/null | cut -f1)
                case $dir_type in
                    "shijing")
                        echo -e "${GREEN}📖 诗经文件: $dir_files 个 ($dir_size)${NC}"
                        ;;
                    "tangshi")
                        echo -e "${GREEN}📜 唐诗文件: $dir_files 个 ($dir_size)${NC}"
                        ;;
                    "songci")
                        echo -e "${GREEN}🎵 宋词文件: $dir_files 个 ($dir_size)${NC}"
                        ;;
                esac
            fi
        done
    fi
}

# 测试API响应
test_api_connectivity() {
    echo -e "${BLUE}🌐 测试API连接性...${NC}"
    
    # 测试GitHub raw
    if curl -I -s --max-time 10 "https://raw.githubusercontent.com/chinese-poetry/chinese-poetry/master/README.md" | head -1 | grep -q "200 OK"; then
        echo -e "${GREEN}✅ GitHub Raw API 正常${NC}"
    else
        echo -e "${RED}❌ GitHub Raw API 异常${NC}"
    fi
    
    # 测试CDN
    if curl -I -s --max-time 10 "https://cdn.jsdelivr.net/gh/chinese-poetry/chinese-poetry@master/README.md" | head -1 | grep -q "200 OK"; then
        echo -e "${GREEN}✅ jsDelivr CDN 正常${NC}"
    else
        echo -e "${RED}❌ jsDelivr CDN 异常${NC}"
    fi
}

# 主函数
main() {
    log_message "开始数据修复检查"
    
    # 测试网络连接
    test_api_connectivity
    
    # 检查数据完整性
    if ! check_data_integrity; then
        echo ""
        echo -n -e "${CYAN}是否开始修复缺失数据？(y/N): ${NC}"
        read -r response
        if [[ $response =~ ^[Yy]$ ]]; then
            # 修复数据
            if fix_missing_data; then
                sleep 2
                # 验证修复结果
                verify_fix
            fi
        else
            echo -e "${YELLOW}❌ 用户取消修复操作${NC}"
            exit 0
        fi
    fi
    
    # 显示统计信息
    show_statistics
    
    log_message "数据修复检查完成"
    
    echo ""
    echo -e "${GREEN}🎉 数据修复完成！${NC}"
    echo -e "${BLUE}💡 提示: 如果仍有问题，可以尝试:${NC}"
    echo "  1. 运行 './recover-data.sh' 进行数据恢复"
    echo "  2. 运行 './download_poetry_data_api.sh all' 重新下载"
    echo "  3. 手动检查网络连接"
}

# 检查数据目录是否存在
if [ ! -d "$DATA_DIR" ]; then
    mkdir -p "$DATA_DIR"
    echo -e "${YELLOW}📁 创建数据目录: $DATA_DIR${NC}"
fi

# 执行主函数
main "$@"
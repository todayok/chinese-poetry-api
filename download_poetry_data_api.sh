#!/bin/bash

# 📚 诗词数据下载脚本 - GitHub API版本
# 使用GitHub API下载文件，支持重试和更好的错误处理

# 配置变量
DATA_DIR="./data"
LOG_FILE="./data_download.log"
API_BASE="https://api.github.com/repos/chinese-poetry/chinese-poetry/contents"
RAW_BASE="https://raw.githubusercontent.com/chinese-poetry/chinese-poetry/master"

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 日志函数
log_message() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

# 创建数据目录
create_data_dir() {
    if [ ! -d "$DATA_DIR" ]; then
        log_message "${YELLOW}创建数据目录: $DATA_DIR${NC}"
        mkdir -p "$DATA_DIR"
    fi
}

# 通过API下载单个文件
download_via_api() {
    local api_path="$1"
    local file="$2"
    local desc="$3"
    
    log_message "${BLUE}通过API下载 $desc...${NC}"
    
    # 对中文路径进行URL编码
    local encoded_api_path=$(echo "$api_path" | sed 's/诗经/%E8%AF%97%E7%BB%8F/g' | sed 's/全唐诗/%E5%85%A8%E5%94%90%E8%AF%97/g' | sed 's/宋词/%E5%AE%8B%E8%AF%8D/g' | sed 's/论语/%E8%AE%BA%E8%AF%AD/g' | sed 's/楚辞/%E6%A5%9A%E8%BE%9E/g' | sed 's/四书五经/%E5%9B%9B%E4%B9%A6%E4%BA%94%E7%BB%8F/g' | sed 's/蒙学/%E8%92%99%E5%AD%A6/g')
    
    # 获取文件信息
    local api_url="$API_BASE/$encoded_api_path"
    
    # 先尝试直接下载raw文件
    local raw_url="$RAW_BASE/$api_path"
    log_message "${BLUE}尝试直接下载: $desc${NC}"
    
    if curl -fsSL "$raw_url" -o "$file" --progress-bar --max-time 300; then
        local file_size=$(stat -f%z "$file" 2>/dev/null || stat -c%s "$file" 2>/dev/null || echo "0")
        if [ "$file_size" -gt 100 ]; then
            log_message "${GREEN}✅ 直接下载成功: $(basename "$file")${NC}"
            return 0
        else
            log_message "${YELLOW}⚠️ 文件太小，尝试API方式${NC}"
        fi
    fi
    
    # 备用方案：通过GitHub API下载
    log_message "${BLUE}尝试API下载: $desc${NC}"
    
    if curl -fsSL -H "User-Agent: chinese-poetry-api/1.0" "$api_url" > /tmp/api_response.json; then
        # 提取下载URL和内容
        local download_url=$(cat /tmp/api_response.json | grep -o '"download_url":"[^"]*"' | cut -d'"' -f4)
        local content=$(cat /tmp/api_response.json | grep -o '"content":"[^"]*"' | cut -d'"' -f4)
        
        if [ -n "$download_url" ]; then
            # 尝试通过API获取的URL下载
            if curl -fsSL "$download_url" -o "$file" --progress-bar --max-time 300; then
                local file_size=$(stat -f%z "$file" 2>/dev/null || stat -c%s "$file" 2>/dev/null || echo "0")
                if [ "$file_size" -gt 100 ]; then
                    log_message "${GREEN}✅ API下载成功: $(basename "$file")${NC}"
                    return 0
                fi
            fi
        fi
        
        if [ -n "$content" ]; then
            # 最后备用方案：解码base64内容
            echo "$content" | base64 -d > "$file"
            local file_size=$(stat -f%z "$file" 2>/dev/null || stat -c%s "$file" 2>/dev/null || echo "0")
            if [ "$file_size" -gt 100 ]; then
                log_message "${GREEN}✅ 成功下载（Base64解码）: $(basename "$file")${NC}"
                return 0
            fi
        fi
    fi
    
    log_message "${RED}❌ 下载失败: $desc${NC}"
    return 1
}

# 带重试的下载函数
download_with_retry() {
    local max_retries=3
    local retry_delay=5
    local count=0
    
    while [ $count -lt $max_retries ]; do
        if download_via_api "$1" "$2" "$3"; then
            return 0
        fi
        
        count=$((count + 1))
        if [ $count -lt $max_retries ]; then
            log_message "${YELLOW}等待 $retry_delay 秒后重试 (${count}/$max_retries)...${NC}"
            sleep $retry_delay
            retry_delay=$((retry_delay * 2))
        fi
    done
    
    log_message "${RED}❌ 达到最大重试次数，放弃下载: $3${NC}"
    return 1
}

# 下载诗经数据（优先测试）
download_shijing() {
    log_message "${YELLOW}开始下载诗经数据...${NC}"
    
    local shijing_dir="$DATA_DIR/诗经"
    mkdir -p "$shijing_dir"
    
    download_with_retry "诗经/shijing.json" "$shijing_dir/shijing.json" "诗经数据"
}

# 下载唐诗数据
download_tang_poetry() {
    log_message "${YELLOW}开始下载唐诗数据...${NC}"
    
    local tang_dir="$DATA_DIR/全唐诗"
    mkdir -p "$tang_dir"
    
    # 下载作者信息
    download_with_retry "全唐诗/authors.tang.json" "$tang_dir/authors.tang.json" "唐代作者信息"
    
    # 下载几个唐诗文件进行测试
    declare -a tang_files=(
        "全唐诗/poet.tang.0.json"
        "全唐诗/poet.tang.1000.json"
        "全唐诗/poet.tang.2000.json"
    )
    
    for file in "${tang_files[@]}"; do
        local filename=$(basename "$file")
        local filepath="$tang_dir/$filename"
        download_with_retry "$file" "$filepath" "唐诗数据 - $filename"
        
        if [ -f "$filepath" ]; then
            local size=$(du -h "$filepath" 2>/dev/null | cut -f1 || echo "未知")
            log_message "${GREEN}📄 文件大小: $size${NC}"
        fi
    done
}

# 下载宋词数据
download_song_ci() {
    log_message "${YELLOW}开始下载宋词数据...${NC}"
    
    local songci_dir="$DATA_DIR/宋词"
    mkdir -p "$songci_dir"
    
    # 下载作者信息
    download_with_retry "宋词/authors.song.json" "$songci_dir/authors.song.json" "宋代词人信息"
    
    # 下载几个宋词文件进行测试
    declare -a songci_files=(
        "宋词/ci.song.0.json"
        "宋词/ci.song.1000.json"
        "宋词/ci.song.2000.json"
    )
    
    for file in "${songci_files[@]}"; do
        local filename=$(basename "$file")
        local filepath="$songci_dir/$filename"
        download_with_retry "$file" "$filepath" "宋词数据 - $filename"
        
        if [ -f "$filepath" ]; then
            local size=$(du -h "$filepath" 2>/dev/null | cut -f1 || echo "未知")
            log_message "${GREEN}📄 文件大小: $size${NC}"
        fi
    done
}

# 下载宋诗数据
download_song_shi() {
    log_message "${YELLOW}开始下载宋诗数据...${NC}"
    
    local songshi_dir="$DATA_DIR/全唐诗"
    mkdir -p "$songshi_dir"
    
    declare -a files=(
        "全唐诗/poet.song.0.json"
        "全唐诗/poet.song.1000.json"
        "全唐诗/poet.song.2000.json"
    )
    
    for file in "${files[@]}"; do
        local filename=$(basename "$file")
        download_with_retry "$file" "$songshi_dir/$filename" "宋诗数据 - $filename"
    done
}

# 下载元曲数据
download_yuanqu() {
    log_message "${YELLOW}开始下载元曲数据...${NC}"
    local dir="$DATA_DIR/元曲"; mkdir -p "$dir"
    download_with_retry "元曲/yuanqu.json" "$dir/yuanqu.json" "元曲数据"
}

# 下载楚辞数据
download_chuci() {
    log_message "${YELLOW}开始下载楚辞数据...${NC}"
    local dir="$DATA_DIR/楚辞"; mkdir -p "$dir"
    download_with_retry "楚辞/chuci.json" "$dir/chuci.json" "楚辞数据"
}

# 下载论语数据
download_lunyu() {
    log_message "${YELLOW}开始下载论语数据...${NC}"
    local dir="$DATA_DIR/论语"; mkdir -p "$dir"
    download_with_retry "论语/lunyu.json" "$dir/lunyu.json" "论语数据"
}

# 下载纳兰性德数据
download_nalan() {
    log_message "${YELLOW}开始下载纳兰性德数据...${NC}"
    local dir="$DATA_DIR/纳兰性德"; mkdir -p "$dir"
    download_with_retry "纳兰性德/纳兰性德全集.json" "$dir/纳兰性德全集.json" "纳兰性德数据" || \
    download_with_retry "nalanxingde/nalanxingde.json" "$dir/nalanxingde.json" "纳兰性德数据(备用路径)"
}

# 下载曹操诗集
download_caocao() {
    log_message "${YELLOW}开始下载曹操诗集数据...${NC}"
    local dir="$DATA_DIR/曹操诗集"; mkdir -p "$dir"
    download_with_retry "曹操诗集/caocao.json" "$dir/caocao.json" "曹操诗集"
}

# 下载五代诗词
download_wudai() {
    log_message "${YELLOW}开始下载五代诗词数据...${NC}"
    local dir="$DATA_DIR/五代诗词"; mkdir -p "$dir"
    local subdirs=("花间集" "南唐")
    for sub in "${subdirs[@]}"; do
        mkdir -p "$dir/$sub"
    done
    download_with_retry "五代诗词/花间集/huajianji.json" "$dir/花间集/huajianji.json" "花间集" || true
    download_with_retry "五代诗词/南唐/nantang.json" "$dir/南唐/nantang.json" "南唐诗词" || true
}

# 下载幽梦影
download_youmengying() {
    log_message "${YELLOW}开始下载幽梦影数据...${NC}"
    local dir="$DATA_DIR/幽梦影"; mkdir -p "$dir"
    download_with_retry "幽梦影/youmengying.json" "$dir/youmengying.json" "幽梦影"
}

# 创建数据索引文件
create_index() {
    log_message "${YELLOW}创建数据索引文件...${NC}"
    
    local total_files=0
    local total_size=0
    
    if [ -d "$DATA_DIR" ]; then
        total_files=$(find "$DATA_DIR" -name "*.json" 2>/dev/null | wc -l)
        total_size=$(du -sh "$DATA_DIR" 2>/dev/null | cut -f1)
    fi
    
    cat > "$DATA_DIR/data_index.json" << EOF
{
    "update_time": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
    "data_sources": {
        "tangshi": "./全唐诗/",
        "songci": "./宋词/",
        "songshi": "./全唐诗/",
        "shijing": "./诗经/",
        "chuci": "./楚辞/",
        "lunyu": "./论语/",
        "yuanqu": "./元曲/",
        "nalan": "./纳兰性德/",
        "caocao": "./曹操诗集/",
        "wudai": "./五代诗词/",
        "youmengying": "./幽梦影/",
        "classics": "./classics/"
    },
    "total_files": $total_files,
    "total_size": "$total_size",
    "description": "中文诗词数据 - 本地离线版本 (通过GitHub API下载)"
}
EOF
    
    log_message "${GREEN}✅ 数据索引创建完成${NC}"
}

# 显示统计信息
show_statistics() {
    log_message "${GREEN}=========== 数据下载统计 ===========${NC}"
    
    if [ -d "$DATA_DIR" ]; then
        local total_files=$(find "$DATA_DIR" -name "*.json" 2>/dev/null | wc -l)
        local total_size=$(du -sh "$DATA_DIR" 2>/dev/null | cut -f1)
        
        log_message "${GREEN}📁 数据目录: $DATA_DIR${NC}"
        log_message "${GREEN}📊 JSON文件数: $total_files${NC}"
        log_message "${GREEN}💾 总大小: $total_size${NC}"
        
        # 列出下载的文件
        log_message "${BLUE}📋 已下载的文件:${NC}"
        find "$DATA_DIR" -name "*.json" -exec basename {} \; | sort | while read file; do
            log_message "${GREEN}  - $file${NC}"
        done
    else
        log_message "${RED}❌ 数据目录不存在${NC}"
    fi
    
    log_message "${GREEN}=================================${NC}"
}

# 清理临时文件
cleanup() {
    log_message "${YELLOW}清理临时文件...${NC}"
    rm -f /tmp/api_response.json
    log_message "${GREEN}✅ 清理完成${NC}"
}

# 主函数
main() {
    local action="${1:-test}"
    
    log_message "=========== 开始下载诗词数据 (GitHub API版本) ==========="
    log_message "操作: $action"
    
    # 创建数据目录
    create_data_dir
    
    case $action in
        "test"|"shijing")
            download_shijing
            ;;
        "tangshi"|"tang")
            download_tang_poetry
            ;;
        "songci"|"ci")
            download_song_ci
            ;;
        "songshi")
            download_song_shi
            ;;
        "yuanqu")
            download_yuanqu
            ;;
        "chuci")
            download_chuci
            ;;
        "lunyu")
            download_lunyu
            ;;
        "nalan")
            download_nalan
            ;;
        "caocao")
            download_caocao
            ;;
        "wudai")
            download_wudai
            ;;
        "youmengying")
            download_youmengying
            ;;
        "all")
            download_shijing
            download_chuci
            download_lunyu
            download_tang_poetry
            download_song_ci
            download_song_shi
            download_yuanqu
            download_nalan
            download_caocao
            download_wudai
            download_youmengying
            ;;
        "index")
            create_index
            ;;
        "stats")
            show_statistics
            ;;
        *)
            echo "用法: $0 [test|tangshi|songci|songshi|yuanqu|chuci|lunyu|nalan|caocao|wudai|youmengying|shijing|all|index|stats]"
            echo ""
            echo "选项说明："
            echo "  test         - 测试下载诗经文件（推荐首先测试）"
            echo "  shijing      - 仅下载诗经数据"
            echo "  tangshi      - 仅下载唐诗数据"
            echo "  songci       - 仅下载宋词数据"
            echo "  songshi      - 仅下载宋诗数据"
            echo "  yuanqu       - 仅下载元曲数据"
            echo "  chuci        - 仅下载楚辞数据"
            echo "  lunyu        - 仅下载论语数据"
            echo "  nalan        - 仅下载纳兰性德数据"
            echo "  caocao       - 仅下载曹操诗集"
            echo "  wudai        - 仅下载五代诗词"
            echo "  youmengying  - 仅下载幽梦影"
            echo "  all          - 下载所有数据"
            echo "  index        - 创建数据索引"
            echo "  stats        - 显示下载统计"
            exit 1
            ;;
    esac
    
    # 如果下载了数据，创建索引并显示统计
    if [[ "$action" =~ ^(test|shijing|tangshi|songci|songshi|yuanqu|chuci|lunyu|nalan|caocao|wudai|youmengying|all)$ ]]; then
        create_index
        show_statistics
    fi
    
    cleanup
    
    log_message "=========== 数据下载完成 ==========="
    log_message "${GREEN}🎉 数据已下载到 $DATA_DIR${NC}"
    log_message "${BLUE}💡 提示：如果下载失败，请检查网络连接或稍后重试${NC}"
}

# 检查依赖
check_dependencies() {
    if ! command -v curl &> /dev/null; then
        log_message "${RED}❌ 错误：需要安装 curl${NC}"
        exit 1
    fi
    
    if ! command -v base64 &> /dev/null; then
        log_message "${RED}❌ 错误：需要安装 base64${NC}"
        exit 1
    fi
}

# 执行前检查
check_dependencies

# 执行主函数
main "$@"
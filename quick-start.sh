#!/bin/bash

# 🚀 中文诗词API快速启动脚本
# 解决数据路径问题的专用启动脚本

set -e

# 颜色输出
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

# 项目路径
PROJECT_DIR="$HOME/chinese-poetry-api"
SHARE_DIR="$HOME/share/chinese-poetry-api"

echo -e "${BLUE}🚀 中文诗词API快速启动脚本${NC}"
echo "=================================="

# 检查项目目录
if [ ! -d "$PROJECT_DIR" ]; then
    echo -e "${RED}❌ 项目目录不存在: $PROJECT_DIR${NC}"
    exit 1
fi

# 进入项目目录
cd "$PROJECT_DIR"
echo -e "${BLUE}📁 当前目录: $(pwd)${NC}"

# 检查并复制数据目录
if [ ! -d "data" ]; then
    if [ -d "$SHARE_DIR/data" ]; then
        echo -e "${YELLOW}📊 复制数据目录...${NC}"
        cp -r "$SHARE_DIR/data" .
        echo -e "${GREEN}✅ 数据目录已复制${NC}"
    else
        echo -e "${RED}❌ 找不到数据目录${NC}"
        exit 1
    fi
fi

# 检查依赖
if [ ! -d "node_modules" ]; then
    echo -e "${YELLOW}📦 安装依赖...${NC}"
    npm install
fi

# 检查现有进程
if pgrep -f "node server.js" > /dev/null; then
    echo -e "${YELLOW}⚠️ 检测到服务已在运行，先停止...${NC}"
    pkill -f "node server.js" || true
    sleep 2
fi

# 启动服务
echo -e "${GREEN}🚀 启动服务...${NC}"
npm start
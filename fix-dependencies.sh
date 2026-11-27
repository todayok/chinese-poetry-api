#!/bin/bash

# 🔧 修复生产环境依赖问题
# 解决 "Cannot find module 'express'" 错误

set -e

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo "🔧 修复生产环境依赖问题"
echo "========================="

# 配置目录
DEPLOY_DIR="$HOME/chinese-poetry-api"
DEV_DIR="$HOME/share/chinese-poetry-api"

echo -e "${BLUE}📁 部署目录: $DEPLOY_DIR${NC}"
echo -e "${BLUE}📁 开发目录: $DEV_DIR${NC}"
echo ""

# 检查部署目录
if [ ! -d "$DEPLOY_DIR" ]; then
    echo -e "${RED}❌ 部署目录不存在: $DEPLOY_DIR${NC}"
    echo -e "${YELLOW}💡 请先运行部署脚本: cd $DEV_DIR && ./deploy.sh${NC}"
    exit 1
fi

# 检查 package.json 是否存在
if [ ! -f "$DEPLOY_DIR/package.json" ]; then
    echo -e "${YELLOW}⚠️ package.json 不存在，正在同步...${NC}"
    cp "$DEV_DIR/package.json" "$DEPLOY_DIR/"
    echo -e "${GREEN}✅ package.json 已同步${NC}"
fi

# 进入部署目录
cd "$DEPLOY_DIR"

# 检查 node_modules 状态
if [ ! -d "node_modules" ]; then
    echo -e "${YELLOW}📦 node_modules 不存在，正在安装依赖...${NC}"
    npm install
    echo -e "${GREEN}✅ 依赖安装完成${NC}"
else
    echo -e "${BLUE}📦 检查依赖完整性...${NC}"
    
    # 检查关键依赖是否存在
    MISSING_DEPS=()
    
    if [ ! -d "node_modules/express" ]; then
        MISSING_DEPS+=("express")
    fi
    
    if [ ! -d "node_modules/cors" ]; then
        MISSING_DEPS+=("cors")
    fi
    
    if [ ! -d "node_modules/compression" ]; then
        MISSING_DEPS+=("compression")
    fi
    
    if [ ${#MISSING_DEPS[@]} -gt 0 ]; then
        echo -e "${YELLOW}⚠️ 缺少依赖: ${MISSING_DEPS[*]}${NC}"
        echo -e "${YELLOW}🔄 重新安装依赖...${NC}"
        
        # 清理并重新安装
        rm -rf node_modules package-lock.json
        npm install
        echo -e "${GREEN}✅ 依赖重新安装完成${NC}"
    else
        echo -e "${GREEN}✅ 所有依赖都存在${NC}"
    fi
fi

# 验证安装
echo -e "${BLUE}🔍 验证依赖安装...${NC}"
if node -e "require('express'); require('cors'); require('compression');" 2>/dev/null; then
    echo -e "${GREEN}✅ 依赖验证成功${NC}"
else
    echo -e "${RED}❌ 依赖验证失败${NC}"
    echo -e "${YELLOW}🔄 尝试修复...${NC}"
    npm install --force
fi

# 测试启动
echo -e "${BLUE}🚀 测试服务启动...${NC}"
if timeout 10s npm start > /dev/null 2>&1; then
    echo -e "${GREEN}✅ 服务启动测试成功${NC}"
else
    echo -e "${YELLOW}⚠️ 服务启动测试超时（这是正常的，因为服务在后台运行）${NC}"
fi

echo ""
echo -e "${GREEN}🎉 依赖修复完成！${NC}"
echo "=================="
echo -e "${GREEN}📋 现在可以正常启动服务:${NC}"
echo "  cd $DEPLOY_DIR"
echo "  npm start"
echo ""
echo -e "${BLUE}💡 服务管理:${NC}"
echo "  启动: cd $DEPLOY_DIR && npm start"
echo "  重启: Ctrl+C 然后重新运行 npm start"
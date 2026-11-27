#!/bin/bash

echo "🚀 启动中文诗词API服务器..."
cd "$(dirname "$0")"

# 检查Node.js是否安装
if ! command -v node &> /dev/null; then
    echo "❌ Node.js 未安装，请先安装 Node.js"
    exit 1
fi

# 检查npm是否安装
if ! command -v npm &> /dev/null; then
    echo "❌ npm 未安装，请先安装 npm"
    exit 1
fi

# 检查node_modules是否存在，如果不存在则安装依赖
if [ ! -d "node_modules" ]; then
    echo "📦 安装依赖包..."
    npm install
fi

echo "🌐 启动服务器..."
echo "📍 访问地址: http://localhost:9100"
echo "📖 API文档: http://localhost:9100/docs"
echo "⚠️  按 Ctrl+C 停止服务器"
echo ""

# 启动服务器
npm start
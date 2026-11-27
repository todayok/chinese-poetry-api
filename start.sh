#!/bin/bash

# 中文诗词API快速启动脚本 v0.91
# 作者: 刘光永

set -e

echo "🚀 启动中文诗词API v0.91..."

# 检查Node.js
if ! command -v node &> /dev/null; then
    echo "❌ 错误: 请先安装Node.js"
    exit 1
fi

# 检查数据目录
if [ ! -d "./data" ]; then
    echo "⚠️  警告: data目录不存在，请先下载数据"
    echo "💡 提示: 运行 bash download_poetry_data_api.sh all"
    exit 1
fi

# 检查依赖
if [ ! -d "node_modules" ]; then
    echo "📦 安装依赖..."
    npm install
fi

# 启动服务
echo "🎯 启动服务端口: 9100"
echo "📖 API文档: http://localhost:9100/docs"
echo "🌐 首页: http://localhost:9100"
echo ""

NODE_ENV=production node server_local_data.js
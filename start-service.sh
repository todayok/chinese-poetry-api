#!/bin/bash

# 在部署目录启动服务的简化脚本
# 在共享目录完成同步后使用

echo "=================================="
echo "🚀 启动中文诗词API服务"
echo "=================================="

# 切换到部署目录
cd $HOME/chinese-poetry-api

# 环境检查
echo "📍 部署目录: $(pwd)"
echo "✅ package.json: $([ -f "package.json" ] && echo "存在" || echo "缺失")"
echo "✅ node_modules: $([ -d "node_modules" ] && echo "存在" || echo "缺失")"

# 确保依赖
if [ ! -d "node_modules" ]; then
    echo "📦 安装依赖..."
    npm install --no-audit --no-fund
fi

# 设置环境
export PORT=${PORT:-9100}
export HOST=${HOST:-0.0.0.0}
export NODE_ENV=${NODE_ENV:-production}

echo ""
echo "⚙️ 服务配置:"
echo "   端口: $PORT"
echo "   地址: $HOST"
echo "   模式: $NODE_ENV"

# 获取IP
SERVER_IP=$(hostname -I | awk '{print $1}' 2>/dev/null || echo "localhost")

echo ""
echo "🌐 服务访问地址:"
echo "   本地: http://localhost:$PORT"
echo "   网络: http://$SERVER_IP:$PORT"
echo "   Windows: http://192.168.1.100:$PORT"
echo ""

# 启动服务
echo "🔄 启动服务..."

# 检查PM2
if command -v pm2 &> /dev/null && [ "$USE_PM2" = "true" ]; then
    echo "使用 PM2 启动..."
    pm2 start server.js --name "chinese-poetry-api"
else
    echo "使用 npm start..."
    npm start
fi
#!/bin/bash

echo "🚀 开始同步文件..."

# 同步核心文件
cp server.js "$HOME/chinese-poetry-api/"
cp -r public "$HOME/chinese-poetry-api/"
cp package.json "$HOME/chinese-poetry-api/"
cp package-lock.json "$HOME/chinese-poetry-api/"
cp deploy.sh "$HOME/chinese-poetry-api/"

# 重启服务
cd "$HOME/chinese-poetry-api"

# 停止现有服务
pkill -f "node server.js" || true
sleep 2

# 启动服务
nohup node server.js > server.log 2>&1 &

sleep 3

if pgrep -f "node server.js" > /dev/null; then
    echo "✅ 服务同步成功并启动！"
    echo "📍 服务地址: http://192.168.1.100:9100"
else
    echo "❌ 服务启动失败"
    exit 1
fi
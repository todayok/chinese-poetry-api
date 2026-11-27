#!/bin/bash

# 从Windows开发机同步文件脚本
# 在Ubuntu服务器上运行

echo "=================================="
echo "🔄 从Windows同步文件"
echo "=================================="

# 设置路径
PROJECT_DIR="$HOME/chinese-poetry-api"
SHARE_DIR="/mnt/share/chinese-poetry-api"

echo "📍 项目目录: $PROJECT_DIR"
echo "📁 共享目录: $SHARE_DIR"

# 检查共享目录
if [ ! -d "$SHARE_DIR" ]; then
    echo "❌ 共享目录不存在: $SHARE_DIR"
    echo "   请检查网络挂载: sudo mount -t cifs //192.168.1.100/share /mnt/share -o username=guest,password="
    exit 1
fi

# 确保项目目录存在
mkdir -p "$PROJECT_DIR"
cd "$PROJECT_DIR"

# 同步文件
echo "🔄 同步文件..."
rsync -av --delete "$SHARE_DIR/" "$PROJECT_DIR/" --exclude=node_modules --exclude=.git --exclude=*.log

if [ $? -eq 0 ]; then
    echo "✅ 文件同步完成"
else
    echo "❌ 文件同步失败"
    exit 1
fi

# 设置权限
echo "🔐 设置文件权限..."
chmod +x deploy.sh
chmod +x *.js 2>/dev/null

echo "🎉 同步完成，现在可以运行: ./deploy.sh"
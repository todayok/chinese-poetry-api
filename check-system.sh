#!/bin/bash

# 中文诗词API v0.91 系统检查脚本
# 作者: 刘光永

echo "🔍 中文诗词API系统检查 v0.91"
echo "=================================="

# 检查Node.js
echo "📦 检查Node.js..."
if command -v node &> /dev/null; then
    NODE_VERSION=$(node --version)
    echo "✅ Node.js: $NODE_VERSION"
else
    echo "❌ Node.js: 未安装"
    exit 1
fi

# 检查npm
echo "📦 检查npm..."
if command -v npm &> /dev/null; then
    NPM_VERSION=$(npm --version)
    echo "✅ npm: $NPM_VERSION"
else
    echo "❌ npm: 未安装"
    exit 1
fi

# 检查端口占用
echo "🌐 检查端口9100..."
if lsof -i :9100 &> /dev/null; then
    echo "⚠️  端口9100被占用"
    lsof -i :9100 | head -2
else
    echo "✅ 端口9100: 可用"
fi

# 检查数据目录
echo "📁 检查数据目录..."
if [ -d "./data" ]; then
    DATA_SIZE=$(du -sh ./data 2>/dev/null | cut -f1)
    JSON_COUNT=$(find ./data -name "*.json" 2>/dev/null | wc -l)
    echo "✅ 数据目录: 存在"
    echo "   大小: $DATA_SIZE"
    echo "   文件: $JSON_COUNT 个JSON文件"
else
    echo "❌ 数据目录: 不存在"
    echo "   💡 请运行: bash download_poetry_data_api.sh all"
fi

# 检查关键文件
echo "📄 检查关键文件..."
FILES=("server.js" "package.json" "public/index.html" "public/docs.html")
for file in "${FILES[@]}"; do
    if [ -f "$file" ]; then
        SIZE=$(ls -lh "$file" | awk '{print $5}')
        echo "✅ $file ($SIZE)"
    else
        echo "❌ $file: 缺失"
    fi
done

# 检查依赖
echo "📦 检查依赖..."
if [ -d "node_modules" ]; then
    DEP_COUNT=$(ls node_modules 2>/dev/null | wc -l)
    echo "✅ 依赖已安装: $DEP_COUNT 个包"
else
    echo "⚠️  依赖未安装: 运行 npm install"
fi

# 检查版本一致性
echo "🔧 检查版本一致性..."
if [ -f "package.json" ]; then
    PKG_VERSION=$(grep '"version"' package.json | cut -d'"' -f4)
    echo "   package.json: $PKG_VERSION"
    
    if grep -q "version: '0.91'" server.js; then
        echo "✅ server.js: 版本一致"
    else
        echo "⚠️  server.js: 版本可能不一致"
    fi
    
    if grep -q "版本 0.91" public/docs.html; then
        echo "✅ docs.html: 版本一致"
    else
        echo "⚠️  docs.html: 版本可能不一致"
    fi
fi

# 内存检查
echo "💾 检查系统内存..."
if [ -f "/proc/meminfo" ]; then
    TOTAL_MEM=$(free -h | awk 'NR==2{print $2}')
    AVAILABLE_MEM=$(free -h | awk 'NR==2{print $7}')
    echo "✅ 总内存: $TOTAL_MEM"
    echo "✅ 可用内存: $AVAILABLE_MEM"
else
    echo "ℹ️  无法检查内存信息"
fi

# 磁盘空间检查
echo "💿 检查磁盘空间..."
DISK_USAGE=$(df . | tail -1 | awk '{print $5}' | sed 's/%//')
echo "✅ 磁盘使用率: $DISK_USAGE%"

if [ "$DISK_USAGE" -gt 90 ]; then
    echo "⚠️  磁盘空间不足"
fi

echo ""
echo "🎯 系统检查完成"
echo "=================================="
echo "💡 快速启动: ./start.sh"
echo "📖 访问地址: http://localhost:9100"
echo "📚 API文档: http://localhost:9100/docs"
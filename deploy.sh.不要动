#!/bin/bash

# 中文诗词API服务部署脚本
# 适用于Windows开发环境 + Ubuntu服务器
# 编辑目录: Z:\chinese-poetry-api
# 部署目录: $HOME/chinese-poetry-api
# Author: 用户定制版本
# Version: 2.0.0

# 获取当前脚本所在目录（在服务器上）
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"
echo "📍 当前运行目录: $SCRIPT_DIR"

# 检查是否在共享目录中，如果是则同步到部署目录
if [[ "$SCRIPT_DIR" == *"/share/chinese-poetry-api"* ]]; then
    echo "🔄 检测到在共享目录运行，正在同步到部署目录..."
    
    # 设置部署目录
    DEPLOY_DIR="$HOME/chinese-poetry-api"
    
    # 确保部署目录存在
    mkdir -p "$DEPLOY_DIR"
    
    # 同步文件（排除node_modules和.git）
    echo "📁 同步文件: $SCRIPT_DIR → $DEPLOY_DIR"
    rsync -av --delete "$SCRIPT_DIR/" "$DEPLOY_DIR/" \
        --exclude=node_modules \
        --exclude=.git \
        --exclude=*.log \
        --exclude=.DS_Store \
        --exclude=Thumbs.db
    
    if [ $? -eq 0 ]; then
        echo "✅ 文件同步完成"
    else
        echo "❌ 文件同步失败"
        exit 1
    fi
    
    # 切换到部署目录
    cd "$DEPLOY_DIR"
    SCRIPT_DIR="$DEPLOY_DIR"
    echo "📍 已切换到部署目录: $SCRIPT_DIR"
else
    echo "✅ 直接在部署目录运行"
fi

cd "$SCRIPT_DIR"

echo "=================================="
echo "🚀 中文诗词API部署脚本"
echo "=================================="
echo "📍 环境: Windows 11 + CodeBuddy + Ubuntu服务器"
echo "🖥️  开发机: Windows 11 (Z:)"
echo "🌐 服务器: Ubuntu ($HOME)"
echo "📁 编辑目录: Z:\chinese-poetry-api"
echo "📁 部署目录: $SCRIPT_DIR"

echo "=================================="
echo "🚀 中文诗词API服务部署"
echo "=================================="

# 1. 部署同步检查
echo ""
echo "🔄 检查部署状态..."
echo "📍 当前部署目录: $SCRIPT_DIR"

# 检查是否是项目根目录
if [ ! -f "package.json" ]; then
    echo "❌ 未找到 package.json 文件"
    echo "   请确保在正确的项目目录中运行脚本"
    exit 1
fi

echo "✅ 项目文件确认"

# 2. 环境检查
echo ""
echo "🔍 检查运行环境..."

# 检查Node.js
if ! command -v node &> /dev/null; then
    echo "❌ Node.js 未安装"
    echo "   请在Ubuntu服务器上安装: curl -fsSL https://deb.nodesource.com/setup_lts.x | sudo -E bash - && sudo apt-get install -y nodejs"
    exit 1
fi

NODE_VERSION=$(node --version)
echo "✅ Node.js: $NODE_VERSION"

# 检查npm
if ! command -v npm &> /dev/null; then
    echo "❌ npm 未安装"
    echo "   请重新安装 Node.js"
    exit 1
fi

NPM_VERSION=$(npm --version)
echo "✅ npm: $NPM_VERSION"

# 3. 项目依赖检查
echo ""
echo "📦 检查项目依赖..."

if [ ! -d "node_modules" ]; then
    echo "📥 安装依赖包..."
    npm install
    if [ $? -ne 0 ]; then
        echo "❌ 依赖安装失败"
        echo "   尝试清理并重新安装: rm -rf node_modules package-lock.json && npm install"
        exit 1
    fi
    echo "✅ 依赖安装完成"
else
    echo "✅ 依赖已存在，检查更新..."
    npm update --silent 2>/dev/null
    echo "✅ 依赖检查完成"
fi

# 4. 显示运行状态
echo ""
echo "📊 部署状态信息:"
echo "   🏠 运行用户: $(whoami)"
echo "   📁 当前目录: $SCRIPT_DIR"
echo "   🖥️  服务器: $(uname -s)"
echo "   🌐 网络IP: $(hostname -I | awk '{print $1}' 2>/dev/null || echo "未知")"

# 5. 数据目录检查
echo ""
echo "📁 检查数据目录..."

DATA_PATHS=(
    "data"
    "../data"
    "$HOME/share/chinese-poetry-api/data"
    "/usr/share/chinese-poetry-api/data"
    "/var/lib/chinese-poetry-api/data"
)

DATA_FOUND=false
for path in "${DATA_PATHS[@]}"; do
    if [ -d "$path" ]; then
        echo "✅ 找到数据目录: $path"
        DATA_FOUND=true
        break
    fi
done

if [ "$DATA_FOUND" = false ]; then
    echo "⚠️  未找到数据目录"
    echo "   数据路径检查顺序:"
    for path in "${DATA_PATHS[@]}"; do
        echo "   - $path"
    done
    echo "   服务器可能无法正常加载诗词数据"
else
    echo "✅ 数据检查完成"
fi

# 5. 环境配置
echo ""
echo "⚙️ 环境配置..."

# 设置端口（可被环境变量覆盖）
export PORT=${PORT:-9100}
export HOST=${HOST:-0.0.0.0}
export NODE_ENV=${NODE_ENV:-production}

echo "🌐 服务端口: $PORT"
echo "🏠 监听地址: $HOST"
echo "🔧 运行模式: $NODE_ENV"

# 6. 启动服务决策
echo ""
echo "🚀 部署决策..."
echo "=================================="

# 获取服务器IP
if command -v hostname &> /dev/null; then
    SERVER_IP=$(hostname -I | awk '{print $1}' 2>/dev/null || echo "192.168.1.100")
else
    SERVER_IP="192.168.1.100"
fi

# 判断当前目录类型
if [[ "$SCRIPT_DIR" == *"/share/chinese-poetry-api"* ]]; then
    echo "📍 当前在共享目录运行: $SCRIPT_DIR"
    echo "✅ 文件已同步到部署目录: $HOME/chinese-poetry-api"
    echo ""
    echo "📝 使用说明:"
    echo "   1. 切换到部署目录: cd $HOME/chinese-poetry-api"
    echo "   2. 运行部署脚本: ./deploy.sh"
    echo "   3. 或直接启动: npm start"
    echo ""
    echo "🌐 服务将在以下地址提供:"
    echo "   • 本地访问: http://localhost:$PORT"
    echo "   • 网络访问: http://$SERVER_IP:$PORT"
    echo "   • Windows访问: http://192.168.1.100:$PORT"
    echo "   • API文档: http://localhost:$PORT/docs"
    echo ""
    echo "💡 已完成文件同步，请切换到部署目录启动服务"
    echo "=================================="
    
else
    echo "📍 当前在部署目录运行: $SCRIPT_DIR"
    echo "🚀 启动中文诗词API服务..."
    echo "=================================="
    
    echo "🖥️  服务器环境: Ubuntu"
    echo "🌐 服务器IP: $SERVER_IP"
    echo "📍 本地访问: http://localhost:$PORT"
    echo "🌐 网络访问: http://$SERVER_IP:$PORT"
    echo "🌍 Windows访问: http://192.168.1.100:$PORT"
    echo "📖 API文档: http://localhost:$PORT/docs"
    echo "🧪 测试功能: node test-climbing-fixes.js"
    echo ""
    echo "📝 注意事项:"
    echo "   • 开发机访问: http://192.168.1.100:$PORT"
    echo "   • CodeBuddy编辑: Z:\chinese-poetry-api"
    echo "   • 同步修改后重新运行此脚本"
    echo "   • 按 Ctrl+C 停止服务"
    echo "=================================="
    echo ""
    
    # 启动Node.js服务
    echo "🔄 启动服务..."
    
    # 检查是否使用PM2
    USE_PM2=${USE_PM2:-false}
    
    if command -v pm2 &> /dev/null && [ "$USE_PM2" = "true" ]; then
        echo "🔄 使用 PM2 启动服务..."
        pm2 stop chinese-poetry-api 2>/dev/null
        pm2 delete chinese-poetry-api 2>/dev/null
        pm2 start server.js --name "chinese-poetry-api" --watch --ignore-watch="node_modules,.git"
        pm2 logs chinese-poetry-api
    else
        echo "💡 提示: 使用 USE_PM2=true 可启用PM2进程管理"
        echo ""
        node server.js
    fi
    
    echo ""
    echo "🎉 服务已停止"
    echo "📝 部署完成时间: $(date)"
fi
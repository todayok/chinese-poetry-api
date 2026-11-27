@echo off
REM 中文诗词API快速启动脚本
REM 双击运行即可启动API服务

title Chinese Poetry API v0.91

echo 🚀 启动中文诗词API v0.91...
echo ==================================

cd /d "%~dp0"

REM 检查Node.js
node --version >nul 2>&1
if errorlevel 1 (
    echo ❌ 错误: Node.js未安装
    echo 💡 请从 https://nodejs.org 下载安装
    pause
    exit /b 1
)

REM 检查依赖
if not exist "node_modules" (
    echo 📦 正在安装依赖...
    npm install
    if errorlevel 1 (
        echo ❌ 依赖安装失败
        pause
        exit /b 1
    )
)

REM 检查数据
if not exist "data" (
    echo ⚠️  警告: data目录不存在
    echo 💡 运行下载脚本: download_poetry_data_api.sh all
)

echo 🎯 启动服务...
echo 📖 API文档: http://localhost:9100/docs
echo 🌐 首页地址: http://localhost:9100
echo.
echo 按 Ctrl+C 停止服务
echo ==================================

REM 启动服务
set NODE_ENV=production
node server.js
@echo off
echo ==================================
echo 🚀 中文诗词API快速部署
echo ==================================
echo.

REM 检查网络驱动器是否存在
if not exist "Z:\" (
    echo ❌ 未找到Z:驱动器映射
    echo 请确保网络驱动器已映射:
    echo    Z: → \\192.168.1.100\share
    pause
    exit /b 1
)

echo ✅ 网络驱动器检查通过
echo 📁 项目目录: Z:\chinese-poetry-api
echo 🌐 服务器: 192.168.1.100 (Ubuntu)

REM 同步文件到服务器
echo.
echo 🔄 正在同步文件到服务器...
xcopy "Z:\chinese-poetry-api\*" "\\192.168.1.100\share\chinese-poetry-api\" /E /H /C /I /Y /D

if %ERRORLEVEL% NEQ 0 (
    echo ❌ 文件同步失败
    pause
    exit /b 1
)

echo ✅ 文件同步完成

REM 连接到服务器并运行部署脚本
echo.
echo 🔗 连接到服务器并部署...
echo 请在服务器上运行:
echo   cd $HOME/chinese-poetry-api
echo   ./deploy.sh
echo.

echo 📝 部署说明:
echo 1. SSH连接到Ubuntu服务器
echo 2. 切换到项目目录: cd $HOME/chinese-poetry-api
echo 3. 运行部署脚本: ./deploy.sh
echo 4. 验证服务: http://192.168.1.100:9100
echo.

echo 🎉 文件已准备就绪，请在服务器上完成部署
pause
#!/bin/bash

# 🚀 中文诗词API服务安装脚本
# 将API服务设置为系统开机自启动

set -e

# 颜色输出
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 配置
SERVICE_NAME="chinese-poetry-api"
SERVICE_FILE="chinese-poetry-api.service"
PROJECT_DIR="$home/chinese-poetry-api"
LOG_DIR="/var/log"
NODE_PATH=$(which node)

echo "🚀 安装中文诗词API开机启动服务"
echo "=================================="

# 检查是否为root用户
if [[ $EUID -eq 0 ]]; then
   echo -e "${RED}❌ 请不要以root用户运行此脚本${NC}"
   echo "   使用普通用户运行，脚本会提示输入sudo密码"
   exit 1
fi

# 检查Node.js安装
if ! command -v node &> /dev/null; then
    echo -e "${RED}❌ 错误：未找到Node.js${NC}"
    echo "   请先安装Node.js: sudo apt install nodejs npm"
    exit 1
fi

# 检查项目目录
if [ ! -d "$PROJECT_DIR" ]; then
    echo -e "${RED}❌ 错误：项目目录不存在 $PROJECT_DIR${NC}"
    exit 1
fi

# 检查服务器文件
if [ ! -f "$PROJECT_DIR/server_local_data.js" ]; then
    echo -e "${RED}❌ 错误：服务器文件不存在 $PROJECT_DIR/server_local_data.js${NC}"
    echo "   确保已下载本地数据或使用原始服务器文件"
    exit 1
fi

# 更新服务文件中的路径
echo -e "${BLUE}📝 更新服务配置文件...${NC}"
sed "s|/home/pi|$HOME|g" "$SERVICE_FILE" > temp_service
sed -i "s|//192.168.1.100/share/chinese-poetry-api|$PROJECT_DIR|g" temp_service
sed -i "s|/usr/bin/node|$NODE_PATH|g" temp_service

# 安装服务
echo -e "${BLUE}🔧 安装系统服务...${NC}"
sudo cp temp_service "/etc/systemd/system/$SERVICE_NAME.service"
sudo systemctl daemon-reload
sudo systemctl enable "$SERVICE_NAME"

# 创建日志目录
echo -e "${BLUE}📁 创建日志目录...${NC}"
sudo mkdir -p "$LOG_DIR"
sudo chown $USER:$USER "$LOG_DIR"

# 启动服务
echo -e "${BLUE}🚀 启动服务...${NC}"
sudo systemctl start "$SERVICE_NAME"

# 检查服务状态
sleep 2
if sudo systemctl is-active --quiet "$SERVICE_NAME"; then
    echo -e "${GREEN}✅ 服务启动成功！${NC}"
else
    echo -e "${RED}❌ 服务启动失败${NC}"
    echo "查看错误信息: sudo systemctl status $SERVICE_NAME"
    echo "查看日志: sudo journalctl -u $SERVICE_NAME"
    rm -f temp_service
    exit 1
fi

# 显示服务状态
echo ""
echo -e "${GREEN}📊 服务状态:${NC}"
sudo systemctl status "$SERVICE_NAME" --no-pager -l

# 显示有用的命令
echo ""
echo -e "${BLUE}📋 常用管理命令:${NC}"
echo "查看状态: sudo systemctl status $SERVICE_NAME"
echo "启动服务: sudo systemctl start $SERVICE_NAME"
echo "停止服务: sudo systemctl stop $SERVICE_NAME"
echo "重启服务: sudo systemctl restart $SERVICE_NAME"
echo "查看日志: sudo journalctl -u $SERVICE_NAME -f"
echo "查看实时日志: tail -f /var/log/chinese-poetry-api.log"
echo ""
echo -e "${GREEN}🌐 服务地址: http://localhost:9100${NC}"
echo -e "${YELLOW}💡 如果端口被占用，请修改 $SERVICE_NAME.service 中的PORT变量${NC}"

# 清理临时文件
rm -f temp_service

echo ""
echo -e "${GREEN}🎉 中文诗词API服务已设置为开机自启动！${NC}"
echo -e "${BLUE}✅ 重启系统后服务将自动启动${NC}"
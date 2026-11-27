#!/bin/bash

# 中文诗词API开机自启动配置脚本
# 适用于Ubuntu服务器
# Author: 刘光永
# Version: 0.91

set -e

echo "🚀 配置中文诗词API开机自启动..."
echo "=================================="

# 获取当前脚本所在目录
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"
PROJECT_DIR="$SCRIPT_DIR"

echo "📍 项目目录: $PROJECT_DIR"

# 检查项目文件
if [ ! -f "$PROJECT_DIR/package.json" ]; then
    echo "❌ 错误: 未找到package.json文件"
    echo "   请确保在正确的项目目录中运行此脚本"
    exit 1
fi

if [ ! -f "$PROJECT_DIR/server.js" ]; then
    echo "❌ 错误: 未找到server.js文件"
    exit 1
fi

# 检查Node.js
if ! command -v node &> /dev/null; then
    echo "❌ 错误: Node.js未安装"
    exit 1
fi

NODE_VERSION=$(node --version)
echo "✅ Node.js版本: $NODE_VERSION"

# 方法1: 使用systemd服务（推荐）
echo ""
echo "📝 方法1: 配置systemd服务（推荐）"
echo "----------------------------------"

# 创建systemd服务文件
SERVICE_NAME="chinese-poetry-api"
SERVICE_FILE="/etc/systemd/system/${SERVICE_NAME}.service"

echo "🔧 创建systemd服务文件..."

sudo tee "$SERVICE_FILE" > /dev/null <<EOF
[Unit]
Description=Chinese Poetry API Service
After=network.target
Wants=network.target

[Service]
Type=simple
User=$(whoami)
WorkingDirectory=$PROJECT_DIR
Environment=NODE_ENV=production
Environment=PORT=9100
Environment=HOST=0.0.0.0
ExecStart=$(which node) $PROJECT_DIR/server.js
ExecReload=/bin/kill -USR1 \$MAINPID
Restart=always
RestartSec=10
StandardOutput=syslog
StandardError=syslog
SyslogIdentifier=${SERVICE_NAME}

[Install]
WantedBy=multi-user.target
EOF

echo "✅ 服务文件已创建: $SERVICE_FILE"

# 重新加载systemd
sudo systemctl daemon-reload

# 启用服务
sudo systemctl enable "$SERVICE_NAME"

echo "✅ 服务已启用开机自启动"

# 检查服务状态
echo ""
echo "📊 服务状态检查:"
if sudo systemctl is-active --quiet "$SERVICE_NAME"; then
    echo "✅ 服务正在运行"
    sudo systemctl status "$SERVICE_NAME" --no-pager
else
    echo "⚠️  服务未运行，正在启动..."
    sudo systemctl start "$SERVICE_NAME"
    sleep 3
    
    if sudo systemctl is-active --quiet "$SERVICE_NAME"; then
        echo "✅ 服务启动成功"
    else
        echo "❌ 服务启动失败，请检查日志:"
        sudo journalctl -u "$SERVICE_NAME" --no-pager -n 20
    fi
fi

echo ""
echo "📋 systemd服务管理命令:"
echo "  启动服务: sudo systemctl start $SERVICE_NAME"
echo "  停止服务: sudo systemctl stop $SERVICE_NAME"
echo "  重启服务: sudo systemctl restart $SERVICE_NAME"
echo "  查看状态: sudo systemctl status $SERVICE_NAME"
echo "  查看日志: sudo journalctl -u $SERVICE_NAME -f"
echo "  禁用自启: sudo systemctl disable $SERVICE_NAME"

# 方法2: 使用PM2（可选）
echo ""
echo "📝 方法2: 使用PM2进程管理器（可选）"
echo "------------------------------------"

if command -v pm2 &> /dev/null; then
    echo "✅ PM2已安装，配置开机自启动..."
    
    # 创建PM2配置文件
    PM2_CONFIG="$PROJECT_DIR/ecosystem.config.js"
    
    cat > "$PM2_CONFIG" <<EOF
module.exports = {
  apps: [{
    name: 'chinese-poetry-api',
    script: 'server.js',
    cwd: '$PROJECT_DIR',
    instances: 1,
    autorestart: true,
    watch: false,
    max_memory_restart: '1G',
    env: {
      NODE_ENV: 'production',
      PORT: 9100,
      HOST: '0.0.0.0'
    },
    error_file: './logs/pm2-error.log',
    out_file: './logs/pm2-out.log',
    log_file: './logs/pm2-combined.log',
    time: true
  }]
};
EOF
    
    echo "✅ PM2配置文件已创建: $PM2_CONFIG"
    
    # 确保日志目录存在
    mkdir -p "$PROJECT_DIR/logs"
    
    # 启动应用
    pm2 start "$PM2_CONFIG"
    
    # 保存PM2配置
    pm2 save
    
    # 设置PM2开机自启动
    pm2 startup
    
    echo "✅ PM2已配置完成"
    echo ""
    echo "📋 PM2管理命令:"
    echo "  查看状态: pm2 status"
    echo "  查看日志: pm2 logs chinese-poetry-api"
    echo "  重启应用: pm2 restart chinese-poetry-api"
    echo "  停止应用: pm2 stop chinese-poetry-api"
    echo "  删除应用: pm2 delete chinese-poetry-api"
else
    echo "⚠️  PM2未安装，跳过此方法"
    echo "💡 如需使用PM2，请运行: npm install -g pm2"
fi

# 方法3: 使用cron任务（简单）
echo ""
echo "📝 方法3: 使用cron任务（简单）"
echo "------------------------------"

echo "💡 添加到crontab的命令:"
echo "@reboot cd $PROJECT_DIR && /usr/bin/npm start >> /var/log/chinese-poetry-api.log 2>&1"

# 询问用户是否添加到crontab
read -p "是否添加到crontab？(y/N): " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
    # 备份现有crontab
    (crontab -l 2>/dev/null || true) > /tmp/crontab_backup.txt
    
    # 添加新的reboot任务
    echo "@reboot cd $PROJECT_DIR && /usr/bin/npm start >> /var/log/chinese-poetry-api.log 2>&1" >> /tmp/crontab_backup.txt
    
    # 安装新的crontab
    crontab /tmp/crontab_backup.txt
    
    echo "✅ 已添加到crontab"
    echo "📋 编辑crontab: crontab -e"
    echo "📋 查看crontab: crontab -l"
else
    echo "⚠️  已跳过crontab配置"
fi

# 完成提示
echo ""
echo "🎉 开机自启动配置完成！"
echo "=================================="
echo ""
echo "📊 服务访问信息:"
echo "  本地访问: http://localhost:9100"
echo "  网络访问: http://$(hostname -I | awk '{print $1}' 2>/dev/null || echo "192.168.1.100"):9100"
echo "  API文档: http://localhost:9100/docs"
echo ""
echo "🔧 故障排查:"
echo "  1. 查看systemd日志: sudo journalctl -u chinese-poetry-api -f"
echo "  2. 查看服务状态: sudo systemctl status chinese-poetry-api"
echo "  3. 重启服务: sudo systemctl restart chinese-poetry-api"
echo ""
echo "💡 建议使用systemd方法（推荐），更稳定可靠"
# 🚀 启动指南

## 📋 唯一启动方式

### 启动服务
```bash
npm start
```

### 后台运行（可选）
```bash
nohup npm start > logs/startup.log 2>&1 &
```

### 停止服务
```bash
# 前台运行：Ctrl+C
# 后台运行：查找并终止进程
ps aux | grep node
kill <PID>
```

## 🌐 访问地址

- 本地访问：http://localhost:9100
- 外网访问：http://your-server-ip:9100

## 📝 部署说明

1. 使用 `./deploy.sh` 部署到生产目录
2. 部署完成后在生产目录执行 `npm start` 启动服务

就这么简单！
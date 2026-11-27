# 🚀 中文诗词API同步部署指南

## 📋 概述

本指南详细说明如何将中文诗词API从开发目录（`~/share/chinese-poetry-api`）同步部署到生产目录（`~/chinese-poetry-api`），支持自动化、分阶段、安全部署等企业级部署策略。

---

## 🏗️ 部署架构

```
┌─────────────────────────────────────────────────────────┐
│                   开发环境                              │
│  ~/share/chinese-poetry-api/ (开发目录)                   │
│  ├── 源代码                                              │
│  ├── 配置文件                                            │
│  ├── 开发日志                                            │
│  └── 测试文件                                            │
└───────────────────────┬─────────────────────────────────┘
                        │ 🔄 同步/部署
┌───────────────────────▼─────────────────────────────────┐
│                   预发布环境                             │
│  ~/chinese-poetry-api-staging/                           │
│  ├── 同步的开发代码                                        │
│  ├── 独立的Node.js实例 (端口9101)                        │
│  └── 测试数据                                            │
└───────────────────────┬─────────────────────────────────┘
                        │ 🧪 测试验证
┌───────────────────────▼─────────────────────────────────┐
│                   生产环境                               │
│  ~/chinese-poetry-api/ (部署目录)                         │
│  ├── 部署的代码                                          │
│  ├── 生产数据                                            │
│  ├── 生产日志                                            │
│  └── Node.js服务 (端口9100)                            │
└─────────────────────────────────────────────────────────┘
```

---

## 🎯 部署方式

### 唯一部署方式

```bash
# 进入开发目录
cd ~/share/chinese-poetry-api

# 一键同步部署
./deploy.sh
```

**特点：**
- 🚀 快速同步文件
- 🛡️ 保护数据目录（data、logs、node_modules）
- 📊 显示部署状态
- 📦 自动安装依赖
- ✅ 数据完整性检查
- 🤖 完全自动化的CI/CD流程
- 🧪 自动化测试
- 🛡️ 自动备份和回滚
- 📊 详细的部署日志

---

### 方式4：Git集成部署（开发团队）

```bash
# 初始化CI/CD环境
./ci-cd-pipeline.sh setup

# 手动执行流水线
./ci-cd-pipeline.sh pipeline main

# Git钩子自动执行
git commit -m "update: 新功能"    # 自动执行pre-commit
git push origin main              # 自动执行pre-push
```

---

## 🔧 初始设置

### 1. 目录结构准备

```bash
# 确认开发目录存在
ls ~/share/chinese-poetry-api

# 创建部署目录
mkdir -p ~/chinese-poetry-api

# 设置权限
chmod 755 ~/chinese-poetry-api
```

### 2. 安装依赖

```bash
# 安装rsync（用于文件同步）
sudo apt install rsync  # Ubuntu/Debian
sudo yum install rsync  # CentOS/RHEL
```

---

## 📋 脚本说明

### 🔥 deploy.sh - 唯一部署脚本

**功能：**
- 🔄 增量文件同步
- 🛡️ 自动备份现有部署
- 📦 自动安装依赖
- 🚀 自动重启服务
- 📊 显示服务状态

**使用：**
```bash
# 基本部署
./deploy.sh

# 查看详细帮助
./deploy.sh --help
```

**配置：**
```bash
# 编辑同步配置
vim deploy.sh

# 修改排除文件
EXCLUDE_FILES=(
    --exclude='.*'
    --exclude='*.log'
    --exclude='data'
    --exclude='logs'
    --exclude='node_modules'
)
```


- 🧪 预发布环境部署
- 🧪 自动化测试验证
- 🚀 生产环境部署
- 🔄 服务端口管理

**使用：**
```bash
# 部署到预发布
./deploy-staging.sh staging

# 部署到生产
./deploy-staging.sh production
```

**端口配置：**
- 🧪 预发布环境：`9101`
- 🚀 生产环境：`9100`

---

### 🤖 auto-deploy.sh - 全自动部署

**功能：**
- 🧪 自动化测试
- 🛡️ 自动备份
- 🧪 预发布测试
- 🚀 生产部署
- 🔄 自动回滚

**工作流程：**
1. 🔍 检查开发环境
2. 🛡️ 备份当前生产环境
3. 🧪 运行自动化测试
4. 🚀 部署到预发布环境
5. 🧪 预发布环境测试
6. 🚀 部署到生产环境
7. 📊 验证生产部署

---

## 🛠️ 配置说明

### 环境变量配置

创建不同环境的配置文件：

```bash
# 开发环境
~/share/chinese-poetry-api/.env.development
NODE_ENV=development
PORT=9102
DEBUG=true

# 预发布环境
~/chinese-poetry-api-staging/.env.staging
NODE_ENV=staging
PORT=9101
DEBUG=false

# 生产环境
~/chinese-poetry-api/.env.production
NODE_ENV=production
PORT=9100
DEBUG=false
```

### 备份策略配置

```bash
# 备份保留策略
BACKUP_RETENTION_DAYS=7
MAX_BACKUPS=5
BACKUP_COMPRESSION=true

# 备份目录
BACKUP_DIR="$HOME/chinese-poetry-api-backup"
```

### 监控和告警

```bash
# 健康检查脚本
#!/bin/bash
# health-check.sh

# 检查服务状态
if ! curl -s http://localhost:9100/api/system/info > /dev/null; then
    # 发送告警
    echo "服务异常，需要检查" | mail -s "API服务告警" admin@example.com
fi
```

---

## 🔒 安全配置

### 文件权限

```bash
# 设置适当的文件权限
chmod 755 ~/chinese-poetry-api
chmod 644 ~/chinese-poetry-api/*.js
chmod 600 ~/chinese-poetry-api/.env*
```

### 防火墙配置

```bash
# 只允许本地访问预发布环境
sudo ufw deny 9101

# 允许生产环境访问
sudo ufw allow 9100/tcp
```

### 进程隔离

```bash
# 创建专用用户
sudo useradd -r -s /bin/false poetryapi

# 设置文件所有权
sudo chown -R poetryapi:poetryapi ~/chinese-poetry-api
```

---

## 📊 监控和日志

### 日志位置

```
~/chinese-poetry-api/logs/
├── startup.log          # 服务启动日志
├── service.log          # 系统服务日志
├── auto-deploy.log     # 自动部署日志
├── staging.log         # 预发布日志
└── access.log          # 访问日志
```

### 监控命令

```bash
# 查看服务状态
./status.sh

# 实时查看日志
tail -f logs/startup.log

# 查看系统服务日志
sudo journalctl -u chinese-poetry-api -f

# 查看部署历史
ls -la ~/chinese-poetry-api-backup/
```

---

## 🚨 故障排除

### 常见问题

#### 1. 同步失败
```bash
# 检查rsync安装
rsync --version

# 检查目录权限
ls -la ~/share/chinese-poetry-api
ls -la ~/chinese-poetry-api

# 手动同步测试
rsync -av --dry-run ~/share/chinese-poetry-api/ ~/chinese-poetry-api/
```

#### 2. 服务启动失败
```bash
# 检查端口占用
sudo lsof -i :9100

# 查看详细错误
node server_local_data.js

# 检查配置文件
cat server_local_data.js | head -20
```

#### 3. 预发布环境异常
```bash
# 检查预发布服务
ps aux | grep "node.*staging"

# 查看预发布日志
tail -f ~/chinese-poetry-api-staging/logs/staging.log

# 手动重启预发布
PORT=9101 node server_local_data.js
```

### 回滚操作

```bash
# 快速回滚到上一版本
./auto-deploy.sh rollback

# 手动回滚到指定备份
./rollback.sh ~/chinese-poetry-api-backup/backup_20231224_143022

# 查看可用备份
ls -la ~/chinese-poetry-api-backup/
```

---

## 📈 性能优化

### 部署优化

```bash
# 使用压缩传输
rsync -avz --compress-level=9

# 增量同步优化
rsync -av --ignore-existing

# 排除不必要的文件
EXCLUDE_FILES=(
    --exclude='*.tmp'
    --exclude='*.cache'
    --exclude='coverage/'
)
```

### 服务优化

```bash
# 设置Node.js内存限制
export NODE_OPTIONS="--max-old-space-size=1024"

# 使用PM2进程管理
npm install -g pm2
pm2 start server_local_data.js --name "poetry-api"
```

---

## 🎯 最佳实践

### 开发流程

1. **功能开发** 在开发目录完成
2. **本地测试** 确保功能正常
3. **提交代码** Git自动检查
4. **预发布部署** 测试环境验证
5. **生产发布** 自动化部署

### 发布策略

1. **蓝绿部署** 保持零停机发布
2. **金丝雀发布** 小流量验证
3. **回滚准备** 始终有回退方案
4. **监控告警** 及时发现问题

### 维护建议

1. **定期备份** 重要数据定期备份
2. **日志清理** 避免日志文件过大
3. **依赖更新** 定期更新Node.js和依赖
4. **安全扫描** 定期进行安全检查

---

## 📞 技术支持

- 📋 **部署日志**: `~/chinese-poetry-api/auto-deploy.log`
- 📊 **服务状态**: `./status.sh`
- 🔄 **系统服务**: `sudo systemctl status chinese-poetry-api`
- 📧 **问题反馈**: 提供详细错误信息和日志

---

**🎉 按照本指南，您可以建立一个稳定、安全、自动化的部署流程，确保中文诗词API的持续交付！**
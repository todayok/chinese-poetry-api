# 部署环境信息

## 环境配置
- **本机操作系统**: Windows 11
- **开发软件**: CodeBuddy
- **服务器IP**: 192.168.1.100 或 192.168.192.1 (Ubuntu)
- **服务器部署路径**: $HOME/chinese-poetry-api
- **网络映射**: Z: → \\192.168.1.100\share
- **项目编辑目录**: Z:\chinese-poetry-api

## 完整部署流程

### 方法1: Windows快速部署（推荐）
```batch
# 在Windows上运行
Z:\chinese-poetry-api\deploy-quick.bat
```

### 方法2: 手动部署
1. **Windows端**: 
   ```batch
   # 同步文件
   xcopy "Z:\chinese-poetry-api\*" "\\192.168.1.100\share\chinese-poetry-api\" /E /H /C /I /Y /D
   ```

2. **Ubuntu服务器端**:
   ```bash
   # SSH连接到服务器
   cd $HOME/chinese-poetry-api
   ./deploy.sh
   ```

### 方法3: 服务器端同步
```bash
# 在Ubuntu服务器上运行
./sync-from-windows.sh
./deploy.sh
```

### 方法4: 智能同步部署（新增）
```bash
# 在任意目录运行deploy.sh，自动同步并部署
cd $HOME/share/chinese-poetry-api  # 或 $HOME/chinese-poetry-api
./deploy.sh

# 脚本会自动：
# 1. 检测当前运行目录
# 2. 如果在共享目录，自动同步到部署目录
# 3. 切换到部署目录启动服务
```

## 路径映射关系
```
本地编辑:     Z:\chinese-poetry-api\
              ↓
网络共享:     \\192.168.1.100\share\chinese-poetry-api\
              ↓  
服务器部署:   $HOME/chinese-poetry-api/
              ↓
服务访问:     http://192.168.1.100:9100
```

## 文件说明

### Windows端脚本
- `deploy-quick.bat` - Windows快速部署脚本
- `DEPLOYMENT_INFO.md` - 本文档

### 服务器端脚本  
- `deploy.sh` - 主部署脚本（已定制）
- `sync-from-windows.sh` - 文件同步脚本
- `test-climbing-fixes.js` - 功能验证脚本

## 验证部署
1. **服务启动验证**:
   ```bash
   curl http://192.168.1.100:9100/health
   ```

2. **登高摘星功能验证**:
   ```bash
   node test-climbing-fixes.js
   ```

3. **浏览器验证**:
   - 访问: http://192.168.1.100:9100
   - 测试"登高摘星"功能

## 注意事项
- Windows 11 开发环境
- CodeBuddy IDE
- Ubuntu 服务器
- 网络驱动器映射
- 自动化部署脚本
- 支持PM2进程管理

## 快速命令参考
```bash
# 推荐部署流程（两步法）
cd $HOME/share/chinese-poetry-api && ./deploy.sh     # 第1步: 从共享目录同步文件
cd $HOME/chinese-poetry-api && ./deploy.sh              # 第2步: 在部署目录启动服务
# 或
cd $HOME/share/chinese-poetry-api && ./deploy.sh && cd $HOME/chinese-poetry-api && ./start-service.sh  # 一步完成

# 传统部署命令
cd $HOME/chinese-poetry-api
./deploy.sh                    # 直接在部署目录启动服务
./sync-from-windows.sh         # 手动同步Windows文件
USE_PM2=true ./deploy.sh      # 使用PM2启动
node test-climbing-fixes.js     # 测试登高摘星功能

# 测试部署行为
./test-deploy-behavior.sh    # 测试目录行为限制
./test-deploy-directories.sh  # 测试目录检测逻辑

# Windows快速部署
Z:\chinese-poetry-api\deploy-quick.bat    # Windows端一键部署
```

## 重要限制说明

### deploy.sh 行为规则
```bash
# 在共享目录 ($HOME/share/chinese-poetry-api) 运行
./deploy.sh
✅ 执行文件同步
❌ 不启动npm服务  # 安全限制

# 在部署目录 ($HOME/chinese-poetry-api) 运行  
./deploy.sh
✅ 跳过同步步骤
🚀 启动npm服务
```

### 为什么不在共享目录启动服务？
1. **避免冲突**: 防止共享目录和部署目录同时运行服务
2. **权限安全**: 确保服务在正确的部署环境运行
3. **数据一致**: 避免文件同步时服务运行造成的不一致

## deploy.sh智能行为

### 在共享目录运行 (`$HOME/share/chinese-poetry-api`)
```bash
cd $HOME/share/chinese-poetry-api
./deploy.sh
# → 自动同步到 $HOME/chinese-poetry-api
# → 不启动服务（安全策略）
# → 显示部署说明
```

### 在部署目录运行 (`$HOME/chinese-poetry-api`)
```bash
cd $HOME/chinese-poetry-api
./deploy.sh
# → 直接在当前目录启动服务
# → 无需同步步骤
# → 启动API服务
```
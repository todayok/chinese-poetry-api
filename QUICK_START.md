# 🚀 快速开始指南

## 📥 数据下载

### 下载数据文件
```bash
# 1. 测试下载（推荐首先测试）
bash download_poetry_data_api.sh test

# 2. 如果测试成功，下载所有数据
bash download_poetry_data_api.sh all
```

## 🔧 启动服务器

### 1. 安装依赖（如果还没有）
```bash
npm install
```

### 2. 启动服务器
```bash
# 启动服务器
npm start
```

## 🌐 访问界面

打开浏览器访问：`http://localhost:9100`

## 📝 功能特色

- ✅ 现代化诗词卡片显示
- ✅ 喜欢/不喜欢功能
- ✅ 收藏功能
- ✅ 个人笔记
- ✅ 收藏管理页面
- ✅ 响应式设计

## 🔍 故障排除

### 下载失败
1. 检查网络连接
2. 尝试使用 `test` 模式先测试
3. 查看日志文件 `data_download.log`
4. 稍后重试

### 服务器启动失败
1. 确认端口9100未被占用
2. 检查Node.js是否已安装
3. 确认已下载本地数据（使用local_data版本）

### 数据不显示
1. 检查 `./data` 目录是否存在
2. 确认JSON文件大小正常（非空文件）
3. 查看服务器控制台错误信息

## 📞 技术支持

如果遇到问题，请检查：
1. README-improvements.md - 详细功能说明
2. LOCAL_DATA_GUIDE.md - 本地数据使用指南
3. 开发者控制台 - 运行时错误信息
# 中文诗词API v0.92

> 基于最全中文诗词数据库的RESTful API服务，提供唐诗、宋词、宋诗、诗经等33万+首诗词的完整访问接口。

[![Node.js](https://img.shields.io/badge/Node.js-14+-green.svg)](https://nodejs.org)
[![Express](https://img.shields.io/badge/Express-4.x-blue.svg)](https://expressjs.com)
[![License](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Version](https://img.shields.io/badge/Version-0.92-red.svg)](https://github.com/your-repo)

## 🚀 快速开始

### 一键安装（推荐）
```bash
# 拷贝项目目录到目标机器，然后运行：
bash install.sh
```

`install.sh` 会自动完成：
1. 环境检测（Node.js 版本、磁盘空间）
2. 安装 npm 依赖
3. 配置 systemd 开机自启
4. 设置每日凌晨 3 点自动备份
5. 启动服务

### 手动安装
```bash
npm install
```

### 准备数据

诗词数据（约 33 万首）体量大，**不随本仓库分发**，需要单独拉取到 `data/` 目录：

```bash
# 从上游仓库克隆数据（首次）
git clone https://github.com/chinese-poetry/chinese-poetry.git data

# 后续更新
cd data && git pull
```

也可运行项目内的 `download_poetry_data_api.sh` 或 `sync-data` 接口同步。数据目录已加入 `.gitignore`，不会被提交。

### 启动服务
```bash
# 方法1: 一键安装（推荐）
bash install.sh

# 方法2: 快速启动
./start.sh

# 方法3: 智能部署
./deploy.sh

# 方法4: Windows快速启动
quick-start.bat
```

### 访问地址
- **主页面**: http://localhost:9100
- **API文档**: http://localhost:9100/docs
- **使用示例**: http://localhost:9100/examples
- **管理后台**: http://localhost:9100/admin

## 📊 数据统计

| 类型 | 数量 | 说明 |
|------|------|------|
| 唐诗 | 57,607首 | 收录唐代诗人作品 |
| 宋词 | 21,053首 | 宋代词人作品，包含词牌名 |
| 宋诗 | 254,248首 | 宋代诗人作品 |
| 古典文集 | 305首 | 诗经、论语、楚辞等经典 |
| **总计** | **333,213首** | **收录诗词总数** |

## 🔥 核心功能

### 📖 数据获取
```bash
# 随机获取
GET /random                    # 加权随机
GET /tangshi/random           # 随机唐诗
GET /songci/random            # 随机宋词
GET /songshi/random           # 随机宋诗
```

### 🔍 搜索功能
```bash
# 基础搜索
GET /search/{keyword}         # 全局搜索
GET /tangshi/search/{keyword} # 唐诗搜索

# 高级搜索
GET /advanced/search?q=明月&author=李白&dynasty=tang
```

### 👤 作者查询
```bash
# 按作者搜索
GET /author/all/李白         # 跨文集作者查询
GET /tangshi/author/李白     # 唐诗作者查询
GET /songci/author/苏轼      # 宋词作者查询
```

### 📊 统计分析
```bash
GET /stats                   # 数据统计
GET /stats/authors           # 作者排行
GET /stats/words             # 高频词汇
GET /daily                   # 每日推荐
```

### 🤖 AI 解诗（免费）

首页「AI 解诗」可对当前诗词生成白话译文、赏析与字词注释，一次调用返回三段结果，并缓存到 `.cache/ai-explain.json`（同一首不再重复请求）。

- 默认通道：Pollinations 匿名接口，无需注册和密钥；约 45 秒/次，服务端自动排队
- 更快更稳：在面板的「通道设置」里填入 OpenAI 兼容接口，例如智谱 GLM-4-Flash（永久免费）
- 服务端也可用环境变量 `AI_API_KEY` / `AI_BASE_URL` / `AI_MODEL` 统一配置
- 接口示例：

```bash
POST /api/ai/explain
{"poem":{"title":"静夜思","author":"李白","_type":"tangshi","paragraphs":["床前明月光，疑是地上霜。"]}}
```

### 💭 我想（AI 拆词 + 全库检索）

首页「我想」把一句想法（如"流光，想找个做笔名的出处"）交给 AI 拆成多个检索词，再在八个文集（唐诗、宋词、宋诗、诗经、论语、楚辞、蒙学、幽梦影）全文检索，按"原词命中 > 多词命中 > 标题命中"排序，高亮命中的句子，点卡片即可阅读原文。

- 复用 AI 解诗的免费通道与限流队列，拆词结果同样落盘缓存
- 全库检索约 0.6 秒，结果按词组合缓存；每次最多返回 150 首，前端可继续加载
- 接口示例：

```bash
POST /api/ai/expand
{"thought":"流光，想找个做笔名的出处"}

GET /api/wish/search?words=流光,韶光,光阴&limit=100
```

> 说明：这是字面检索（含 AI 同义扩展），不是语义向量检索——"白驹过隙"这类完全不含共同字的意象暂时找不到。

## 📋 完整API文档

### 🎲 随机获取
| 接口 | 说明 |
|------|------|
| `/random` | 随机获取诗词（加权） |
| `/tangshi/random` | 随机获取唐诗 |
| `/songci/random` | 随机获取宋词 |
| `/songshi/random` | 随机获取宋诗 |
| `/shijing/random` | 随机获取诗经 |
| `/lunyu/random` | 随机获取论语 |

### 🔎 搜索接口
| 接口 | 说明 |
|------|------|
| `/search/{keyword}` | 全局搜索诗词 |
| `/tangshi/search/{keyword}` | 搜索唐诗 |
| `/songci/search/{keyword}` | 搜索宋词 |
| `/songshi/search/{keyword}` | 搜索宋诗 |
| `/advanced/search` | 高级多条件搜索 |

### 👥 作者查询
| 接口 | 说明 |
|------|------|
| `/author/all/{author}` | 跨文集作者查询 |
| `/tangshi/author/{author}` | 唐诗作者查询 |
| `/songci/author/{author}` | 宋词作者查询 |
| `/songshi/author/{author}` | 宋诗作者查询 |

### 📦 批量获取
| 接口 | 参数 |
|------|------|
| `/batch/tangshi` | page, limit |
| `/batch/songci` | page, limit |
| `/batch/songshi` | page, limit |

### 🛠️ 实用工具
| 接口 | 说明 |
|------|------|
| `/health` | 健康检查 |
| `/docs` | API文档 |
| `/stats` | 数据统计 |
| `/poem/{id}` | 按ID获取 |
| `/examples` | 使用示例 |

## 🎯 使用示例

### JavaScript
```javascript
// 获取随机唐诗
fetch('http://localhost:9100/tangshi/random')
  .then(res => res.json())
  .then(data => console.log(data));

// 搜索李白作品
fetch('http://localhost:9100/author/all/李白')
  .then(res => res.json())
  .then(data => console.log(`找到${data.data.total}首作品`));
```

### Python
```python
import requests

# 获取随机宋词
response = requests.get('http://localhost:9100/songci/random')
poem = response.json()
print(f"{poem['data']['author']} - {poem['data']['title']}")

# 高级搜索
params = {'q': '明月', 'dynasty': 'tang', 'limit': 10}
response = requests.get('http://localhost:9100/advanced/search', params=params)
results = response.json()
```

### cURL
```bash
# 获取API信息
curl http://localhost:9100/

# 搜索包含"春天"的诗词
curl http://localhost:9100/search/春天

# 高级搜索
curl "http://localhost:9100/advanced/search?q=李白&dynasty=tang&limit=5"
```

## 🛠️ 部署指南

### 快速部署（拷贝即用）
```bash
# 1. 拷贝项目到目标机器
scp -r chinese-poetry-api/ user@server:~/share/

# 2. SSH 登录，运行一键安装
ssh user@server
cd ~/share/chinese-poetry-api
bash install.sh
```

### 手动部署
```bash
# 1. 克隆项目
git clone <repository-url>
cd chinese-poetry-api

# 2. 安装依赖
npm install

# 3. 启动服务
./start.sh
```

### 智能部署
```bash
./deploy.sh  # 自动检测环境并部署
```

### 开机自启动
```bash
# Linux（install.sh 已自动配置）
./setup-autostart.sh

# Windows
setup-autostart.bat
```

## 💾 备份与恢复

### 一键备份
```bash
# 交互式备份（推荐）
bash backup.sh

# 自动备份（适合 cron 定时任务）
bash backup.sh --auto

# 指定备份类型
bash backup.sh data        # 仅备份数据
bash backup.sh full        # 完整备份（含代码+依赖+数据）
bash backup.sh incremental # 增量备份
```

### 一键恢复
```bash
# 交互式恢复（列出所有备份，选择恢复）
bash restore.sh

# 恢复时会自动：
# 1. 列出所有可用备份及大小
# 2. 校验备份完整性
# 3. 自动备份当前数据（防止误操作）
# 4. 恢复完成后自动重启服务
```

### Web 管理后台
访问 `http://your-server:9100/admin` 可在线操作：
- 📊 查看系统状态（数据量、备份数、磁盘空间）
- 💾 一键创建备份
- 📋 浏览备份列表
- 🔄 在线恢复指定备份
- ⚙️ 服务控制

### 管理 API
| 接口 | 方法 | 说明 |
|------|------|------|
| `/admin/status` | GET | 系统状态（数据量、备份数、磁盘） |
| `/admin/backup` | POST | 触发备份 `{"type":"data"|"full"|"incremental"}` |
| `/admin/backups` | GET | 列出所有备份文件 |
| `/admin/restore` | POST | 恢复指定备份 `{"backupName":"..."}` |

### 定时自动备份
`install.sh` 可配置 cron 每日凌晨 3 点自动备份：
```bash
# 查看当前 crontab
crontab -l

# 手动添加定时备份
echo "0 3 * * * cd ~/share/chinese-poetry-api && bash backup.sh --auto >> backup.log 2>&1" | crontab -
```

## 📁 项目结构

```
chinese-poetry-api/
├── 📁 data/                    # 诗词数据文件
├── 📁 public/                  # 前端文件
│   ├── index.html              # 主页面
│   ├── docs.html              # API文档
│   ├── examples.html          # 使用示例
│   ├── admin.html             # 管理后台
│   └── my-collections.html   # 收藏管理
├── 📄 server.js               # 主服务器文件
├── 🔧 install.sh              # 一键安装脚本
├── 🔧 backup.sh               # 智能备份脚本
├── 🔧 restore.sh              # 安全恢复脚本
├── 🔧 deploy.sh              # 智能部署脚本
├── 🔧 start.sh               # 快速启动脚本
├── 🔧 setup-autostart.sh     # 开机自启动(Linux)
├── 🔧 setup-autostart.bat    # 开机自启动(Windows)
├── 📁 backup/                 # 备份存储目录
└── 📚 README.md              # 项目说明
```

## 🎨 界面展示

### 主页面特色
- 📊 **数据统计一行显示**: 精简布局，信息密度高
- 🔗 **API分类导航**: 只保留主要分类链接
- 🎯 **实时测试**: 在线测试API接口
- 💾 **收藏管理**: 个人收藏和笔记功能

### 文档页面特色
- 📖 **完整API说明**: 40+个接口详细文档
- 💻 **多语言示例**: JavaScript、Python、cURL示例
- 🧪 **在线测试**: 一键测试接口功能
- 📱 **响应式设计**: 支持移动端访问

## 🔧 环境要求

- **Node.js**: 14.0+ 
- **npm**: 6.0+
- **操作系统**: Linux / Windows / macOS
- **内存**: 建议512MB+
- **磁盘空间**: 建议1GB+ (包含数据文件)

## 📈 性能指标

- **响应时间**: < 100ms (本地)
- **并发支持**: 1000+ 并发连接
- **数据查询**: 毫秒级响应
- **内存使用**: < 200MB (运行时)

## 🤝 贡献指南

欢迎提交Issue和Pull Request！

1. Fork 本项目
2. 创建特性分支 (`git checkout -b feature/AmazingFeature`)
3. 提交更改 (`git commit -m 'Add some AmazingFeature'`)
4. 推送到分支 (`git push origin feature/AmazingFeature`)
5. 打开 Pull Request

## 📄 许可证

本项目基于 [MIT License](LICENSE) 开源协议。

## 🙏 致谢

- [chinese-poetry](https://github.com/chinese-poetry/chinese-poetry) - 提供完整的中文诗词数据
- [Express.js](https://expressjs.com/) - Web框架
- [Font Awesome](https://fontawesome.com/) - 图标库
- 所有贡献者和用户的支持

## 📞 联系方式

- **作者**: 刘光永
- **版本**: v0.92
- **年份**: 2026
- **项目主页**: http://localhost:9100

---

<div align="center">

**🌟 如果这个项目对您有帮助，请给一个Star支持一下！**

Made with ❤️ by 刘光永

</div>
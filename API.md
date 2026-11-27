# 📡 中文诗词API接口文档

## 🏠 基础信息
- **服务地址**: `http://localhost:9100` 或 `http://192.168.1.100:9100`
- **响应格式**: JSON
- **字符编码**: UTF-8
- **支持跨域**: ✅ 已启用

## 🔍 搜索接口

### 全局搜索
```
GET /search/:keyword
GET /tangshi/search/:keyword    # 唐诗搜索
GET /songci/search/:keyword     # 宋词搜索  
GET /songshi/search/:keyword    # 宋诗搜索
```

### 高级搜索
```
GET /advanced/search?type=tangshi&author=李白&keyword=月&limit=20&page=1
```
**参数**: type, author, keyword, limit, page, dynasty

## 📖 获取接口

### 随机获取
```
GET /random                      # 随机任意类型
GET /tangshi/random              # 随机唐诗
GET /songci/random               # 随机宋词
GET /songshi/random              # 随机宋诗
GET /shijing/random              # 随机诗经
GET /lunyu/random                # 随机论语
GET /chuci/random                # 随机楚辞
```

### 作者相关
```
GET /author/all/:name            # 跨作者全集搜索
GET /tangshi/author/:author     # 唐诗作者作品
GET /songci/author/:author      # 宋词作者作品
GET /songshi/author/:author     # 宋诗作者作品
GET /songci/cipai/:cipai        # 宋词词牌查询
```

### 目录结构
```
GET /shijing/chapters            # 诗经目录
GET /shijing/chapter/:chapter   # 诗经章节内容
GET /chuci/list                  # 楚辞目录
GET /chuci/title/:title          # 楚辞按标题获取
GET /lunyu/list                  # 论语目录
GET /lunyu/chapter/:chapter     # 论语章节内容
```

### 批量获取
```
GET /batch/tangshi?page=1&limit=20      # 批量唐诗
GET /batch/songci?page=1&limit=20       # 批量宋词
GET /batch/songshi?page=1&limit=20      # 批量宋诗
```

## 📊 统计分析

### 基础统计
```
GET /stats                         # 综合统计
GET /stats/authors?limit=20&type=tangshi   # 热门作者
GET /stats/words?limit=50&type=tangshi     # 高频词统计
```

### 每日推荐
```
GET /daily                         # 每日推荐
```

## 📝 其他接口

### 按ID获取
```
GET /poem/:id                      # 按ID获取诗词
```

### 经典文集
```
GET /classics/:type                # type=shijing|lunyu|chuci
```

### 系统监控
```
GET /health                        # 健康检查
GET /status                        # 服务状态
```

### 数据同步
```
POST /api/sync-data                # 创建同步任务
GET /api/sync-data/:taskId         # 查询同步状态
```

## 🌐 页面访问

```
GET /                              # 首页（智能响应）
GET /docs                          # API文档页面
GET /examples                      # 示例页面
```

## 📋 响应格式

### 成功响应
```json
{
  "success": true,
  "data": {...},
  "total": 100,
  "page": 1,
  "message": "操作成功"
}
```

### 错误响应
```json
{
  "success": false,
  "error": "错误信息",
  "code": 404
}
```

## 🎯 数据类型说明

- **tangshi**: 唐诗
- **songci**: 宋词  
- **songshi**: 宋诗
- **shijing**: 诗经
- **lunyu**: 论语
- **chuci**: 楚辞

## 💡 使用技巧

1. **分页参数**: `page` 和 `limit` 支持分页获取
2. **编码**: 所有中文参数需使用URL编码
3. **跨域**: 已支持CORS，可直接前端调用
4. **缓存**: 生产环境静态资源缓存1天
5. **压缩**: 启用gzip压缩，传输效率更高

## 🔧 开发示例

### JavaScript
```javascript
// 获取随机唐诗
fetch('http://localhost:9100/tangshi/random')
  .then(res => res.json())
  .then(data => console.log(data));

// 搜索李白作品
fetch('http://localhost:9100/tangshi/author/李白')
  .then(res => res.json())
  .then(data => console.log(data.data));
```

### Python
```python
import requests

# 获取每日推荐
response = requests.get('http://localhost:9100/daily')
data = response.json()
print(data)
```

---
**📞 技术支持**: 如有问题请查看服务器日志或提交issue
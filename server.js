#!/usr/bin/env node

/**
 * 中文诗词API服务器
 * 基于 chinese-poetry 数据库的完整RESTful API服务
 * 版本: 2.0.0
 * 作者: Your Name
 * 启动: npm start
 */

// ==================== 依赖导入 ====================
const express = require('express');
const cors = require('cors');
const compression = require('compression');
const fs = require('fs');
const path = require('path');

// ==================== 初始化 ====================
const app = express();
const PORT = process.env.PORT || 9100;
const HOST = process.env.HOST || '0.0.0.0';
const NODE_ENV = process.env.NODE_ENV || 'development';

// ==================== 中间件配置 ====================
app.use(cors({
  origin: '*',
  methods: ['GET', 'POST', 'OPTIONS'],
  allowedHeaders: ['Content-Type', 'Authorization']
}));

app.use(compression({
  level: 6,
  threshold: 1024
}));

app.use(express.json({ limit: '10mb' }));
app.use(express.urlencoded({ extended: true, limit: '10mb' }));

// 静态文件服务 - 用于HTML界面
app.use(express.static(path.join(__dirname, 'public'), {
  maxAge: 0,
  setHeaders: (res, filePath) => {
    if (filePath.endsWith('.html')) {
      // 完全禁用缓存
      res.setHeader('Cache-Control', 'no-cache, no-store, must-revalidate');
      res.setHeader('Pragma', 'no-cache');
      res.setHeader('Expires', '0');
    }
  }
}));

// favicon
app.get('/favicon.ico', (req, res) => {
  const svgPath = path.join(__dirname, 'public', 'favicon.svg');
  if (fs.existsSync(svgPath)) {
    res.setHeader('Content-Type', 'image/svg+xml');
    res.sendFile(svgPath);
  } else {
    res.status(204).end();
  }
});

// 允许访问数据文件（用于调试和备用数据源）
app.use('/data', express.static(path.join(__dirname, 'data'), {
  maxAge: '0', // 禁用缓存，确保获取最新数据
  setHeaders: (res, filePath) => {
    res.setHeader('Access-Control-Allow-Origin', '*');
    res.setHeader('Cache-Control', 'public, max-age=0');
  }
}));

// 数据同步API路由
const syncDataRouter = require('./api/sync-data');
app.use('/api/sync-data', syncDataRouter);

// AI 解诗接口（白话译文 / 赏析 / 字词注释）
const aiExplainRouter = require('./api/ai-explain');
app.use('/api/ai', aiExplainRouter);



// 请求日志中间件
app.use((req, res, next) => {
  const start = Date.now();
  const timestamp = new Date().toISOString();
  
  res.on('finish', () => {
    const duration = Date.now() - start;
    const logMessage = `${timestamp} ${req.method} ${req.url} ${res.statusCode} ${duration}ms`;
    
    if (res.statusCode >= 400) {
      console.error(`❌ ${logMessage}`);
    } else if (duration > 1000) {
      console.warn(`⚠️  ${logMessage} (慢请求)`);
    } else {
      console.log(`✅ ${logMessage}`);
    }
  });
  
  next();
});

// ==================== 全局变量 ====================
let tangPoems = [];      // 唐诗
let songCi = [];         // 宋词
let songShi = [];        // 宋诗
let shijing = [];        // 诗经
let lunyu = [];          // 论语
let chuci = [];          // 楚辞
let mengxue = [];        // 蒙学
let sishuwujing = {};    // 四书五经
let youmengying = [];    // 幽梦影

// 索引数据
let tangAuthorIndex = {};
let ciAuthorIndex = {};
let songShiAuthorIndex = {};
let ciPaiIndex = {};
let shijingChapterIndex = {};
// 工具函数：递归获取目录下所有 .json 文件（同步版本，供 API 端点调用）
function getAllJsonFiles(dir) {
  let results = [];
  const items = fs.readdirSync(dir);
  for (const item of items) {
    const fullPath = path.join(dir, item);
    const stat = fs.statSync(fullPath);
    if (stat.isDirectory()) {
      results = results.concat(getAllJsonFiles(fullPath));
    } else if (item.endsWith('.json')) {
      results.push(fullPath);
    }
  }
  return results;
}
// 新增：其他类型的作者索引
let yuanquAuthorIndex = {};
let nalanAuthorIndex = {};
let caocaoAuthorIndex = {};
let wudaiAuthorIndex = {};
let youmengyingAuthorIndex = {};
let shuimoAuthorIndex = {};
let yudingAuthorIndex = {};
let shijingAuthorIndex = {};
let lunyuAuthorIndex = {};
let chuciAuthorIndex = {};
let mengxueAuthorIndex = {};
let sishuwujingAuthorIndex = {};

// ==================== 数据加载函数 ====================
// 辅助：异步读取并解析 JSON 文件（不阻塞事件循环）
async function readJsonFile(filePath) {
  const raw = await fs.promises.readFile(filePath, 'utf8');
  return JSON.parse(raw);
}

async function loadData() {
  // 智能查找数据目录：支持多种部署场景
  const possiblePaths = [
    path.join(__dirname, 'data'),                    // 标准位置
    path.join(__dirname, '..', 'data'),              // 父目录
    path.join(process.env.HOME || '', 'share/chinese-poetry-api/data'), // 共享目录
    path.join('/home', process.env.USER || 'lgy', 'share/chinese-poetry-api/data'), // Linux典型路径
  ];
  
  let dataPath = null;
  for (const testPath of possiblePaths) {
    if (fs.existsSync(testPath)) {
      dataPath = testPath;
      break;
    }
  }
  
  if (!dataPath) {
    console.error('❌ 所有数据路径都不存在');
    possiblePaths.forEach(p => console.error(`  - ${p}`));
    return false;
  }
  
  try {
    // 1. 加载唐诗
    // 1.1 从全唐诗目录加载
    const tangDir = path.join(dataPath, '全唐诗');
    const shuimoDir = path.join(dataPath, '水墨唐诗');
    if (fs.existsSync(tangDir)) {
      const files = (await fs.promises.readdir(tangDir))
        .filter(file => file.startsWith('poet.tang.') && file.endsWith('.json'))
        .sort();
      for (const file of files) {
        try {
          const data = await readJsonFile(path.join(tangDir, file));
          tangPoems = tangPoems.concat(data);
        } catch (error) {
          console.error(`   ❌ ${file}: ${error.message}`);
        }
      }
    }
    
    // 1.2 从水墨唐诗目录加载
    if (fs.existsSync(shuimoDir)) {
      const files = (await fs.promises.readdir(shuimoDir))
        .filter(file => file.endsWith('.json'))
        .sort();
      for (const file of files) {
        try {
          const data = await readJsonFile(path.join(shuimoDir, file));
          tangPoems = tangPoems.concat(data);
        } catch (error) {
          console.error(`   ❌ 水墨唐诗/${file}: ${error.message}`);
        }
      }
    }
    
    // 1.3 备用：从json目录加载
    if (!fs.existsSync(tangDir) && !fs.existsSync(shuimoDir)) {
      const fallbackDir = path.join(dataPath, 'json');
      if (fs.existsSync(fallbackDir)) {
        const files = (await fs.promises.readdir(fallbackDir))
          .filter(file => file.startsWith('poet.tang.') && file.endsWith('.json'))
          .sort();
        for (const file of files) {
          try {
            const data = await readJsonFile(path.join(fallbackDir, file));
            tangPoems = tangPoems.concat(data);
          } catch (error) {
            console.error(`   ❌ json/${file}: ${error.message}`);
          }
        }
      }
    }
    
    // 2. 加载宋词
    let ciDir = path.join(dataPath, '宋词');
    if (!fs.existsSync(ciDir)) ciDir = path.join(dataPath, 'ci');
    if (fs.existsSync(ciDir)) {
      const files = (await fs.promises.readdir(ciDir))
        .filter(file => file.startsWith('ci.song.') && file.endsWith('.json'))
        .sort();
      for (const file of files) {
        try {
          const data = await readJsonFile(path.join(ciDir, file));
          songCi = songCi.concat(data);
        } catch (error) {
          console.error(`   ❌ ${file}: ${error.message}`);
        }
      }
    }
    
    // 3. 加载宋诗（文件在全唐诗目录）
    let songDir = path.join(dataPath, '全唐诗');
    if (!fs.existsSync(songDir)) songDir = path.join(dataPath, 'json');
    if (fs.existsSync(songDir)) {
      const files = (await fs.promises.readdir(songDir))
        .filter(file => file.startsWith('poet.song.') && file.endsWith('.json'))
        .sort();
      for (const file of files) {
        try {
          const data = await readJsonFile(path.join(songDir, file));
          songShi = songShi.concat(data);
        } catch (error) {
          console.error(`   ❌ ${file}: ${error.message}`);
        }
      }
    }
    
    // 4. 加载古典文集
    
    // 诗经
    let shijingPath = path.join(dataPath, '诗经/shijing.json');
    if (!fs.existsSync(shijingPath)) shijingPath = path.join(dataPath, 'shijing/shijing.json');
    if (fs.existsSync(shijingPath)) {
      shijing = await readJsonFile(shijingPath);
    }
    
    // 论语
    let lunyuPath = path.join(dataPath, 'lunyu/lunyu.json');
    if (!fs.existsSync(lunyuPath)) lunyuPath = path.join(dataPath, '论语/lunyu.json');
    if (fs.existsSync(lunyuPath)) {
      lunyu = await readJsonFile(lunyuPath);
    }
    
    // 楚辞
    let chuciPath = path.join(dataPath, 'chuci/chuci.json');
    if (!fs.existsSync(chuciPath)) chuciPath = path.join(dataPath, '楚辞/chuci.json');
    if (fs.existsSync(chuciPath)) {
      chuci = await readJsonFile(chuciPath);
    }
    
    // 蒙学
    let mengxueDir = path.join(dataPath, '蒙学');
    if (!fs.existsSync(mengxueDir)) mengxueDir = path.join(dataPath, 'mengxue');
    if (fs.existsSync(mengxueDir)) {
      const files = (await fs.promises.readdir(mengxueDir))
        .filter(f => f.endsWith('.json'))
        .sort();
      for (const file of files) {
        try {
          const data = await readJsonFile(path.join(mengxueDir, file));
          const name = file.replace('.json', '');
          if (Array.isArray(data)) {
            mengxue = mengxue.concat(data.map(item => ({ ...item, source: name })));
          } else if (typeof data === 'object' && data !== null) {
            mengxue.push({ ...data, source: name });
          }
        } catch (error) {
          console.error(`   ❌ 蒙学/${file}: ${error.message}`);
        }
      }
    }
    
    // 四书五经
    let sishuDir = path.join(dataPath, '四书五经');
    if (!fs.existsSync(sishuDir)) sishuDir = path.join(dataPath, 'sishuwujing');
    if (fs.existsSync(sishuDir)) {
      const files = (await fs.promises.readdir(sishuDir)).filter(f => f.endsWith('.json'));
      for (const file of files) {
        const name = file.replace('.json', '');
        try {
          sishuwujing[name] = await readJsonFile(path.join(sishuDir, file));
        } catch (error) {
          console.error(`   ❌ 四书五经/${file}: ${error.message}`);
        }
      }
    }
    
    // 幽梦影
    let youmengyingDir = path.join(dataPath, '幽梦影');
    if (!fs.existsSync(youmengyingDir)) youmengyingDir = path.join(dataPath, 'youmengying');
    if (fs.existsSync(youmengyingDir)) {
      const files = (await fs.promises.readdir(youmengyingDir))
        .filter(f => f.endsWith('.json'))
        .sort();
      for (const file of files) {
        try {
          const data = await readJsonFile(path.join(youmengyingDir, file));
          if (Array.isArray(data)) {
            // 幽梦影数据无 author 字段，统一补上 "张潮"
            youmengying = youmengying.concat(data.map(item => ({ ...item, author: item.author || '张潮' })));
          } else if (typeof data === 'object' && data !== null) {
            youmengying.push({ ...data, author: data.author || '张潮' });
          }
        } catch (error) {
          console.error(`   ❌ 幽梦影/${file}: ${error.message}`);
        }
      }
    }
    
    return true;
    
  } catch (error) {
    console.error('❌ 数据加载失败:', error);
    return false;
  }
}

// ==================== 索引构建函数 ====================
function buildIndices() {
  
  
  // 唐诗作者索引
  tangAuthorIndex = {};
  tangPoems.forEach(poem => {
    if (poem.author) {
      if (!tangAuthorIndex[poem.author]) tangAuthorIndex[poem.author] = [];
      tangAuthorIndex[poem.author].push(poem);
    }
  });
  
  
  // 宋词作者索引
  ciAuthorIndex = {};
  songCi.forEach(ci => {
    if (ci.author) {
      if (!ciAuthorIndex[ci.author]) ciAuthorIndex[ci.author] = [];
      ciAuthorIndex[ci.author].push(ci);
    }
  });
  
  
  // 宋诗作者索引
  songShiAuthorIndex = {};
  songShi.forEach(poem => {
    if (poem.author) {
      if (!songShiAuthorIndex[poem.author]) songShiAuthorIndex[poem.author] = [];
      songShiAuthorIndex[poem.author].push(poem);
    }
  });
  
  
  // 宋词词牌索引
  ciPaiIndex = {};
  songCi.forEach(ci => {
    if (ci.rhythmic) {
      if (!ciPaiIndex[ci.rhythmic]) ciPaiIndex[ci.rhythmic] = [];
      ciPaiIndex[ci.rhythmic].push(ci);
    }
  });
  
  
  // 诗经章节索引
  shijingChapterIndex = {};
  shijing.forEach(item => {
    if (item.chapter) {
      if (!shijingChapterIndex[item.chapter]) shijingChapterIndex[item.chapter] = [];
      shijingChapterIndex[item.chapter].push(item);
    }
  });
  
  // 幽梦影作者索引
  youmengyingAuthorIndex = {};
  youmengying.forEach(item => {
    if (item.author) {
      if (!youmengyingAuthorIndex[item.author]) youmengyingAuthorIndex[item.author] = [];
      youmengyingAuthorIndex[item.author].push(item);
    }
  });
  
}

// ==================== 工具函数 ====================
function getRandomItem(arr) {
  return arr.length > 0 ? arr[Math.floor(Math.random() * arr.length)] : null;
}

// 提取公共分页函数
function getPaginationParams(req) {
  const page = Math.max(1, parseInt(req.query.page) || 1);
  const limit = Math.min(100, Math.max(1, parseInt(req.query.limit) || 20));
  return { page, limit };
}

// 通用作者查询函数
function getAuthorWorks(author, data, type) {
  const results = data.filter(item => item.author && item.author.includes(author));
  return successResponse({
    author,
    type,
    total: results.length,
    poems: results.slice(0, 50)
  });
}

// 通用随机获取函数
function getRandomByType(data, type) {
  const item = getRandomItem(data);
  return successResponse({ ...item, type });
}

function searchInArray(arr, keyword, options = {}) {
  if (!keyword || !arr.length) return [];
  
  const {
    fields = ['title', 'author', 'paragraphs'],
    limit = 50,
    caseSensitive = false
  } = options;
  
  const searchKey = caseSensitive ? keyword : keyword.toLowerCase();
  
  return arr.filter(item => {
    return fields.some(field => {
      if (!item[field]) return false;
      
      let value;
      if (Array.isArray(item[field])) {
        value = item[field].join(' ');
      } else {
        value = item[field].toString();
      }
      
      if (!caseSensitive) {
        value = value.toLowerCase();
      }
      
      return value.includes(searchKey);
    });
  }).slice(0, limit);
}

function formatPoemResponse(poem, type = '') {
  if (!poem) return null;
  
  const response = { ...poem };
  if (type) response._type = type;
  response._timestamp = new Date().toISOString();
  
  return response;
}

// ==================== 响应包装器 ====================
function successResponse(data, message = '成功') {
  return {
    success: true,
    message,
    data,
    timestamp: new Date().toISOString()
  };
}

function errorResponse(message, code = 400) {
  return {
    success: false,
    error: {
      code,
      message
    },
    timestamp: new Date().toISOString()
  };
}

// ==================== API路由定义 ====================

// 首页 - 智能响应（HTML或JSON）
app.get('/', (req, res) => {
  const accept = req.headers.accept || '';
  
  // 如果是浏览器请求，返回简洁版HTML
  if (accept.includes('text/html') && !req.query.json) {
    const htmlPath = path.join(__dirname, 'public/index-minimal.html');
    if (fs.existsSync(htmlPath)) {
      return res.sendFile(htmlPath);
    }
  }
  
  // 否则返回JSON
  res.json(successResponse({
    api: {
      name: '中文诗词API',
      version: '0.91',
      description: '最全中文诗词数据库RESTful API服务',
      author: '基于 chinese-poetry 项目构建',
      documentation: '/docs',
      examples: '/examples',
      repository: 'https://github.com/chinese-poetry/chinese-poetry'
    },
    statistics: {
      tangshi: tangPoems.length,
      songci: songCi.length,
      songshi: songShi.length,
      shijing: shijing.length,
      lunyu: lunyu.length,
      chuci: chuci.length,
      mengxue: mengxue.length,
      sishuwujing: Object.keys(sishuwujing).reduce((sum, key) => sum + sishuwujing[key].length, 0),
      total: tangPoems.length + songCi.length + songShi.length + 
             shijing.length + lunyu.length + chuci.length + 
             mengxue.length + Object.keys(sishuwujing).reduce((sum, key) => sum + sishuwujing[key].length, 0)
    },
    endpoints: {
      core: {
        home: 'GET /',
        docs: 'GET /docs',
        health: 'GET /health',
        status: 'GET /status'
      },
      random: {
        all: 'GET /random',
        tangshi: 'GET /tangshi/random',
        songci: 'GET /songci/random',
        songshi: 'GET /songshi/random',
        shijing: 'GET /shijing/random',
        lunyu: 'GET /lunyu/random',
        chuci: 'GET /chuci/random'
      },
      search: {
        keyword: 'GET /search/:keyword',
        author_all: 'GET /author/all/:name',
        advanced: 'GET /advanced/search'
      },
      batch: {
        tangshi: 'GET /batch/tangshi?page=1&limit=20',
        songci: 'GET /batch/songci?page=1&limit=20',
        songshi: 'GET /batch/songshi?page=1&limit=20'
      },
      analysis: {
        stats: 'GET /stats',
        authors: 'GET /stats/authors',
        popular: 'GET /stats/popular'
      }
    },
    server: {
      host: HOST,
      port: PORT,
      environment: NODE_ENV,
      uptime: process.uptime()
    }
  }, '欢迎使用中文诗词API'));
});

// API文档页面
app.get('/docs', (req, res) => {
  const accept = req.headers.accept || '';
  
  if (accept.includes('text/html') && !req.query.json) {
    const docsPath = path.join(__dirname, 'public/docs.html');
    if (fs.existsSync(docsPath)) {
      return res.sendFile(docsPath);
    }
  }
  
  res.json(successResponse({
    title: '中文诗词API文档',
    version: '0.91',
    base_url: `http://${HOST}:${PORT}`,
    endpoints: [
      {
        category: '核心接口',
        endpoints: [
          { method: 'GET', path: '/', description: '首页信息' },
          { method: 'GET', path: '/health', description: '健康检查' },
          { method: 'GET', path: '/status', description: '服务状态' },
          { method: 'GET', path: '/docs', description: 'API文档' }
        ]
      },
      {
        category: '随机获取',
        endpoints: [
          { method: 'GET', path: '/random', description: '随机一首（所有类型）' },
          { method: 'GET', path: '/tangshi/random', description: '随机唐诗' },
          { method: 'GET', path: '/songci/random', description: '随机宋词' },
          { method: 'GET', path: '/songshi/random', description: '随机宋诗' },
          { method: 'GET', path: '/shijing/random', description: '随机诗经' },
          { method: 'GET', path: '/lunyu/random', description: '随机论语' },
          { method: 'GET', path: '/chuci/random', description: '随机楚辞' }
        ]
      },
      {
        category: '作者相关',
        endpoints: [
          { method: 'GET', path: '/author/all/:name', description: '作者全部作品（跨类型）' },
          { method: 'GET', path: '/tangshi/author/:name', description: '唐诗作者作品' },
          { method: 'GET', path: '/songci/author/:name', description: '宋词作者作品' },
          { method: 'GET', path: '/songshi/author/:name', description: '宋诗作者作品' },
          { method: 'GET', path: '/songci/cipai/:name', description: '宋词词牌作品' },
          { method: 'GET', path: '/shijing/chapter/:name', description: '诗经章节作品' }
        ]
      },
      {
        category: '搜索接口',
        endpoints: [
          { method: 'GET', path: '/search/:keyword', description: '综合关键词搜索' },
          { method: 'GET', path: '/tangshi/search/:keyword', description: '唐诗搜索' },
          { method: 'GET', path: '/songci/search/:keyword', description: '宋词搜索' },
          { method: 'GET', path: '/songshi/search/:keyword', description: '宋诗搜索' },
          { method: 'GET', path: '/advanced/search', description: '高级搜索（支持多个参数）' }
        ]
      },
      {
        category: '批量获取',
        endpoints: [
          { method: 'GET', path: '/batch/tangshi', description: '批量获取唐诗（支持分页）' },
          { method: 'GET', path: '/batch/songci', description: '批量获取宋词（支持分页）' },
          { method: 'GET', path: '/batch/songshi', description: '批量获取宋诗（支持分页）' }
        ]
      },
      {
        category: '统计分析',
        endpoints: [
          { method: 'GET', path: '/stats', description: '数据统计概览' },
          { method: 'GET', path: '/stats/authors', description: '作者统计排行' },
          { method: 'GET', path: '/stats/popular', description: '热门作品统计' },
          { method: 'GET', path: '/stats/words', description: '高频词汇统计' }
        ]
      },
      {
        category: '实用功能',
        endpoints: [
          { method: 'GET', path: '/daily', description: '每日推荐诗词' },
          { method: 'GET', path: '/poem/:id', description: '按ID获取诗词' },
          { method: 'GET', path: '/classics/:type', description: '获取经典文集' }
        ]
      }
    ],
    query_parameters: {
      page: '页码（从1开始）',
      limit: '每页数量（默认20，最大100）',
      q: '搜索关键词',
      author: '作者名称',
      title: '诗词标题',
      dynasty: '朝代（tang/song）',
      type: '类型（shi/ci）'
    },
    examples: {
      random_tangshi: `curl http://${HOST}:${PORT}/tangshi/random`,
      search_author: `curl http://${HOST}:${PORT}/author/all/李白`,
      advanced_search: `curl "http://${HOST}:${PORT}/advanced/search?q=明月&dynasty=tang&limit=10"`
    }
  }));
});

// 示例页面
app.get('/examples', (req, res) => {
  const examplesPath = path.join(__dirname, 'public/examples.html');
  if (fs.existsSync(examplesPath)) {
    return res.sendFile(examplesPath);
  }
  res.json(successResponse({
    message: '示例页面建设中',
    examples_available: true
  }));
});

// 管理后台页面
app.get('/admin', (req, res) => {
  const adminPath = path.join(__dirname, 'public/admin.html');
  if (fs.existsSync(adminPath)) {
    return res.sendFile(adminPath);
  }
  res.status(404).json(errorResponse('管理页面不存在', 404));
});

// ==================== 健康检查接口 ====================
app.get('/health', (req, res) => {
  const memory = process.memoryUsage();
  
  // 检查数据目录是否存在
  const possiblePaths = [
    path.join(__dirname, 'data'),
    path.join(__dirname, '..', 'data'),
    path.join(process.env.HOME || '', 'share/chinese-poetry-api/data'),
    path.join('/home', process.env.USER || 'lgy', 'share/chinese-poetry-api/data'),
  ];
  
  let dataDirectoryExists = false;
  let dataDirectoryPath = null;
  
  for (const testPath of possiblePaths) {
    if (fs.existsSync(testPath)) {
      dataDirectoryExists = true;
      dataDirectoryPath = testPath;
      break;
    }
  }
  
  // 检查数据索引文件是否存在
  let dataIndexExists = false;
  let lastUpdateTime = null;
  
  if (dataDirectoryPath) {
    const indexPath = path.join(dataDirectoryPath, 'data_index.json');
    dataIndexExists = fs.existsSync(indexPath);
    
    if (dataIndexExists) {
      try {
        const indexContent = JSON.parse(fs.readFileSync(indexPath, 'utf8'));
        lastUpdateTime = indexContent.update_time;
      } catch (error) {
        console.warn('读取数据索引失败:', error.message);
      }
    }
  }
  
  res.json(successResponse({
    status: 'healthy',
    timestamp: new Date().toISOString(),
    uptime: process.uptime(),
    memory: {
      rss: `${Math.round(memory.rss / 1024 / 1024)} MB`,
      heapTotal: `${Math.round(memory.heapTotal / 1024 / 1024)} MB`,
      heapUsed: `${Math.round(memory.heapUsed / 1024 / 1024)} MB`,
      external: `${Math.round(memory.external / 1024 / 1024)} MB`
    },
    data: {
      directory_exists: dataDirectoryExists,
      directory_path: dataDirectoryPath,
      index_exists: dataIndexExists,
      loaded: tangPoems.length > 0,
      tangshi: tangPoems.length,
      songci: songCi.length,
      songshi: songShi.length,
      shijing: shijing.length,
      lunyu: lunyu.length,
      chuci: chuci.length,
      mengxue: mengxue.length,
      sishuwujing: Object.keys(sishuwujing).length,
      total: tangPoems.length + songCi.length + songShi.length + shijing.length + lunyu.length + chuci.length + mengxue.length
    },
    data_info: {
      data_directory_exists: dataDirectoryExists,
      data_directory: dataDirectoryPath,
      last_update: lastUpdateTime
    },
    server: {
      node_version: process.version,
      platform: process.platform,
      environment: NODE_ENV
    }
  }, '服务运行正常'));
});

// 服务状态
app.get('/status', (req, res) => {
  res.json(successResponse({
    server: {
      name: 'chinese-poetry-api',
      version: '0.91',
      host: HOST,
      port: PORT,
      environment: NODE_ENV,
      start_time: new Date(Date.now() - process.uptime() * 1000).toISOString(),
      uptime: process.uptime()
    },
    requests: {
      total: req.app.get('requestCount') || 0
    },
    performance: {
      memory_usage: `${Math.round(process.memoryUsage().heapUsed / 1024 / 1024)} MB`,
      load_average: process.cpuUsage()
    },
    data_status: {
      tangshi: { loaded: tangPoems.length > 0, count: tangPoems.length },
      songci: { loaded: songCi.length > 0, count: songCi.length },
      songshi: { loaded: songShi.length > 0, count: songShi.length },
      shijing: { loaded: shijing.length > 0, count: shijing.length },
      lunyu: { loaded: lunyu.length > 0, count: lunyu.length },
      chuci: { loaded: chuci.length > 0, count: chuci.length },
      mengxue: { loaded: mengxue.length > 0, count: mengxue.length },
      sishuwujing: { loaded: Object.keys(sishuwujing).length > 0, books: Object.keys(sishuwujing).length },
      total_loaded: tangPoems.length + songCi.length + songShi.length + shijing.length + lunyu.length + chuci.length + mengxue.length
    }
  }));
});

// ==================== 随机获取接口 ====================
app.get('/random', (req, res) => {
  const types = [
    { name: 'tangshi', data: tangPoems, weight: 35 },
    { name: 'songci', data: songCi, weight: 30 },
    { name: 'songshi', data: songShi, weight: 25 },
    { name: 'shijing', data: shijing, weight: 10 }
  ].filter(t => t.data.length > 0);

  if (types.length === 0) {
    return res.status(404).json(errorResponse('没有可用的诗词数据', 404));
  }

  const totalWeight = types.reduce((sum, t) => sum + t.weight, 0);
  let random = Math.random() * totalWeight;
  let selectedType;

  for (const type of types) {
    random -= type.weight;
    if (random <= 0) {
      selectedType = type;
      break;
    }
  }

  const poem = getRandomItem(selectedType.data);
  res.json(successResponse(formatPoemResponse(poem, selectedType.name), '随机获取成功'));
});

// 通用随机获取路由（用函数动态读取全局变量，避免闭包捕获初始空数组）
const randomRouteTypes = {
  '/tangshi/random': { dataRef: () => tangPoems, type: 'tangshi', name: '唐诗' },
  '/songci/random': { dataRef: () => songCi, type: 'songci', name: '宋词' },
  '/songshi/random': { dataRef: () => songShi, type: 'songshi', name: '宋诗' },
  '/shijing/random': { dataRef: () => shijing, type: 'shijing', name: '诗经' },
  '/lunyu/random': { dataRef: () => lunyu, type: 'lunyu', name: '论语' },
  '/chuci/random': { dataRef: () => chuci, type: 'chuci', name: '楚辞' },
  '/mengxue/random': { dataRef: () => mengxue, type: 'mengxue', name: '蒙学' },
  '/youmengying/random': { dataRef: () => youmengying, type: 'youmengying', name: '幽梦影' }
};

Object.entries(randomRouteTypes).forEach(([path, config]) => {
  app.get(path, (req, res) => {
    const data = config.dataRef();
    const item = getRandomItem(data);
    if (!item) {
      return res.status(404).json(errorResponse(`没有可用的${config.name}数据`, 404));
    }
    res.json(successResponse(formatPoemResponse(item, config.type), `随机${config.name}获取成功`));
  });
});

// ==================== 作者相关接口 ====================
app.get('/author/all/:name', (req, res) => {
  const author = req.params.name;
  
  const results = {
    author,
    tangshi: tangAuthorIndex[author] || [],
    songci: ciAuthorIndex[author] || [],
    songshi: songShiAuthorIndex[author] || []
  };
  
  results.total = results.tangshi.length + results.songci.length + results.songshi.length;
  
  if (results.total === 0) {
    return res.status(404).json(errorResponse(`未找到作者"${author}"的作品`, 404));
  }
  
  res.json(successResponse(results, `找到作者"${author}"的${results.total}首作品`));
});

// 唐诗作者
app.get('/tangshi/author/:author', (req, res) => {
  const author = req.params.author;
  const poems = tangAuthorIndex[author] || [];
  const page = Math.max(1, parseInt(req.query.page) || 1);
  const limit = Math.min(100, Math.max(1, parseInt(req.query.limit) || 20));
  const start = (page - 1) * limit;
  const end = start + limit;
  const paginatedPoems = poems.slice(start, end);
  
  if (poems.length === 0) {
    return res.status(404).json(errorResponse(`未找到作者"${author}"的唐诗`, 404));
  }
  
  res.json(successResponse({
    author,
    count: poems.length,
    page,
    limit,
    totalPages: Math.ceil(poems.length / limit),
    poems: paginatedPoems
  }, `找到作者"${author}"的${poems.length}首唐诗`));
});

// 宋词作者
app.get('/songci/author/:author', (req, res) => {
  const author = req.params.author;
  const poems = ciAuthorIndex[author] || [];
  const page = Math.max(1, parseInt(req.query.page) || 1);
  const limit = Math.min(100, Math.max(1, parseInt(req.query.limit) || 20));
  const start = (page - 1) * limit;
  const end = start + limit;
  const paginatedPoems = poems.slice(start, end);
  
  if (poems.length === 0) {
    return res.status(404).json(errorResponse(`未找到作者"${author}"的宋词`, 404));
  }
  
  res.json(successResponse({
    author,
    count: poems.length,
    page,
    limit,
    totalPages: Math.ceil(poems.length / limit),
    poems: paginatedPoems
  }, `找到作者"${author}"的${poems.length}首宋词`));
});

// 宋诗作者
app.get('/songshi/author/:author', (req, res) => {
  const author = req.params.author;
  const poems = songShiAuthorIndex[author] || [];
  const page = Math.max(1, parseInt(req.query.page) || 1);
  const limit = Math.min(100, Math.max(1, parseInt(req.query.limit) || 20));
  const start = (page - 1) * limit;
  const end = start + limit;
  const paginatedPoems = poems.slice(start, end);
  
  if (poems.length === 0) {
    return res.status(404).json(errorResponse(`未找到作者"${author}"的宋诗`, 404));
  }
  
  res.json(successResponse({
    author,
    count: poems.length,
    page,
    limit,
    totalPages: Math.ceil(poems.length / limit),
    poems: paginatedPoems
  }, `找到作者"${author}"的${poems.length}首宋诗`));
});

// 通用作者路由：处理元曲、纳兰词、楚辞等新类型
// type 到数据目录的映射
const typeToDirMap = {
    'yuanqu': '元曲',
    'nalan': '纳兰性德',
    'chuci': '楚辞',
    'caocao': '曹操诗集',
    'wudai': '五代诗词',
    'youmengying': '幽梦影',
    'shuimo': '水墨唐诗',
    'yuding': '御定全唐詩',
    'shijing': '诗经',
    'lunyu': '论语',
    'mengxue': '蒙学',
    'sishuwujing': '四书五经'
};

// type 到中文名称的映射
const typeToLabelMap = {
    'yuanqu': '元曲',
    'nalan': '纳兰词',
    'chuci': '楚辞',
    'caocao': '曹操诗集',
    'wudai': '五代诗词',
    'youmengying': '幽梦影',
    'shuimo': '水墨唐诗',
    'yuding': '御定唐诗',
    'shijing': '诗经',
    'lunyu': '论语',
    'mengxue': '蒙学',
    'sishuwujing': '四书五经'
};

app.get('/:type/author/:author', (req, res) => {
    const type = req.params.type;
    const author = req.params.author;
    
    // 已由特定路由处理的类型，跳过（避免重复）
    if (['tangshi', 'songci', 'songshi', 'random'].includes(type)) {
        return res.status(404).json(errorResponse(`未知类型: ${type}`, 404));
    }
    
    const dirName = typeToDirMap[type];
    if (!dirName) {
        return res.status(404).json(errorResponse(`不支持的类型: ${type}`, 404));
    }
    
    // 查找数据目录
    const possiblePaths = [
        path.join(__dirname, 'data', dirName),
        path.join(__dirname, '..', 'data', dirName),
        path.join(process.env.HOME || '', 'share/chinese-poetry-api/data', dirName),
        path.join('/home', process.env.USER || 'lgy', 'share/chinese-poetry-api/data', dirName)
    ];
    
    let typeDir = null;
    for (const testPath of possiblePaths) {
        if (fs.existsSync(testPath)) {
            typeDir = testPath;
            break;
        }
    }
    
    if (!typeDir) {
        return res.status(500).json(errorResponse(`数据目录不存在: ${dirName}`, 500));
    }
    
    try {
        // 已在内存中有完整数据的类型，直接用内存索引（含 author fallback）
        const inMemoryIndexes = {
          'youmengying': youmengyingAuthorIndex,
          'chuci': chuciAuthorIndex
        };
        
        if (inMemoryIndexes[type] && inMemoryIndexes[type][author]) {
          const authorPoems = inMemoryIndexes[type][author];
          const page = Math.max(1, parseInt(req.query.page) || 1);
          const limit = Math.min(100, Math.max(1, parseInt(req.query.limit) || 20));
          const start = (page - 1) * limit;
          const end = start + limit;
          const paginatedPoems = authorPoems.slice(start, end);
          return res.json(successResponse({
            author,
            count: authorPoems.length,
            page,
            limit,
            totalPages: Math.ceil(authorPoems.length / limit),
            poems: paginatedPoems
          }, `找到作者"${author}"的${authorPoems.length}首${typeToLabelMap[type] || type}作品`));
        }
        
        // 动态读取该类型的所有 JSON 文件，查找匹配作者的作品
        const files = getAllJsonFiles(typeDir).sort();
        const authorPoems = [];
        
        for (const filePath of files) {
            const rawData = JSON.parse(fs.readFileSync(filePath, 'utf8'));
            
            // 统一转为数组
            let poems = [];
            if (Array.isArray(rawData)) {
              poems = rawData;
            } else if (typeof rawData === 'object' && rawData !== null) {
              poems = [rawData];
            }
            
            // 检查是否有 author 字段
            const hasAuthorField = poems.length > 0 && poems[0].author !== undefined;
            
            if (hasAuthorField) {
              poems.forEach(poem => {
                if (poem.author === author) {
                  authorPoems.push(poem);
                }
              });
            } else {
              // 无 author 字段，用文件名匹配
              const fileAuthor = path.basename(filePath, '.json');
              if (fileAuthor === author || decodeURIComponent(author) === fileAuthor) {
                poems.forEach(p => authorPoems.push(p));
              }
            }
        }
        
        if (authorPoems.length === 0) {
            return res.status(404).json(errorResponse(`未找到作者"${author}"的${typeToLabelMap[type] || type}作品`, 404));
        }
        
        const page = Math.max(1, parseInt(req.query.page) || 1);
        const limit = Math.min(100, Math.max(1, parseInt(req.query.limit) || 20));
        const start = (page - 1) * limit;
        const end = start + limit;
        const paginatedPoems = authorPoems.slice(start, end);
        
        res.json(successResponse({
            author,
            count: authorPoems.length,
            page,
            limit,
            totalPages: Math.ceil(authorPoems.length / limit),
            poems: paginatedPoems
        }, `找到作者"${author}"的${authorPoems.length}首${typeToLabelMap[type] || type}作品`));
    } catch (error) {
        console.error(`加载${type}作者作品出错:`, error.message);
        res.status(500).json(errorResponse(`服务器内部错误: ${error.message}`, 500));
    }
});

// 宋词词牌
app.get('/songci/cipai/:cipai', (req, res) => {
  const cipai = req.params.cipai;
  const poems = ciPaiIndex[cipai] || [];
  
  if (poems.length === 0) {
    return res.status(404).json(errorResponse(`未找到词牌"${cipai}"的作品`, 404));
  }
  
  res.json(successResponse({
    cipai,
    count: poems.length,
    poems: poems.slice(0, 100)
  }, `找到词牌"${cipai}"的${poems.length}首作品`));
});

// 诗经章节
app.get('/shijing/chapter/:chapter', (req, res) => {
  const chapter = req.params.chapter;
  let poems = [];
  
  // 首先尝试使用索引
  if (shijingChapterIndex && shijingChapterIndex[chapter]) {
    poems = shijingChapterIndex[chapter];
  } else {
    // 备用：直接从数据中查找
    poems = shijing.filter(item => item.chapter === chapter);
  }
  
  if (poems.length === 0) {
    return res.status(404).json(errorResponse(`未找到诗经章节"${chapter}"`, 404));
  }
  
  // 返回第一首诗的详细内容
  const poem = poems[0];
  res.json(successResponse(formatPoemResponse(poem, 'shijing'), `获取诗经"${chapter}"章节内容`));
});

// 诗经目录
app.get('/shijing/chapters', (req, res) => {
  const chapters = Object.keys(shijingChapterIndex).map(chapter => ({
    chapter,
    count: shijingChapterIndex[chapter].length
  }));
  
  res.json(successResponse(chapters, `获取诗经章节目录，共${chapters.length}章`));
});

// 楚辞目录
app.get('/chuci/list', (req, res) => {
  let list = [];
  
  if (chuci && chuci.length > 0) {
    list = chuci.map((item, index) => ({
      index: index + 1,
      title: item.title || item.name || `第${index + 1}篇`,
      author: item.author || '屈原',
      section: item.section || ''
    }));
  } else {
    // 备用：直接从文件加载
    const chuciPath = path.join(__dirname, 'data', '楚辞', 'chuci.json');
    if (fs.existsSync(chuciPath)) {
      try {
        const chuciData = JSON.parse(fs.readFileSync(chuciPath, 'utf8'));
        list = chuciData.map((item, index) => ({
          index: index + 1,
          title: item.title || item.name || `第${index + 1}篇`,
          author: item.author || '屈原',
        section: item.section || ''
      }));
    } catch (error) {
      console.error('备用加载楚辞失败:', error);
    }
  }
  }
  
  res.json(successResponse(list, `获取楚辞目录，共${list.length}篇`));
});

// 论语目录
app.get('/lunyu/list', (req, res) => {
  let list = [];
  
  if (lunyu && lunyu.length > 0) {
    list = lunyu.map((item, index) => ({
      index: index + 1,
      chapter: item.chapter || item.title || `第${index + 1}章`,
      section: item.section || '',
      count: Array.isArray(item.paragraphs) ? item.paragraphs.length : 1
    }));
  } else {
    // 备用：直接从文件加载
    const lunyuPath = path.join(__dirname, 'data', '论语', 'lunyu.json');
    if (fs.existsSync(lunyuPath)) {
      try {
        const lunyuData = JSON.parse(fs.readFileSync(lunyuPath, 'utf8'));
        list = lunyuData.map((item, index) => ({
          index: index + 1,
          chapter: item.chapter || item.title || `第${index + 1}章`,
          section: item.section || '',
          count: Array.isArray(item.paragraphs) ? item.paragraphs.length : 1
        }));
      } catch (error) {
        console.error('备用加载论语失败:', error);
      }
    }
  }
  
  res.json(successResponse(list, `获取论语目录，共${list.length}章`));
});

// 蒙学目录
app.get('/mengxue/list', (req, res) => {
  if (!mengxue || mengxue.length === 0) {
    return res.json(successResponse([], '蒙学数据为空'));
  }
  const list = mengxue.map((item, index) => ({
    index: index + 1,
    title: item.title || item.source || `第${index + 1}部`,
    author: item.author || '佚名',
    source: item.source,
    hasContent: !!(item.content || item.paragraphs)
  }));
  res.json(successResponse(list, `获取蒙学目录，共${list.length}部`));
});

// 蒙学单部详情
app.get('/mengxue/:book', (req, res) => {
  const book = req.params.book;
  if (!mengxue || mengxue.length === 0) {
    return res.status(404).json(errorResponse('蒙学数据为空', 404));
  }
  const item = mengxue.find(m => m.source === book || m.title === book);
  if (!item) {
    return res.status(404).json(errorResponse(`未找到蒙学经典"${book}"`, 404));
  }
  const result = formatPoemResponse(item, 'mengxue');
  res.json(successResponse(result, `获取蒙学"${item.title}"内容`));
});

// 四书五经目录
app.get('/sishu/list', (req, res) => {
  const names = Object.keys(sishuwujing);
  if (names.length === 0) {
    return res.json(successResponse([], '四书五经数据为空'));
  }
  const bookNames = { daxue: '大学', zhongyong: '中庸', mengzi: '孟子' };
  const list = names.map(name => {
    const data = sishuwujing[name];
    const count = Array.isArray(data)
      ? data.length
      : (data.chapter ? 1 : 0);
    return {
      id: name,
      title: bookNames[name] || name,
      count
    };
  });
  res.json(successResponse(list, `获取四书五经目录，共${list.length}部`));
});

// 四书五经单部详情
app.get('/sishu/:book', (req, res) => {
  const book = req.params.book;
  const data = sishuwujing[book];
  if (!data) {
    return res.status(404).json(errorResponse(`未找到四书五经"${book}"`, 404));
  }
  if (Array.isArray(data)) {
    // mengzi 是数组 [{chapter, paragraphs}, ...]
    const chapters = data.map((item, i) => ({
      index: i + 1,
      chapter: item.chapter || `第${i + 1}章`,
      paragraphs: item.paragraphs || []
    }));
    res.json(successResponse({ title: '孟子', chapters }, `获取《孟子》共${chapters.length}章`));
  } else {
    // daxue, zhongyong 是 dict {chapter, paragraphs}
    const result = {
      title: data.chapter || book,
      paragraphs: data.paragraphs || []
    };
    res.json(successResponse(result, `获取《${result.title}》内容`));
  }
});

// 楚辞按标题获取
app.get('/chuci/title/:title', (req, res) => {
  const rawTitle = req.params.title;
  const title = decodeURIComponent(rawTitle);
  
  const poems = chuci.filter(item => {
    const match = (item.title && item.title === title) || (item.name && item.name === title);
    return match;
  });
  
  if (poems.length === 0) {
    return res.status(404).json(errorResponse(`未找到楚辞标题"${title}"`, 404));
  }
  
  const poem = poems[0];
  res.json(successResponse(formatPoemResponse(poem, 'chuci'), `获取楚辞"${title}"`));
});

// 论语按章节获取
app.get('/lunyu/chapter/:chapter', (req, res) => {
  const chapter = decodeURIComponent(req.params.chapter);
  const poems = lunyu.filter(item => 
    (item.chapter && item.chapter === chapter) ||
    (item.title && item.title === chapter)
  );
  
  if (poems.length === 0) {
    return res.status(404).json(errorResponse(`未找到论语章节"${chapter}"`, 404));
  }
  
  const poem = poems[0];
  res.json(successResponse(formatPoemResponse(poem, 'lunyu'), `获取论语"${chapter}"`));
});



// ==================== 搜索接口 ====================
app.get('/search/:keyword', (req, res) => {
  const keyword = req.params.keyword;
  const limit = Math.min(100, parseInt(req.query.limit) || 30);
  
  const results = {
    keyword,
    tangshi: searchInArray(tangPoems, keyword, { limit }),
    songci: searchInArray(songCi, keyword, { limit }),
    songshi: searchInArray(songShi, keyword, { limit }),
    shijing: searchInArray(shijing, keyword, { 
      fields: ['chapter', 'content', 'title'], 
      limit: Math.min(20, limit)
    })
  };
  
  results.total = results.tangshi.length + results.songci.length + 
                  results.songshi.length + results.shijing.length;
  
  res.json(successResponse(results, `搜索"${keyword}"找到${results.total}个结果`));
});

// ==================== 「我想」全库检索 ====================
// AI 把想法拆成检索词后，在八个文集里逐词全文匹配，按命中强度排序。
function wishLines(poem) {
  const out = [];
  const push = s => { if (typeof s === 'string' && s.trim() && out.length < 600) out.push(s.trim()); };
  const skip = new Set(['title', 'chapter', 'author', 'abstract', 'comment', 'comments', 'tags', 'rhythmic', 'cipai', '_type', '_timestamp', 'id']);
  const walk = v => {
    if (typeof v === 'string') { push(v); return; }
    if (Array.isArray(v)) { v.forEach(walk); return; }
    if (v && typeof v === 'object') Object.keys(v).forEach(k => { if (!skip.has(k)) walk(v[k]); });
  };
  if (Array.isArray(poem.paragraphs) && poem.paragraphs.length) poem.paragraphs.forEach(walk);
  else if (poem.paragraphs) walk(poem.paragraphs);
  else if (poem.content != null) walk(poem.content);
  return out;
}
const wishCache = new Map();
app.get('/api/wish/search', (req, res) => {
  const words = String(req.query.words || '').split(/[,，|]/).map(s => s.trim()).filter(s => s && s.length <= 12).slice(0, 10);
  if (!words.length) return res.status(400).json(errorResponse('缺少检索词'));
  const limit = Math.min(200, parseInt(req.query.limit) || 100);
  const ck = words.slice().sort().join('|') + '#' + limit;
  if (wishCache.has(ck)) {
    const cached = wishCache.get(ck);
    return res.json(successResponse(cached, `全库找到${cached.total}首相关作品（缓存）`));
  }
  const t0 = Date.now();
  const datasets = {
    tangshi: tangPoems, songci: songCi, songshi: songShi, shijing: shijing,
    lunyu: lunyu, chuci: chuci, mengxue: mengxue, youmengying: youmengying
  };
  const results = [];
  Object.keys(datasets).forEach(type => {
    (datasets[type] || []).forEach(p => {
      const title = typeof p.title === 'string' ? p.title : (typeof p.chapter === 'string' ? p.chapter : '');
      const author = typeof p.author === 'string' ? p.author : '';
      const lines = wishLines(p);
      if (!lines.length && !title && !author) return;
      const all = title + '\n' + author + '\n' + lines.join('\n');
      const hits = words.filter(w => all.includes(w));
      if (!hits.length) return;
      const matched = lines.filter(l => words.some(w => l.includes(w))).slice(0, 3);
      const score = hits.length * 10
        + (words[0] && all.includes(words[0]) ? 12 : 0)
        + words.filter(w => title.includes(w)).length * 8
        + words.filter(w => author.includes(w)).length * 3;
      results.push({
        title: title || '无题', author: author || '佚名', _type: type,
        paragraphs: lines, hits, matched, score
      });
    });
  });
  results.sort((a, b) => b.score - a.score);
  const data = { words, total: results.length, poems: results.slice(0, limit) };
  if (wishCache.size > 50) wishCache.delete(wishCache.keys().next().value);
  wishCache.set(ck, data);
  res.json(successResponse(data, `全库找到${data.total}首相关作品，用时${((Date.now() - t0) / 1000).toFixed(2)}秒`));
});

// 通用搜索接口
const searchRoutes = [
  { path: '/tangshi/search', data: tangPoems, type: 'tangshi', name: '唐诗' },
  { path: '/songci/search', data: songCi, type: 'songci', name: '宋词' },
  { path: '/songshi/search', data: songShi, type: 'songshi', name: '宋诗' }
];

searchRoutes.forEach(route => {
  app.get(`${route.path}/:keyword`, (req, res) => {
    const keyword = req.params.keyword;
    const limit = Math.min(100, parseInt(req.query.limit) || 50);
    const results = searchInArray(route.data, keyword, { limit });
    
    res.json(successResponse({
      keyword,
      type: route.type,
      count: results.length,
      poems: results
    }, `在${route.name}中搜索"${keyword}"找到${results.length}个结果`));
  });
});

// 高级搜索
app.get('/advanced/search', (req, res) => {
  const {
    q = '',
    author = '',
    title = '',
    dynasty = '',
    type = '',
    limit = 50,
    page = 1
  } = req.query;
  
  // URL解码处理中文
  const decodeQuery = (str) => {
    if (!str) return '';
    try {
      return decodeURIComponent(str);
    } catch (e) {
      return str;
    }
  };
  
  const decodedQ = decodeQuery(q);
  const decodedAuthor = decodeQuery(author);
  const decodedTitle = decodeQuery(title);
  
  const pageNum = Math.max(1, parseInt(page));
  const limitNum = Math.min(100, Math.max(1, parseInt(limit)));
  
  let source = [];
  let sourceType = 'all';
  
  // 确定数据源
  if (dynasty === 'tang') {
    source = tangPoems;
    sourceType = 'tangshi';
  } else if (dynasty === 'song' && type === 'ci') {
    source = songCi;
    sourceType = 'songci';
  } else if (dynasty === 'song') {
    source = songShi;
    sourceType = 'songshi';
  } else {
    source = [...tangPoems, ...songCi, ...songShi];
  }
  
  // 过滤
  let results = source.filter(item => {
    // 作者过滤
    if (decodedAuthor && (!item.author || !item.author.includes(decodedAuthor))) {
      return false;
    }
    
    // 标题过滤
    if (decodedTitle && (!item.title || !item.title.includes(decodedTitle))) {
      return false;
    }
    
    // 关键词搜索
    if (decodedQ) {
      const text = [
        item.title || '',
        item.author || '',
        ...(item.paragraphs || [])
      ].join(' ').toLowerCase();
      
      if (!text.includes(decodedQ.toLowerCase())) {
        return false;
      }
    }
    
    return true;
  });
  
  // 分页
  const start = (pageNum - 1) * limitNum;
  const end = start + limitNum;
  const paginatedResults = results.slice(start, end);
  
  res.json(successResponse({
    query: { q: decodedQ, author: decodedAuthor, title: decodedTitle, dynasty, type },
    source: sourceType,
    count: results.length,
    page: pageNum,
    limit: limitNum,
    totalPages: Math.ceil(results.length / limitNum),
    results: paginatedResults
  }, `高级搜索找到${results.length}个结果`));
});

// ==================== 批量获取接口 ====================
const batchRoutes = [
  { path: '/batch/tangshi', data: tangPoems, type: 'tangshi', name: '唐诗' },
  { path: '/batch/songci', data: songCi, type: 'songci', name: '宋词' },
  { path: '/batch/songshi', data: songShi, type: 'songshi', name: '宋诗' }
];

batchRoutes.forEach(route => {
  app.get(route.path, (req, res) => {
    const { page, limit } = getPaginationParams(req);
    const start = (page - 1) * limit;
    const end = start + limit;
    
    res.json(successResponse({
      type: route.type,
      page,
      limit,
      total: route.data.length,
      totalPages: Math.ceil(route.data.length / limit),
      poems: route.data.slice(start, end)
    }, `获取第${page}页${route.name}，每页${limit}首`));
  });
});

// ==================== 统计分析接口 ====================
app.get('/stats', (req, res) => {
  // 统计唐诗作者
  const tangAuthors = {};
  tangPoems.forEach(poem => {
    if (poem.author) {
      tangAuthors[poem.author] = (tangAuthors[poem.author] || 0) + 1;
    }
  });
  
  // 统计宋词作者
  const ciAuthors = {};
  songCi.forEach(ci => {
    if (ci.author) {
      ciAuthors[ci.author] = (ciAuthors[ci.author] || 0) + 1;
    }
  });
  
  // 统计宋词词牌
  const ciPaiStats = {};
  songCi.forEach(ci => {
    if (ci.rhythmic) {
      ciPaiStats[ci.rhythmic] = (ciPaiStats[ci.rhythmic] || 0) + 1;
    }
  });
  
  // 获取数据目录信息
  const possiblePaths = [
    path.join(__dirname, 'data'),
    path.join(__dirname, '..', 'data'),
    path.join(process.env.HOME || '', 'share/chinese-poetry-api/data'),
    path.join('/home', process.env.USER || 'lgy', 'share/chinese-poetry-api/data'),
  ];
  
  let dataDirectoryPath = null;
  let totalFiles = 0;
  let totalSize = '未知';
  let lastUpdateTime = null;
  
  for (const testPath of possiblePaths) {
    if (fs.existsSync(testPath)) {
      dataDirectoryPath = testPath;
      
      try {
        // 统计文件数量
        const files = require('child_process').execSync(`find "${testPath}" -name "*.json" 2>/dev/null | wc -l`, { encoding: 'utf8' }).trim();
        totalFiles = parseInt(files) || 0;
        
        // 获取目录大小
        const sizeOutput = require('child_process').execSync(`du -sh "${testPath}" 2>/dev/null | cut -f1`, { encoding: 'utf8' }).trim();
        totalSize = sizeOutput || '未知';
        
        // 读取索引文件获取更新时间
        const indexPath = path.join(testPath, 'data_index.json');
        if (fs.existsSync(indexPath)) {
          const indexContent = JSON.parse(fs.readFileSync(indexPath, 'utf8'));
          lastUpdateTime = indexContent.update_time;
        }
      } catch (error) {
        console.warn('获取数据目录统计失败:', error.message);
      }
      
      break;
    }
  }
  
  // 统计动态读取类型的作品数
  function countInDir(dirName) {
    const dir = path.join(dataDirectoryPath || path.join(__dirname, 'data'), dirName);
    if (!fs.existsSync(dir)) return { total_poems: 0, total_authors: 0 };
    const files = getAllJsonFiles(dir);
    let poems = 0, authors = new Set();
    for (const f of files) {
      try {
        const data = JSON.parse(fs.readFileSync(f, 'utf8'));
        const arr = Array.isArray(data) ? data : [data];
        poems += arr.length;
        arr.forEach(p => { if (p.author) authors.add(p.author); });
      } catch(e) {}
    }
    return { total_poems: poems, total_authors: authors.size };
  }
  
  const yuanquStats = countInDir('元曲');
  const nalanStats = countInDir('纳兰性德');
  const caocaoStats = countInDir('曹操诗集');
  const wudaiStats = countInDir('五代诗词');
  const youmengyingStats = countInDir('幽梦影');
  
  const shijingStats = { total_poems: shijing.length, total_authors: Object.keys(shijingAuthorIndex).length };
  const lunyuStats = { total_poems: lunyu.length, total_authors: Object.keys(lunyuAuthorIndex).length };
  const chuciStats = { total_poems: chuci.length, total_authors: Object.keys(chuciAuthorIndex).length };
  
  const allTotalPoems = tangPoems.length + songCi.length + songShi.length +
    shijing.length + lunyu.length + chuci.length +
    yuanquStats.total_poems + nalanStats.total_poems + caocaoStats.total_poems +
    wudaiStats.total_poems + youmengyingStats.total_poems;
  
  const allTotalAuthors = Object.keys(tangAuthors).length + Object.keys(ciAuthors).length + 
    Object.keys(songShiAuthorIndex).length +
    Object.keys(shijingAuthorIndex).length + Object.keys(lunyuAuthorIndex).length +
    Object.keys(chuciAuthorIndex).length +
    yuanquStats.total_authors + nalanStats.total_authors + caocaoStats.total_authors +
    wudaiStats.total_authors + youmengyingStats.total_authors;
  
  res.json(successResponse({
    summary: {
      total_poems: allTotalPoems,
      total_authors: allTotalAuthors,
      data_loaded: true
    },
    tangshi: { count: tangPoems.length, total_poems: tangPoems.length, total_authors: Object.keys(tangAuthors).length },
    songci: { count: songCi.length, total_poems: songCi.length, total_authors: Object.keys(ciAuthors).length },
    songshi: { count: songShi.length, total_poems: songShi.length, total_authors: Object.keys(songShiAuthorIndex).length },
    shijing: shijingStats,
    lunyu: lunyuStats,
    chuci: chuciStats,
    yuanqu: yuanquStats,
    nalan: nalanStats,
    caocao: caocaoStats,
    wudai: wudaiStats,
    youmengying: youmengyingStats,
    data_info: {
      data_directory: dataDirectoryPath,
      total_files: totalFiles,
      total_size: totalSize,
      last_update: lastUpdateTime
    }
  }, '数据统计信息'));
});

// 热门作者统计
app.get('/stats/authors', (req, res) => {
  const limit = Math.min(50, parseInt(req.query.limit) || 20);
  const type = req.query.type; // 支持按类型筛选
  
  // type 到数据目录的映射表（仅用于动态读取的新类型，tangshi/songci/songshi 使用内存索引）
  const typeToDirMap = {
    'yuanqu': '元曲',
    'nalan': '纳兰性德',
    'caocao': '曹操诗集',
    'wudai': '五代诗词',
    'youmengying': '幽梦影',
    'shuimo': '水墨唐诗',
    'yuding': '御定全唐詩',
    'shijing': '诗经',
    'lunyu': '论语',
    'chuci': '楚辞',
    'mengxue': '蒙学',
    'sishuwujing': '四书五经'
  };
  
  // 查找数据目录
  let dataPath = null;
  const possiblePaths = [
    path.join(__dirname, 'data'),
    path.join(__dirname, '..', 'data'),
    path.join(process.env.HOME || '', 'share/chinese-poetry-api/data'),
    path.join('/home', process.env.USER || 'lgy', 'share/chinese-poetry-api/data')
  ];
  
  for (const testPath of possiblePaths) {
    if (fs.existsSync(testPath)) {
      dataPath = testPath;
      break;
    }
  }
  
  if (!dataPath) {
    return res.status(500).json(errorResponse('数据目录不存在', 500));
  }
  
  let allAuthors = {};
  
  if (type && typeToDirMap[type]) {
    // 已在内存中有完整数据的类型，直接用内存索引（含 author fallback 处理）
    if (type === 'youmengying' && youmengying.length > 0) {
      youmengying.forEach(item => {
        const author = item.author || 'youmengying';
        if (!allAuthors[author]) allAuthors[author] = 0;
        allAuthors[author]++;
      });
    } else if (type === 'chuci' && chuci.length > 0) {
      chuci.forEach(item => {
        const author = item.author || 'chuci';
        if (!allAuthors[author]) allAuthors[author] = 0;
        allAuthors[author]++;
      });
    } else {
      // 动态读取指定类型的数据
      const dirName = typeToDirMap[type];
      const typeDir = path.join(dataPath, dirName);
      
      if (fs.existsSync(typeDir)) {
        const files = getAllJsonFiles(typeDir).sort();
        
        for (const filePath of files) {
          try {
            const rawData = JSON.parse(fs.readFileSync(filePath, 'utf8'));
            
            // 统一转为数组处理
            let poems = [];
            if (Array.isArray(rawData)) {
              poems = rawData;
            } else if (typeof rawData === 'object' && rawData !== null) {
              // dict 格式的数据，包装成单元素数组
              poems = [rawData];
            }
            
            // 检查是否有 author 字段
            const hasAuthorField = poems.length > 0 && poems[0].author !== undefined;
            
            if (hasAuthorField) {
              poems.forEach(poem => {
                if (poem.author) {
                  if (!allAuthors[poem.author]) allAuthors[poem.author] = 0;
                  allAuthors[poem.author]++;
                }
              });
            } else {
              // 没有 author 字段，用文件名作为作者名
              const authorName = path.basename(filePath, '.json');
              if (!allAuthors[authorName]) allAuthors[authorName] = 0;
              allAuthors[authorName] += poems.length;
            }
          } catch (error) {
            console.error(`   ✌ ${file}: ${error.message}`);
          }
        }
      }
    }
  } else if (type === 'tangshi') {
    // 只查询唐诗作者
    Object.entries(tangAuthorIndex).forEach(([author, poems]) => {
      allAuthors[author] = poems.length;
    });
  } else if (type === 'songci') {
    // 只查询宋词作者
    Object.entries(ciAuthorIndex).forEach(([author, poems]) => {
      allAuthors[author] = poems.length;
    });
  } else if (type === 'songshi') {
    // 只查询宋诗作者
    Object.entries(songShiAuthorIndex).forEach(([author, poems]) => {
      allAuthors[author] = poems.length;
    });
  } else {
    // 合并所有作者（默认行为）
    Object.entries(tangAuthorIndex).forEach(([author, poems]) => {
      allAuthors[author] = (allAuthors[author] || 0) + poems.length;
    });
    
    // 宋词作者
    Object.entries(ciAuthorIndex).forEach(([author, poems]) => {
      allAuthors[author] = (allAuthors[author] || 0) + poems.length;
    });
    
    // 宋诗作者
    Object.entries(songShiAuthorIndex).forEach(([author, poems]) => {
      allAuthors[author] = (allAuthors[author] || 0) + poems.length;
    });
  }
  
  const topAuthors = Object.entries(allAuthors)
    .sort((a, b) => b[1] - a[1])
    .slice(0, limit)
    .map(([author, count], index) => ({
      rank: index + 1,
      author,
      count,
      types: []
    }));
  
  // 添加类型信息
  topAuthors.forEach(item => {
    item.types = [];
    if (tangAuthorIndex[item.author]) item.types.push('唐诗');
    if (ciAuthorIndex[item.author]) item.types.push('宋词');
    if (songShiAuthorIndex[item.author]) item.types.push('宋诗');
    
    // 添加name字段以保持兼容性
    item.name = item.author;
  });
  
  res.json(successResponse({
    limit,
    total_authors: Object.keys(allAuthors).length,
    authors: topAuthors
  }, `前${limit}位热门作者统计`));
});

// 高频词统计
app.get('/stats/words', (req, res) => {
  const limit = Math.min(200, parseInt(req.query.limit) || 50);
  const sampleSize = Math.min(5000, tangPoems.length);
  
  // 从唐诗中采样统计
  const sample = tangPoems.slice(0, sampleSize);
  const wordCount = {};
  
  sample.forEach(poem => {
    if (poem.paragraphs) {
      poem.paragraphs.forEach(line => {
        // 简单分词：按字统计
        for (let char of line) {
          if (char.trim() && /[\u4e00-\u9fa5]/.test(char)) {
            wordCount[char] = (wordCount[char] || 0) + 1;
          }
        }
      });
    }
  });
  
  const topWords = Object.entries(wordCount)
    .sort((a, b) => b[1] - a[1])
    .slice(0, limit)
    .map(([word, count], index) => ({
      rank: index + 1,
      word,
      count,
      frequency: (count / sampleSize).toFixed(6)
    }));
  
  res.json(successResponse({
    sample_size: sample.length,
    total_unique_words: Object.keys(wordCount).length,
    top_words: topWords,
    analysis: {
      most_common: topWords[0]?.word || '',
      total_occurrences: Object.values(wordCount).reduce((a, b) => a + b, 0)
    }
  }, `唐诗高频词统计（基于${sample.length}首样本）`));
});

// ==================== 实用功能接口 ====================
// 每日推荐
app.get('/daily', (req, res) => {
  const today = new Date();
  const dayOfYear = Math.floor((today - new Date(today.getFullYear(), 0, 0)) / 1000 / 60 / 60 / 24);
  
  // 使用日期作为随机种子
  const seed = dayOfYear;
  
  const types = [
    { data: tangPoems, name: 'tangshi', label: '唐诗' },
    { data: songCi, name: 'songci', label: '宋词' },
    { data: songShi, name: 'songshi', label: '宋诗' },
    { data: shijing, name: 'shijing', label: '诗经' }
  ].filter(t => t.data.length > 0);
  
  const typeIndex = seed % types.length;
  const selectedType = types[typeIndex];
  const poemIndex = (seed * 13) % selectedType.data.length;
  
  const poem = selectedType.data[poemIndex];
  
  res.json(successResponse({
    date: today.toISOString().split('T')[0],
    chinese_date: `${today.getFullYear()}年${today.getMonth() + 1}月${today.getDate()}日`,
    day_of_year: dayOfYear,
    type: selectedType.name,
    type_label: selectedType.label,
    recommendation: poem,
    message: `今日${selectedType.label}推荐`
  }, `今日${selectedType.label}推荐`));
});

// 按ID获取诗词
app.get('/poem/:id', (req, res) => {
  const id = req.params.id;
  
  // 在所有数据中查找
  const allData = [
    ...tangPoems.map(p => ({ ...p, _type: 'tangshi', _source: '唐诗' })),
    ...songCi.map(p => ({ ...p, _type: 'songci', _source: '宋词' })),
    ...songShi.map(p => ({ ...p, _type: 'songshi', _source: '宋诗' })),
    ...shijing.map(p => ({ ...p, _type: 'shijing', _source: '诗经' }))
  ];
  
  const poem = allData.find(p => p.id === id);
  
  if (poem) {
    res.json(successResponse(poem, `找到ID为"${id}"的诗词`));
  } else {
    res.status(404).json(errorResponse(`未找到ID为"${id}"的诗词`, 404));
  }
});

// 经典文集
app.get('/classics/:type', (req, res) => {
  const type = req.params.type;
  let data = [];
  let label = '';
  
  switch (type) {
    case 'shijing':
      data = shijing;
      label = '诗经';
      break;
    case 'lunyu':
      data = lunyu;
      label = '论语';
      break;
    case 'chuci':
      data = chuci;
      label = '楚辞';
      break;
    case 'mengxue':
      data = mengxue;
      label = '蒙学';
      break;
    default:
      if (sishuwujing[type]) {
        data = sishuwujing[type];
        label = type;
      } else {
        return res.status(404).json(errorResponse(`未找到文集类型"${type}"`, 404));
      }
  }
  
  const page = Math.max(1, parseInt(req.query.page) || 1);
  const limit = Math.min(100, Math.max(1, parseInt(req.query.limit) || 20));
  const start = (page - 1) * limit;
  const end = start + limit;
  
  res.json(successResponse({
    type,
    label,
    page,
    limit,
    total: data.length,
    totalPages: Math.ceil(data.length / limit),
    items: data.slice(start, end)
  }, `获取${label}文集`));
});

// ==================== 备份与恢复管理 API ====================
const { execSync, spawn } = require('child_process');

// 备份根目录
function getBackupDir() {
  return process.env.BACKUP_DIR || path.join(require('os').homedir(), 'chinese-poetry-api-backups');
}

// POST /admin/backup — 触发备份
app.post('/admin/backup', (req, res) => {
  try {
    const { type = 'data' } = req.body; // 'data' | 'full' | 'incremental'
    const backupDir = getBackupDir();
    const scriptPath = path.join(__dirname, 'backup.sh');

    if (!fs.existsSync(scriptPath)) {
      return res.status(500).json(errorResponse('备份脚本不存在: backup.sh', 500));
    }

    let args = [];
    switch (type) {
      case 'full': args = ['--full']; break;
      case 'incremental': args = ['--incremental']; break;
      default: args = ['--data-only']; break;
    }

    // 同步执行备份（数据备份通常很快）
    const result = execSync(`bash "${scriptPath}" ${args.join(' ')} 2>&1`, {
      cwd: __dirname,
      timeout: 300000, // 5分钟超时
      env: { ...process.env, BACKUP_DIR: backupDir }
    });

    const output = result.toString();
    // 提取备份路径
    const pathMatch = output.match(/backup_\d{8}_\d{6}/);
    const backupName = pathMatch ? pathMatch[0] : null;

    res.json(successResponse({
      type,
      backupDir,
      backupName,
      output: output.slice(-500) // 只返回最后500字符
    }, '备份完成'));
  } catch (err) {
    console.error('备份失败:', err.message);
    res.status(500).json(errorResponse('备份失败: ' + err.message, 500));
  }
});

// GET /admin/backups — 列出所有备份
app.get('/admin/backups', (req, res) => {
  try {
    const backupDir = getBackupDir();
    const backups = [];

    if (fs.existsSync(backupDir)) {
      const entries = fs.readdirSync(backupDir)
        .filter(name => name.startsWith('backup_'))
        .sort()
        .reverse();

      for (const name of entries) {
        const fullPath = path.join(backupDir, name);
        const stat = fs.statSync(fullPath);
        if (!stat.isDirectory()) continue;

        const backup = {
          name,
          time: stat.mtime.toISOString(),
          size: 0,
          type: 'unknown',
          jsonCount: 0
        };

        // 读取备份信息
        const infoPath = path.join(fullPath, 'backup_info.json');
        if (fs.existsSync(infoPath)) {
          try {
            const info = JSON.parse(fs.readFileSync(infoPath, 'utf8'));
            backup.type = info.type || 'unknown';
            backup.jsonCount = info.json_files || 0;
          } catch (e) { /* ignore */ }
        }

        // 计算大小
        if (fs.existsSync(fullPath)) {
          try {
            const sizeOutput = execSync(`du -sb "${fullPath}" 2>/dev/null || echo 0`, { timeout: 5000 });
            backup.size = parseInt(sizeOutput.toString()) || 0;
          } catch (e) { /* ignore */ }
        }

        // 检查完整性
        backup.valid = fs.existsSync(path.join(fullPath, 'data.tar.gz')) ||
                       fs.existsSync(path.join(fullPath, 'project.tar.gz'));

        // 格式化大小
        if (backup.size > 1073741824) {
          backup.sizeFormatted = (backup.size / 1073741824).toFixed(2) + ' GB';
        } else if (backup.size > 1048576) {
          backup.sizeFormatted = (backup.size / 1048576).toFixed(2) + ' MB';
        } else {
          backup.sizeFormatted = (backup.size / 1024).toFixed(2) + ' KB';
        }

        backups.push(backup);
      }
    }

    res.json(successResponse({
      backupDir,
      total: backups.length,
      backups
    }, `找到 ${backups.length} 个备份`));
  } catch (err) {
    console.error('列出备份失败:', err.message);
    res.status(500).json(errorResponse('列出备份失败: ' + err.message, 500));
  }
});

// POST /admin/restore — 恢复备份
app.post('/admin/restore', (req, res) => {
  try {
    const { backupName } = req.body;
    if (!backupName) {
      return res.status(400).json(errorResponse('请指定 backupName', 400));
    }

    const backupDir = getBackupDir();
    const backupPath = path.join(backupDir, backupName);

    if (!fs.existsSync(backupPath)) {
      return res.status(404).json(errorResponse(`备份不存在: ${backupName}`, 404));
    }

    const scriptPath = path.join(__dirname, 'restore.sh');
    if (!fs.existsSync(scriptPath)) {
      return res.status(500).json(errorResponse('恢复脚本不存在', 500));
    }

    // 恢复操作可能较长，异步执行
    res.json(successResponse({
      backupName,
      status: 'started',
      message: '恢复任务已启动，请在服务器终端查看进度'
    }, '恢复任务已启动'));

    // 异步执行恢复
    const child = spawn('bash', [scriptPath, '--auto'], {
      cwd: __dirname,
      env: { ...process.env, BACKUP_DIR: backupDir },
      detached: true,
      stdio: 'ignore'
    });
    child.unref();

  } catch (err) {
    console.error('恢复失败:', err.message);
    res.status(500).json(errorResponse('恢复失败: ' + err.message, 500));
  }
});

// GET /admin/status — 系统状态
app.get('/admin/status', (req, res) => {
  try {
    const backupDir = getBackupDir();
    const dataPath = path.join(__dirname, 'data');

    // 数据统计
    let jsonCount = 0;
    let dataSize = '0';
    if (fs.existsSync(dataPath)) {
      jsonCount = getAllJsonFiles(dataPath).length;
      try {
        const sizeOutput = execSync(`du -sh "${dataPath}" 2>/dev/null | cut -f1 || echo "0"`, { timeout: 5000 });
        dataSize = sizeOutput.toString().trim();
      } catch (e) { /* ignore */ }
    }

    // 备份统计
    let backupCount = 0;
    let lastBackup = null;
    if (fs.existsSync(backupDir)) {
      const backups = fs.readdirSync(backupDir)
        .filter(name => name.startsWith('backup_'))
        .sort();
      backupCount = backups.length;
      if (backupCount > 0) {
        const latest = backups[backups.length - 1];
        lastBackup = fs.statSync(path.join(backupDir, latest)).mtime.toISOString();
      }
    }

    // 磁盘空间
    let diskFree = '未知';
    try {
      diskFree = execSync(`df -h "${backupDir}" 2>/dev/null | tail -1 | awk '{print $4}' || echo "未知"`, { timeout: 3000 })
        .toString().trim();
    } catch (e) { /* ignore */ }

    // 系统信息
    const os = require('os');
    const uptime = Math.floor(process.uptime());
    const uptimeStr = uptime > 86400
      ? `${Math.floor(uptime / 86400)}天 ${Math.floor((uptime % 86400) / 3600)}小时`
      : uptime > 3600
        ? `${Math.floor(uptime / 3600)}小时 ${Math.floor((uptime % 3600) / 60)}分钟`
        : `${Math.floor(uptime / 60)}分钟`;

    res.json(successResponse({
      server: {
        uptime: uptimeStr,
        nodeVersion: process.version,
        platform: os.platform(),
        memory: `${(os.totalmem() / 1073741824).toFixed(1)} GB`,
        cpus: os.cpus().length
      },
      data: {
        path: dataPath,
        jsonFiles: jsonCount,
        size: dataSize
      },
      backup: {
        path: backupDir,
        count: backupCount,
        lastBackup,
        diskFree
      }
    }, '系统状态'));
  } catch (err) {
    console.error('获取状态失败:', err.message);
    res.status(500).json(errorResponse('获取状态失败: ' + err.message, 500));
  }
});

// ==================== 错误处理 ====================
// 404处理
app.use((req, res) => {
  res.status(404).json(errorResponse(
    `未找到路径: ${req.method} ${req.url}`,
    404
  ));
});

// 全局错误处理
app.use((err, req, res, next) => {
  console.error('🚨 服务器错误:', {
    error: err.message,
    stack: NODE_ENV === 'development' ? err.stack : undefined,
    url: req.url,
    method: req.method,
    timestamp: new Date().toISOString()
  });
  
  res.status(500).json(errorResponse(
    NODE_ENV === 'development' ? err.message : '服务器内部错误',
    500
  ));
});

// ==================== 启动服务器 ====================
async function startServer() {
  console.log('🚀 启动中文诗词API服务器...');
  console.log(`📦 环境: ${NODE_ENV}`);
  console.log(`🔧 端口: ${PORT}`);
  console.log(`🌐 主机: ${HOST}`);
  
  // 先启动Express服务器，再异步加载数据（解决 Z: 网络盘加载慢导致无法访问的问题）
  const server = app.listen(PORT, HOST, () => {
    const address = server.address();
    const actualHost = address.address === '::' ? 'localhost' : address.address;
    const actualPort = address.port;
    
    console.log('\n' + '='.repeat(60));
    console.log('🚦 中文诗词API服务器已启动（数据加载中...）');
    console.log('='.repeat(60));
    console.log(`🌐 本地访问: http://localhost:${actualPort}`);
    console.log(`🌍 网络访问: http://${actualHost}:${actualPort}`);
    console.log('⏳ 正在后台加载诗词数据，请稍候...');
    console.log('='.repeat(60) + '\n');
    
    // 异步加载数据（不阻塞服务器启动）
    console.log('\n📚 开始加载数据...');
    loadData().then(dataLoaded => {
      if (!dataLoaded) {
        console.error('❌ 数据加载失败，部分API不可用');
        return;
      }
      
      // 构建索引
      buildIndices();
      
      console.log('\n' + '='.repeat(60));
      console.log('🎉 数据加载完成！所有API已就绪');
      console.log('='.repeat(60));
      console.log(`📊 数据统计:`);
      console.log(`   唐诗: ${tangPoems.length.toLocaleString()}, 宋词: ${songCi.length.toLocaleString()}, 宋诗: ${songShi.length.toLocaleString()}, 诗经: ${shijing.length}`);
      console.log(`   搜索李白: http://localhost:${actualPort}/author/all/李白`);
      console.log(`   搜索明月: http://localhost:${actualPort}/search/明月`);
      console.log('='.repeat(60) + '\n');
    }).catch(err => {
      console.error('❌ 数据加载异常:', err.message);
    });
  });
  
  // 优雅关闭
  const shutdown = (signal) => {
    console.log(`\n${signal} 信号接收，正在关闭服务器...`);
    server.close(() => {
      console.log('✅ 服务器已关闭');
      process.exit(0);
    });
    
    // 强制关闭超时
    setTimeout(() => {
      console.error('❌ 强制关闭服务器');
      process.exit(1);
    }, 5000);
  };
  
  process.on('SIGTERM', () => shutdown('SIGTERM'));
  process.on('SIGINT', () => shutdown('SIGINT'));
  process.on('SIGUSR2', () => shutdown('SIGUSR2')); // nodemon重启
  
  // 未捕获异常处理
  process.on('uncaughtException', (error) => {
    console.error('💥 未捕获异常:', error);
    shutdown('UNCAUGHT_EXCEPTION');
  });
  
  process.on('unhandledRejection', (reason, promise) => {
    console.error('💥 未处理的Promise拒绝:', reason);
  });
}

// 启动服务器
if (require.main === module) {
  startServer().catch(error => {
    console.error('💥 启动失败:', error);
    process.exit(1);
  });
}

module.exports = app;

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
  maxAge: NODE_ENV === 'production' ? '1d' : '0',
  setHeaders: (res, filePath) => {
    if (filePath.endsWith('.html')) {
      res.setHeader('Cache-Control', 'public, max-age=0');
    }
  }
}));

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

// 索引数据
let tangAuthorIndex = {};
let ciAuthorIndex = {};
let songShiAuthorIndex = {};
let ciPaiIndex = {};
let shijingChapterIndex = {};

// ==================== 数据加载函数 ====================
async function loadData() {
  console.log('📚 开始加载中文诗词数据库...');
  
  const dataPath = path.join(__dirname, 'node_modules/chinese-poetry/chinese-poetry');
  
  if (!fs.existsSync(dataPath)) {
    console.error('❌ 数据路径不存在:', dataPath);
    console.log('ℹ️  请先运行: npm install chinese-poetry');
    return false;
  }
  
  console.log(`📁 数据目录: ${dataPath}`);
  
  try {
    // 1. 加载唐诗
    console.log('\n1️⃣  加载唐诗...');
    const tangDir = path.join(dataPath, 'json');
    if (fs.existsSync(tangDir)) {
      const files = fs.readdirSync(tangDir)
        .filter(file => file.startsWith('poet.tang.') && file.endsWith('.json'))
        .sort();
      
      console.log(`   找到 ${files.length} 个文件`);
      
      for (const file of files) {
        try {
          const filePath = path.join(tangDir, file);
          const data = JSON.parse(fs.readFileSync(filePath, 'utf8'));
          tangPoems = tangPoems.concat(data);
          console.log(`   ✅ ${file}: ${data.length} 首`);
        } catch (error) {
          console.error(`   ❌ ${file}: ${error.message}`);
        }
      }
    }
    
    // 2. 加载宋词
    console.log('\n2️⃣  加载宋词...');
    const ciDir = path.join(dataPath, 'ci');
    if (fs.existsSync(ciDir)) {
      const files = fs.readdirSync(ciDir)
        .filter(file => file.startsWith('ci.song.') && file.endsWith('.json'))
        .sort();
      
      console.log(`   找到 ${files.length} 个文件`);
      
      for (const file of files) {
        try {
          const filePath = path.join(ciDir, file);
          const data = JSON.parse(fs.readFileSync(filePath, 'utf8'));
          songCi = songCi.concat(data);
          console.log(`   ✅ ${file}: ${data.length} 首`);
        } catch (error) {
          console.error(`   ❌ ${file}: ${error.message}`);
        }
      }
    }
    
    // 3. 加载宋诗
    console.log('\n3️⃣  加载宋诗...');
    const songDir = path.join(dataPath, 'json');
    if (fs.existsSync(songDir)) {
      const files = fs.readdirSync(songDir)
        .filter(file => file.startsWith('poet.song.') && file.endsWith('.json'))
        .sort();
      
      console.log(`   找到 ${files.length} 个文件`);
      
      for (const file of files) {
        try {
          const filePath = path.join(songDir, file);
          const data = JSON.parse(fs.readFileSync(filePath, 'utf8'));
          songShi = songShi.concat(data);
          console.log(`   ✅ ${file}: ${data.length} 首`);
        } catch (error) {
          console.error(`   ❌ ${file}: ${error.message}`);
        }
      }
    }
    
    // 4. 加载古典文集
    console.log('\n4️⃣  加载古典文集...');
    
    // 诗经
    const shijingPath = path.join(dataPath, 'shijing/shijing.json');
    if (fs.existsSync(shijingPath)) {
      shijing = JSON.parse(fs.readFileSync(shijingPath, 'utf8'));
      console.log(`   ✅ 诗经: ${shijing.length} 篇`);
    }
    
    // 论语
    const lunyuPath = path.join(dataPath, 'lunyu/lunyu.json');
    if (fs.existsSync(lunyuPath)) {
      lunyu = JSON.parse(fs.readFileSync(lunyuPath, 'utf8'));
      console.log(`   ✅ 论语: ${lunyu.length} 章`);
    }
    
    // 楚辞
    const chuciPath = path.join(dataPath, 'chuci/chuci.json');
    if (fs.existsSync(chuciPath)) {
      chuci = JSON.parse(fs.readFileSync(chuciPath, 'utf8'));
      console.log(`   ✅ 楚辞: ${chuci.length} 篇`);
    }
    
    // 蒙学
    const mengxuePath = path.join(dataPath, 'mengxue/mengxue.json');
    if (fs.existsSync(mengxuePath)) {
      mengxue = JSON.parse(fs.readFileSync(mengxuePath, 'utf8'));
      console.log(`   ✅ 蒙学: ${mengxue.length} 篇`);
    }
    
    // 四书五经
    const sishuPath = path.join(dataPath, 'sishuwujing');
    if (fs.existsSync(sishuPath)) {
      const files = fs.readdirSync(sishuPath).filter(f => f.endsWith('.json'));
      for (const file of files) {
        const name = file.replace('.json', '');
        const filePath = path.join(sishuPath, file);
        sishuwujing[name] = JSON.parse(fs.readFileSync(filePath, 'utf8'));
        console.log(`   ✅ ${name}: ${sishuwujing[name].length} 篇`);
      }
    }
    
    console.log('\n🎉 数据加载完成！');
    return true;
    
  } catch (error) {
    console.error('❌ 数据加载失败:', error);
    return false;
  }
}

// ==================== 索引构建函数 ====================
function buildIndices() {
  console.log('\n🔧 构建数据索引...');
  
  // 唐诗作者索引
  tangAuthorIndex = {};
  tangPoems.forEach(poem => {
    if (poem.author) {
      if (!tangAuthorIndex[poem.author]) tangAuthorIndex[poem.author] = [];
      tangAuthorIndex[poem.author].push(poem);
    }
  });
  console.log(`   ✅ 唐诗作者索引: ${Object.keys(tangAuthorIndex).length} 位`);
  
  // 宋词作者索引
  ciAuthorIndex = {};
  songCi.forEach(ci => {
    if (ci.author) {
      if (!ciAuthorIndex[ci.author]) ciAuthorIndex[ci.author] = [];
      ciAuthorIndex[ci.author].push(ci);
    }
  });
  console.log(`   ✅ 宋词作者索引: ${Object.keys(ciAuthorIndex).length} 位`);
  
  // 宋诗作者索引
  songShiAuthorIndex = {};
  songShi.forEach(poem => {
    if (poem.author) {
      if (!songShiAuthorIndex[poem.author]) songShiAuthorIndex[poem.author] = [];
      songShiAuthorIndex[poem.author].push(poem);
    }
  });
  console.log(`   ✅ 宋诗作者索引: ${Object.keys(songShiAuthorIndex).length} 位`);
  
  // 宋词词牌索引
  ciPaiIndex = {};
  songCi.forEach(ci => {
    if (ci.rhythmic) {
      if (!ciPaiIndex[ci.rhythmic]) ciPaiIndex[ci.rhythmic] = [];
      ciPaiIndex[ci.rhythmic].push(ci);
    }
  });
  console.log(`   ✅ 宋词词牌索引: ${Object.keys(ciPaiIndex).length} 种`);
  
  // 诗经章节索引
  shijingChapterIndex = {};
  shijing.forEach(item => {
    if (item.chapter) {
      if (!shijingChapterIndex[item.chapter]) shijingChapterIndex[item.chapter] = [];
      shijingChapterIndex[item.chapter].push(item);
    }
  });
  console.log(`   ✅ 诗经章节索引: ${Object.keys(shijingChapterIndex).length} 章`);
  
  console.log('🎯 索引构建完成！');
}

// ==================== 工具函数 ====================
function getRandomItem(arr) {
  return arr.length > 0 ? arr[Math.floor(Math.random() * arr.length)] : null;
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
  
  // 如果是浏览器请求，返回HTML
  if (accept.includes('text/html') && !req.query.json) {
    const htmlPath = path.join(__dirname, 'public/index.html');
    if (fs.existsSync(htmlPath)) {
      return res.sendFile(htmlPath);
    }
  }
  
  // 否则返回JSON
  res.json(successResponse({
    api: {
      name: '中文诗词API',
      version: '2.0.0',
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
    version: '2.0.0',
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

// ==================== 健康检查接口 ====================
app.get('/health', (req, res) => {
  const memory = process.memoryUsage();
  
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
      loaded: tangPoems.length > 0,
      tangshi: tangPoems.length,
      songci: songCi.length,
      songshi: songShi.length,
      shijing: shijing.length,
      total: tangPoems.length + songCi.length + songShi.length + shijing.length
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
      version: '2.0.0',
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
      total_loaded: tangPoems.length + songCi.length + songShi.length + shijing.length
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

// 随机唐诗
app.get('/tangshi/random', (req, res) => {
  const poem = getRandomItem(tangPoems);
  if (!poem) {
    return res.status(404).json(errorResponse('没有可用的唐诗数据', 404));
  }
  res.json(successResponse(formatPoemResponse(poem, 'tangshi'), '随机唐诗获取成功'));
});

// 随机宋词
app.get('/songci/random', (req, res) => {
  const ci = getRandomItem(songCi);
  if (!ci) {
    return res.status(404).json(errorResponse('没有可用的宋词数据', 404));
  }
  res.json(successResponse(formatPoemResponse(ci, 'songci'), '随机宋词获取成功'));
});

// 随机宋诗
app.get('/songshi/random', (req, res) => {
  const poem = getRandomItem(songShi);
  if (!poem) {
    return res.status(404).json(errorResponse('没有可用的宋诗数据', 404));
  }
  res.json(successResponse(formatPoemResponse(poem, 'songshi'), '随机宋诗获取成功'));
});

// 随机诗经
app.get('/shijing/random', (req, res) => {
  const poem = getRandomItem(shijing);
  if (!poem) {
    return res.status(404).json(errorResponse('没有可用的诗经数据', 404));
  }
  res.json(successResponse(formatPoemResponse(poem, 'shijing'), '随机诗经获取成功'));
});

// 随机论语
app.get('/lunyu/random', (req, res) => {
  const poem = getRandomItem(lunyu);
  if (!poem) {
    return res.status(404).json(errorResponse('没有可用的论语数据', 404));
  }
  res.json(successResponse(formatPoemResponse(poem, 'lunyu'), '随机论语获取成功'));
});

// 随机楚辞
app.get('/chuci/random', (req, res) => {
  const poem = getRandomItem(chuci);
  if (!poem) {
    return res.status(404).json(errorResponse('没有可用的楚辞数据', 404));
  }
  res.json(successResponse(formatPoemResponse(poem, 'chuci'), '随机楚辞获取成功'));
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
  
  if (poems.length === 0) {
    return res.status(404).json(errorResponse(`未找到作者"${author}"的唐诗`, 404));
  }
  
  res.json(successResponse({
    author,
    count: poems.length,
    poems: poems.slice(0, 200)
  }, `找到作者"${author}"的${poems.length}首唐诗`));
});

// 宋词作者
app.get('/songci/author/:author', (req, res) => {
  const author = req.params.author;
  const poems = ciAuthorIndex[author] || [];
  
  if (poems.length === 0) {
    return res.status(404).json(errorResponse(`未找到作者"${author}"的宋词`, 404));
  }
  
  res.json(successResponse({
    author,
    count: poems.length,
    poems: poems.slice(0, 200)
  }, `找到作者"${author}"的${poems.length}首宋词`));
});

// 宋诗作者
app.get('/songshi/author/:author', (req, res) => {
  const author = req.params.author;
  const poems = songShiAuthorIndex[author] || [];
  
  if (poems.length === 0) {
    return res.status(404).json(errorResponse(`未找到作者"${author}"的宋诗`, 404));
  }
  
  res.json(successResponse({
    author,
    count: poems.length,
    poems: poems.slice(0, 200)
  }, `找到作者"${author}"的${poems.length}首宋诗`));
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
  const poems = shijingChapterIndex[chapter] || [];
  
  if (poems.length === 0) {
    return res.status(404).json(errorResponse(`未找到诗经章节"${chapter}"`, 404));
  }
  
  res.json(successResponse({
    chapter,
    count: poems.length,
    poems: poems.slice(0, 100)
  }, `找到诗经"${chapter}"章节的${poems.length}篇`));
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

// 唐诗搜索
app.get('/tangshi/search/:keyword', (req, res) => {
  const keyword = req.params.keyword;
  const limit = Math.min(100, parseInt(req.query.limit) || 50);
  const poems = searchInArray(tangPoems, keyword, { limit });
  
  res.json(successResponse({
    keyword,
    count: poems.length,
    poems
  }, `在唐诗中搜索"${keyword}"找到${poems.length}个结果`));
});

// 宋词搜索
app.get('/songci/search/:keyword', (req, res) => {
  const keyword = req.params.keyword;
  const limit = Math.min(100, parseInt(req.query.limit) || 50);
  const poems = searchInArray(songCi, keyword, { limit });
  
  res.json(successResponse({
    keyword,
    count: poems.length,
    poems
  }, `在宋词中搜索"${keyword}"找到${poems.length}个结果`));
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
    if (author && (!item.author || !item.author.includes(author))) {
      return false;
    }
    
    // 标题过滤
    if (title && (!item.title || !item.title.includes(title))) {
      return false;
    }
    
    // 关键词搜索
    if (q) {
      const text = [
        item.title || '',
        item.author || '',
        ...(item.paragraphs || [])
      ].join(' ').toLowerCase();
      
      if (!text.includes(q.toLowerCase())) {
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
    query: { q, author, title, dynasty, type },
    source: sourceType,
    count: results.length,
    page: pageNum,
    limit: limitNum,
    totalPages: Math.ceil(results.length / limitNum),
    results: paginatedResults
  }, `高级搜索找到${results.length}个结果`));
});

// ==================== 批量获取接口 ====================
app.get('/batch/tangshi', (req, res) => {
  const page = Math.max(1, parseInt(req.query.page) || 1);
  const limit = Math.min(100, Math.max(1, parseInt(req.query.limit) || 20));
  const start = (page - 1) * limit;
  const end = start + limit;
  
  res.json(successResponse({
    type: 'tangshi',
    page,
    limit,
    total: tangPoems.length,
    totalPages: Math.ceil(tangPoems.length / limit),
    poems: tangPoems.slice(start, end)
  }, `获取第${page}页唐诗，每页${limit}首`));
});

app.get('/batch/songci', (req, res) => {
  const page = Math.max(1, parseInt(req.query.page) || 1);
  const limit = Math.min(100, Math.max(1, parseInt(req.query.limit) || 20));
  const start = (page - 1) * limit;
  const end = start + limit;
  
  res.json(successResponse({
    type: 'songci',
    page,
    limit,
    total: songCi.length,
    totalPages: Math.ceil(songCi.length / limit),
    poems: songCi.slice(start, end)
  }, `获取第${page}页宋词，每页${limit}首`));
});

app.get('/batch/songshi', (req, res) => {
  const page = Math.max(1, parseInt(req.query.page) || 1);
  const limit = Math.min(100, Math.max(1, parseInt(req.query.limit) || 20));
  const start = (page - 1) * limit;
  const end = start + limit;
  
  res.json(successResponse({
    type: 'songshi',
    page,
    limit,
    total: songShi.length,
    totalPages: Math.ceil(songShi.length / limit),
    poems: songShi.slice(start, end)
  }, `获取第${page}页宋诗，每页${limit}首`));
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
  
  res.json(successResponse({
    summary: {
      total_poems: tangPoems.length + songCi.length + songShi.length + 
                   shijing.length + lunyu.length + chuci.length,
      total_authors: Object.keys(tangAuthors).length + 
                     Object.keys(ciAuthors).length + 
                     Object.keys(songShiAuthorIndex).length,
      data_loaded: true
    },
    tangshi: {
      count: tangPoems.length,
      author_count: Object.keys(tangAuthors).length,
      top_authors: Object.entries(tangAuthors)
        .sort((a, b) => b[1] - a[1])
        .slice(0, 15)
        .map(([author, count]) => ({ 
          author, 
          count,
          percentage: ((count / tangPoems.length) * 100).toFixed(1) + '%'
        }))
    },
    songci: {
      count: songCi.length,
      author_count: Object.keys(ciAuthors).length,
      cipai_count: Object.keys(ciPaiStats).length,
      top_authors: Object.entries(ciAuthors)
        .sort((a, b) => b[1] - a[1])
        .slice(0, 15)
        .map(([author, count]) => ({ 
          author, 
          count,
          percentage: ((count / songCi.length) * 100).toFixed(1) + '%'
        })),
      top_cipai: Object.entries(ciPaiStats)
        .sort((a, b) => b[1] - a[1])
        .slice(0, 10)
        .map(([cipai, count]) => ({ cipai, count }))
    },
    songshi: {
      count: songShi.length,
      author_count: Object.keys(songShiAuthorIndex).length,
      top_authors: Object.entries(songShiAuthorIndex)
        .map(([author, poems]) => ({ author, count: poems.length }))
        .sort((a, b) => b.count - a.count)
        .slice(0, 10)
    },
    classics: {
      shijing: { count: shijing.length, chapters: Object.keys(shijingChapterIndex).length },
      lunyu: { count: lunyu.length },
      chuci: { count: chuci.length },
      mengxue: { count: mengxue.length },
      sishuwujing: Object.keys(sishuwujing).reduce((acc, key) => {
        acc[key] = sishuwujing[key].length;
        return acc;
      }, {})
    }
  }, '数据统计信息'));
});

// 热门作者统计
app.get('/stats/authors', (req, res) => {
  const limit = Math.min(50, parseInt(req.query.limit) || 20);
  
  // 合并所有作者
  const allAuthors = {};
  
  // 唐诗作者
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
    if (tangAuthorIndex[item.author]) item.types.push('唐诗');
    if (ciAuthorIndex[item.author]) item.types.push('宋词');
    if (songShiAuthorIndex[item.author]) item.types.push('宋诗');
  });
  
  res.json(successResponse({
    limit,
    total_authors: Object.keys(allAuthors).length,
    top_authors: topAuthors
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
  
  // 加载数据
  console.log('\n📚 开始加载数据...');
  const dataLoaded = await loadData();
  
  if (!dataLoaded) {
    console.error('❌ 数据加载失败，服务器无法启动');
    process.exit(1);
  }
  
  // 构建索引
  buildIndices();
  
  // 启动Express服务器
  const server = app.listen(PORT, HOST, () => {
    const address = server.address();
    const actualHost = address.address === '::' ? 'localhost' : address.address;
    const actualPort = address.port;
    
    console.log('\n' + '='.repeat(60));
    console.log('🎉 中文诗词API服务器启动成功！');
    console.log('='.repeat(60));
    console.log(`🌐 本地访问: http://localhost:${actualPort}`);
    console.log(`🌍 网络访问: http://${actualHost}:${actualPort}`);
    console.log('📊 数据统计:');
    console.log(`   唐诗: ${tangPoems.length.toLocaleString()} 首`);
    console.log(`   宋词: ${songCi.length.toLocaleString()} 首`);
    console.log(`   宋诗: ${songShi.length.toLocaleString()} 首`);
    console.log(`   诗经: ${shijing.length} 篇`);
    console.log(`   总计: ${(tangPoems.length + songCi.length + songShi.length + shijing.length).toLocaleString()} 篇`);
    console.log('📖 接口文档:');
    console.log(`   API文档: http://localhost:${actualPort}/docs`);
    console.log(`   使用示例: http://localhost:${actualPort}/examples`);
    console.log(`   健康检查: http://localhost:${actualPort}/health`);
    console.log('⚡ 快速测试:');
    console.log(`   随机唐诗: http://localhost:${actualPort}/tangshi/random`);
    console.log(`   搜索李白: http://localhost:${actualPort}/author/all/李白`);
    console.log(`   搜索明月: http://localhost:${actualPort}/search/明月`);
    console.log('='.repeat(60));
    console.log(`⏰ 启动时间: ${new Date().toLocaleString()}`);
    console.log('='.repeat(60) + '\n');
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

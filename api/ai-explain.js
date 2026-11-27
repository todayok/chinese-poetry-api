/**
 * AI 解诗接口
 * 一次调用同时生成「白话译文 / 赏析 / 字词注释」，结果落盘缓存。
 *
 * 通道：
 *  1. 零配置：Pollinations 匿名通道（无需注册，每 IP 约 45 秒一次，服务端串行排队）
 *  2. 自定义：任意 OpenAI 兼容接口（如智谱 GLM-4-Flash 永久免费），前端传入 key
 *     也可用服务端环境变量 AI_API_KEY / AI_BASE_URL / AI_MODEL 配置
 */
const express = require('express');
const https = require('https');
const http = require('http');
const crypto = require('crypto');
const fs = require('fs');
const path = require('path');

const router = express.Router();

const CACHE_DIR = path.join(__dirname, '..', '.cache');
const CACHE_FILE = path.join(CACHE_DIR, 'ai-explain.json');
const CACHE_MAX = 500;
const KEYLESS_URL = 'https://text.pollinations.ai/openai';
const KEYLESS_MODEL = 'openai';
const KEYLESS_INTERVAL = 46000; // Pollinations 限制约 45 秒/次，留 1 秒余量
const PROMPT_VERSION = 'v1';

const SYSTEM_PROMPT = [
  '你是中国古典诗词研究者，擅长把古诗讲给现代人听。',
  '只输出一个 JSON 对象，不要 markdown 代码块，不要任何前后缀说明。',
  '字段固定为 translation / appreciation / notes，全部使用简体中文。',
  'translation：逐句意译，通顺优美，保留原意与韵味，120 字以内。',
  'appreciation：点明情感、手法与意境，140 字以内。',
  'notes：重点字词或典故注释，80 字以内。'
].join('');

const EXPAND_SYSTEM_PROMPT = [
  '你是中国古典诗词检索助手。用户会给出一个想法、意象、笔名或词句。',
  '请把它拆解成适合在古典诗词全文中检索的关键词。',
  '要求：输出 3-8 个检索词，包含原词及其常见同义、近义、意象相关词；',
  '每个词为 2-6 个汉字，必须是诗词中真实可能出现的字词；按重要性排序。',
  '只输出一个 JSON 对象，不要 markdown 代码块，不要任何前后缀说明。',
  '格式：{"words":["词1","词2"],"intent":"一句话说明想找什么，20字以内"}'
].join('');

// ---------- 缓存 ----------
let cache = new Map();
try {
  if (fs.existsSync(CACHE_FILE)) {
    const raw = JSON.parse(fs.readFileSync(CACHE_FILE, 'utf8'));
    if (raw && typeof raw === 'object') cache = new Map(Object.entries(raw));
  }
} catch (e) {
  console.warn('[ai] 缓存读取失败，将重新生成:', e.message);
}

function saveCache() {
  try {
    fs.mkdirSync(CACHE_DIR, { recursive: true });
    // 超出上限时淘汰最早写入的条目
    while (cache.size > CACHE_MAX) cache.delete(cache.keys().next().value);
    const tmp = CACHE_FILE + '.tmp';
    fs.writeFileSync(tmp, JSON.stringify(Object.fromEntries(cache)), 'utf8');
    fs.renameSync(tmp, CACHE_FILE);
  } catch (e) {
    console.warn('[ai] 缓存写入失败:', e.message);
  }
}

function cacheKey(poem) {
  const raw = JSON.stringify([PROMPT_VERSION, poem.title || '', poem.author || '', poem._type || '', poem.paragraphs || [], poem.comments || []]);
  return crypto.createHash('sha256').update(raw).digest('hex').slice(0, 32);
}

// ---------- HTTP 请求（不依赖 Node 18+ 的 fetch） ----------
function postJSON(url, payload, { apiKey, timeout = 60000 } = {}) {
  return new Promise((resolve, reject) => {
    let target;
    try { target = new URL(url); } catch (e) { return reject(new Error('接口地址格式不正确')); }
    if (!['http:', 'https:'].includes(target.protocol)) return reject(new Error('接口地址仅支持 http / https'));
    const mod = target.protocol === 'https:' ? https : http;
    const body = Buffer.from(JSON.stringify(payload), 'utf8');
    const headers = {
      'Content-Type': 'application/json',
      'Content-Length': body.length,
      'Accept': 'application/json, text/plain, */*',
      'User-Agent': 'chinese-poetry-ai/1.0'
    };
    if (apiKey) headers.Authorization = `Bearer ${apiKey}`;
    const req = mod.request({
      hostname: target.hostname,
      port: target.port || (target.protocol === 'https:' ? 443 : 80),
      path: target.pathname + target.search,
      method: 'POST',
      headers
    }, res => {
      const chunks = [];
      res.on('data', c => chunks.push(c));
      res.on('end', () => resolve({
        status: res.statusCode || 0,
        text: Buffer.concat(chunks).toString('utf8'),
        headers: res.headers || {}
      }));
    });
    req.setTimeout(timeout, () => req.destroy(new Error('AI 服务响应超时')));
    req.on('error', reject);
    req.write(body);
    req.end();
  });
}

// ---------- Pollinations 匿名通道串行队列 ----------
let lastKeylessCall = 0;
let queue = Promise.resolve();
function withKeylessSlot(fn) {
  const task = queue.then(async () => {
    const wait = KEYLESS_INTERVAL - (Date.now() - lastKeylessCall);
    if (wait > 0) await new Promise(r => setTimeout(r, wait));
    lastKeylessCall = Date.now();
    return fn();
  });
  queue = task.catch(() => {}); // 单个请求失败不阻塞后续排队
  return task;
}

// ---------- 工具 ----------
function pick(obj, key, max = 200) {
  const v = obj && obj[key];
  return typeof v === 'string' ? v.slice(0, max) : '';
}

// 递归展平嵌套正文：如《声律启蒙》的 content 是「卷 → 章节 → 段落」对象数组
function flattenText(v, out, depth) {
  if (!Array.isArray(out) || out.length >= 300 || depth > 8) return out;
  if (typeof v === 'string') {
    const t = v.trim();
    if (t) out.push(t);
    return out;
  }
  if (Array.isArray(v)) {
    for (const x of v) flattenText(x, out, depth + 1);
    return out;
  }
  if (v && typeof v === 'object') {
    const head = v.chapter || v.title;
    const hasBody = Array.isArray(v.paragraphs) || Array.isArray(v.content) || typeof v.content === 'string';
    if (typeof head === 'string' && head.trim() && hasBody) out.push('【' + head.trim() + '】');
    if (Array.isArray(v.paragraphs)) flattenText(v.paragraphs, out, depth + 1);
    if (v.content != null) flattenText(v.content, out, depth + 1);
    const skip = new Set(['title','chapter','paragraphs','content','author','abstract','comment','comments','tags','rhythmic','cipai','_type','_label','_saved']);
    Object.keys(v).forEach(k => { if (!skip.has(k)) flattenText(v[k], out, depth + 1); });
  }
  return out;
}

function normalizePoem(body) {
  const p = body && body.poem;
  if (!p || typeof p !== 'object') return null;

  // 诗词用 paragraphs；幽梦影/蒙学等笔记体用 content/text/quote 等字段
  const raw = (Array.isArray(p.paragraphs) && p.paragraphs.length)
    ? p.paragraphs
    : (p.paragraphs || p.content || p.text || p.body || p.quote || p.lines || p.chapter || p.commentary);
  let paragraphs = raw == null ? [] : flattenText(raw, [], 0);
  paragraphs = paragraphs.filter(x => typeof x === 'string' && x.trim()).slice(0, 100).map(x => x.trim().slice(0, 300));

  // 幽梦影带历代评注，作为解读参考
  let comments = [];
  if (Array.isArray(p.comment)) comments = p.comment;
  else if (Array.isArray(p.comments)) comments = p.comments;
  comments = comments.filter(x => typeof x === 'string' && x.trim()).slice(0, 3).map(x => x.trim().slice(0, 200));

  if (!paragraphs.length) return null;
  const first = paragraphs[0];
  const poem = {
    title: pick(p, 'title') || pick(p, 'name') || (first ? first.slice(0, 14) + (first.length > 14 ? '…' : '') : ''),
    author: pick(p, 'author', 100),
    _type: pick(p, '_type', 50),
    paragraphs,
    comments
  };
  return poem;
}

function buildUserPrompt(poem) {
  const lines = [
    `标题：《${poem.title || '无题'}》`,
    `作者：${poem.author || '佚名'}`,
    `类别：${poem._type || '诗词'}`,
    '原文：',
    poem.paragraphs.join('\n')
  ];
  if (poem.comments && poem.comments.length) {
    lines.push('历代评注（供参考，不必照抄）：', poem.comments.join('\n'));
  }
  return lines.join('\n').slice(0, 6000);
}

function extractAnswer(text) {
  if (typeof text !== 'string') return null;
  let s = text.trim();
  // 去掉模型常见的代码块包裹
  s = s.replace(/^```(?:json)?\s*/i, '').replace(/\s*```$/, '').trim();
  const start = s.indexOf('{');
  const end = s.lastIndexOf('}');
  if (start >= 0 && end > start) {
    try {
      const obj = JSON.parse(s.slice(start, end + 1));
      const out = {};
      ['translation', 'appreciation', 'notes'].forEach(k => {
        out[k] = typeof obj[k] === 'string' ? obj[k].trim().slice(0, 1200) : '';
      });
      if (out.translation || out.appreciation || out.notes) return out;
    } catch (e) { /* 落到下面的纯文本兜底 */ }
  }
  return s ? { translation: s.slice(0, 1200), appreciation: '', notes: '' } : null;
}

function extractExpand(text) {
  const s = String(text || '').trim();
  const start = s.indexOf('{'), end = s.lastIndexOf('}');
  if (start >= 0 && end > start) {
    try {
      const obj = JSON.parse(s.slice(start, end + 1));
      const words = Array.isArray(obj.words)
        ? obj.words.filter(x => typeof x === 'string' && x.trim()).map(x => x.trim().slice(0, 8)).slice(0, 8)
        : [];
      if (words.length) return { words, intent: String(obj.intent || '').trim().slice(0, 60) };
    } catch (e) { /* 落到纯文本兜底 */ }
  }
  // 兜底：从回复里抓中文词
  const words = (s.match(/[\u4e00-\u9fa5]{2,6}/g) || []).slice(0, 8);
  return words.length ? { words, intent: '' } : null;
}

function parseCustomBase(input) {
  let base = String(input || '').trim();
  if (!base) return null;
  if (!/^https?:\/\//i.test(base)) return null;
  base = base.replace(/\/+$/, '');
  if (/\/chat\/completions$/i.test(base)) return base;
  if (/\/v\d+$/i.test(base)) return base + '/chat/completions';
  return base + '/v1/chat/completions';
}

function fail(res, status, message, extra = {}) {
  return res.status(status).json({ ok: false, error: message, ...extra });
}

// ---------- 路由 ----------
// 前端据此决定是否显示「配置免费 key」引导，不下发任何密钥
router.get('/config', (req, res) => {
  res.json({
    ok: true,
    serverKey: !!(process.env.AI_API_KEY || '').trim(),
    keyless: true,
    keylessInterval: KEYLESS_INTERVAL / 1000,
    defaultModel: process.env.AI_MODEL || 'glm-4-flash'
  });
});

router.post('/explain', async (req, res) => {
  const poem = normalizePoem(req.body);
  if (!poem) return fail(res, 400, '缺少诗词内容');

  const key = cacheKey(poem);
  const refresh = req.body && req.body.refresh === true;
  if (!refresh && cache.has(key)) {
    return res.json({ ok: true, cached: true, provider: 'cache', data: cache.get(key) });
  }

  const bodyConfig = (req.body && req.body.config) || {};
  const apiKey = String(bodyConfig.apiKey || process.env.AI_API_KEY || '').trim().slice(0, 300);
  const customUrl = parseCustomBase(bodyConfig.baseUrl || process.env.AI_BASE_URL);
  const model = String(bodyConfig.model || process.env.AI_MODEL || 'glm-4-flash').slice(0, 100);
  const useCustom = !!(apiKey && customUrl);

  const messages = [
    { role: 'system', content: SYSTEM_PROMPT },
    { role: 'user', content: buildUserPrompt(poem) }
  ];

  const call = async () => {
    if (useCustom) {
      return postJSON(customUrl, { model, messages, stream: false }, { apiKey, timeout: 60000 });
    }
    // 匿名通道：不要发送任何 Authorization 头，否则会被判为付费通道并返回 402
    return postJSON(KEYLESS_URL, { model: KEYLESS_MODEL, messages, stream: false }, { timeout: 90000 });
  };

  try {
    const response = useCustom ? await call() : await withKeylessSlot(call);
    let payload = null;
    try { payload = JSON.parse(response.text); } catch (e) { /* 纯文本响应 */ }

    if (response.status === 402 || (payload && /FREE_LIMIT|PAYMENT_REQUIRED/i.test(JSON.stringify(payload)))) {
      const retryAfter = Number(response.headers['retry-after']) || Math.ceil(KEYLESS_INTERVAL / 1000);
      return fail(res, 429, '免费通道较忙，请稍后再试；填入免费 key 可立即使用', { retryAfter, limitReached: true });
    }
    if (response.status === 429) {
      const retryAfter = Number(response.headers['retry-after']) || 45;
      return fail(res, 429, '请求过于频繁，请稍后再试', { retryAfter, limitReached: true });
    }
    if (!response.status || response.status < 200 || response.status >= 300) {
      const msg = payload && (payload.error?.message || payload.message) || `AI 服务返回 ${response.status}`;
      return fail(res, 502, String(msg).slice(0, 200));
    }

    let content = '';
    if (payload && Array.isArray(payload.choices) && payload.choices[0]) {
      content = payload.choices[0].message?.content || payload.choices[0].text || '';
    } else if (typeof payload === 'string') {
      content = payload;
    } else if (!payload) {
      content = response.text;
    }
    // 部分模型返回数组形式的 content 片段
    if (Array.isArray(content)) content = content.map(x => x.text || x.content || '').join('');

    const data = extractAnswer(content);
    if (!data) return fail(res, 502, 'AI 未返回有效内容，请重试');

    cache.set(key, { ...data, _at: Date.now() });
    saveCache();
    return res.json({ ok: true, cached: false, provider: useCustom ? 'custom' : 'pollinations', data });
  } catch (e) {
    return fail(res, 502, 'AI 服务不可用：' + (e.message || '未知错误'));
  }
});

// 「我想」：把用户的想法拆成一组全库检索词，复用同一免费通道与限流队列
router.post('/expand', async (req, res) => {
  const thought = String((req.body && req.body.thought) || '').trim().slice(0, 200);
  if (!thought) return fail(res, 400, '请写下你的想法');

  const key = 'expand:' + crypto.createHash('sha256').update('v1|' + thought).digest('hex').slice(0, 32);
  const refresh = req.body && req.body.refresh === true;
  if (!refresh && cache.has(key)) return res.json({ ok: true, cached: true, data: cache.get(key) });

  const cfg = (req.body && req.body.config) || {};
  const apiKey = String(cfg.apiKey || process.env.AI_API_KEY || '').trim().slice(0, 300);
  const customUrl = parseCustomBase(cfg.baseUrl || process.env.AI_BASE_URL);
  const model = String(cfg.model || process.env.AI_MODEL || 'glm-4-flash').slice(0, 100);
  const useCustom = !!(apiKey && customUrl);
  const messages = [
    { role: 'system', content: EXPAND_SYSTEM_PROMPT },
    { role: 'user', content: '想法：' + thought + '\n请只输出检索词 JSON。' }
  ];
  const call = async () => {
    if (useCustom) return postJSON(customUrl, { model, messages, stream: false }, { apiKey, timeout: 60000 });
    return postJSON(KEYLESS_URL, { model: KEYLESS_MODEL, messages, stream: false }, { timeout: 90000 });
  };

  try {
    const response = useCustom ? await call() : await withKeylessSlot(call);
    let payload = null;
    try { payload = JSON.parse(response.text); } catch (e) { /* 纯文本响应 */ }
    if (response.status === 402 || (payload && /FREE_LIMIT|PAYMENT_REQUIRED/i.test(JSON.stringify(payload)))) {
      const retryAfter = Number(response.headers['retry-after']) || Math.ceil(KEYLESS_INTERVAL / 1000);
      return fail(res, 429, '免费通道较忙，请稍后再试；填入免费 key 可立即使用', { retryAfter, limitReached: true });
    }
    if (response.status === 429) {
      const retryAfter = Number(response.headers['retry-after']) || 45;
      return fail(res, 429, '请求过于频繁，请稍后再试', { retryAfter, limitReached: true });
    }
    if (!response.status || response.status < 200 || response.status >= 300) {
      const msg = payload && (payload.error?.message || payload.message) || `AI 服务返回 ${response.status}`;
      return fail(res, 502, String(msg).slice(0, 200));
    }
    let content = '';
    if (payload && Array.isArray(payload.choices) && payload.choices[0]) {
      content = payload.choices[0].message?.content || payload.choices[0].text || '';
    } else if (typeof payload === 'string') content = payload;
    else if (!payload) content = response.text;
    if (Array.isArray(content)) content = content.map(x => x.text || x.content || '').join('');

    const data = extractExpand(content);
    if (!data) return fail(res, 502, 'AI 未返回有效检索词，请重试');
    cache.set(key, { ...data, _at: Date.now() });
    saveCache();
    return res.json({ ok: true, cached: false, provider: useCustom ? 'custom' : 'pollinations', data });
  } catch (e) {
    return fail(res, 502, 'AI 服务不可用：' + (e.message || '未知错误'));
  }
});

module.exports = router;

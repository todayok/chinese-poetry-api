#!/usr/bin/env node

/**
 * 验证中文诗词API基本功能
 */

const http = require('http');

function makeRequest(path) {
  return new Promise((resolve, reject) => {
    const options = {
      hostname: 'localhost',
      port: 9100,
      path: path,
      method: 'GET'
    };

    const req = http.request(options, (res) => {
      let data = '';
      res.on('data', (chunk) => {
        data += chunk;
      });
      res.on('end', () => {
        resolve({
          statusCode: res.statusCode,
          data: data
        });
      });
    });

    req.on('error', (error) => {
      reject(error);
    });

    req.end();
  });
}

async function testAPI() {
  console.log('开始测试中文诗词API...\n');

  const tests = [
    { path: '/health', description: '健康检查' },
    { path: '/tangshi/random', description: '随机唐诗' },
    { path: '/songci/random', description: '随机宋词' },
    { path: '/search/李白', description: '搜索李白' },
    { path: '/shijing', description: '诗经列表' },
    { path: '/chuci', description: '楚辞列表' },
    { path: '/lunyu', description: '论语列表' }
  ];

  for (const test of tests) {
    try {
      console.log(`测试 ${test.description} (${test.path})...`);
      const result = await makeRequest(test.path);
      
      if (result.statusCode === 200) {
        const data = JSON.parse(result.data);
        if (data.success) {
          console.log(`✅ ${test.description} - 成功`);
        } else {
          console.log(`❌ ${test.description} - API返回失败`);
        }
      } else {
        console.log(`❌ ${test.description} - HTTP ${result.statusCode}`);
      }
    } catch (error) {
      console.log(`❌ ${test.description} - 错误: ${error.message}`);
    }
  }

  console.log('\n测试完成！');
  process.exit(0);
}

// 检查服务器是否运行
makeRequest('/health')
  .then(() => {
    testAPI();
  })
  .catch(() => {
    console.log('❌ 服务器未运行，请先启动: npm start');
    process.exit(1);
  });
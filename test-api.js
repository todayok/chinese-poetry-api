const http = require('http');

function testEndpoint(endpoint, description) {
  return new Promise((resolve) => {
    const options = {
      hostname: 'localhost',
      port: 9100,
      path: endpoint,
      method: 'GET',
      timeout: 5000
    };
    
    const req = http.request(options, (res) => {
      let data = '';
      res.on('data', (chunk) => {
        data += chunk;
      });
      
      res.on('end', () => {
        try {
          const result = JSON.parse(data);
          console.log(`✅ ${description}`);
          console.log(`   状态码: ${res.statusCode}`);
          console.log(`   数据量: ${JSON.stringify(result).length} 字符`);
          if (result.count !== undefined) {
            console.log(`   结果数: ${result.count}`);
          }
          resolve(true);
        } catch (error) {
          console.log(`❌ ${description}: 解析JSON失败`);
          console.log(`   响应: ${data.substring(0, 100)}...`);
          resolve(false);
        }
      });
    });
    
    req.on('error', (error) => {
      console.log(`❌ ${description}: ${error.message}`);
      resolve(false);
    });
    
    req.on('timeout', () => {
      console.log(`❌ ${description}: 超时`);
      req.destroy();
      resolve(false);
    });
    
    req.end();
  });
}

async function runTests() {
  console.log('=== 开始测试诗词API ===\n');
  
  await testEndpoint('/', '首页信息');
  await testEndpoint('/tangshi/random', '随机唐诗');
  await testEndpoint('/songci/random', '随机宋词');
  await testEndpoint('/shijing/random', '随机诗经');
  await testEndpoint('/tangshi/author/李白', '李白诗词');
  await testEndpoint('/songci/cipai/浣溪沙', '浣溪沙词牌');
  await testEndpoint('/search/明月', '搜索"明月"');
  await testEndpoint('/stats', '数据统计');
  await testEndpoint('/health', '健康检查');
  
  console.log('\n=== 测试完成 ===');
}

runTests();

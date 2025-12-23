// 测试 chinese-poetry 包功能
const ChinesePoetry = require('chinese-poetry');

console.log('=== 测试 chinese-poetry 包 ===\n');

const cp = new ChinesePoetry();

// 1. 测试随机唐诗
console.log('1. 随机唐诗:');
const poem = cp.random_poem();
console.log(`   作者: ${poem.author}`);
console.log(`   标题: ${poem.title}`);
console.log(`   内容: ${poem.paragraphs ? poem.paragraphs.join(' ') : '无内容'}`);

console.log('\n2. 随机宋词:');
const ci = cp.random_ci();
console.log(`   作者: ${ci.author}`);
console.log(`   词牌名: ${ci.rhythmic}`);
console.log(`   标题: ${ci.title}`);

console.log('\n3. 随机诗经:');
const shijing = cp.random_shijing();
console.log(`   章节: ${shijing.chapter || shijing.title}`);
console.log(`   内容: ${shijing.content || (shijing.paragraphs ? shijing.paragraphs.join(' ') : '无内容')}`);

console.log('\n4. 搜索作者:');
const liBaiPoems = cp.search_author('李白');
console.log(`   李白诗词数量: ${liBaiPoems.length}`);

console.log('\n5. 搜索标题:');
const titlePoems = cp.search_title('静夜思');
console.log(`   "静夜思" 相关数量: ${titlePoems.length}`);

console.log('\n6. 全文搜索:');
const searchResults = cp.search_all('明月');
console.log(`   包含"明月"的诗词: ${searchResults.length}`);

// 测试包的所有方法
console.log('\n=== 包提供的所有方法 ===');
const methods = Object.getOwnPropertyNames(Object.getPrototypeOf(cp));
console.log(methods.filter(m => m !== 'constructor'));

console.log('\n=== 测试完成 ===');

#!/bin/bash
# 中华诗词API - 检查和清理脚本
# 作用：找出旧服务器、删除错误目录、重启正确目录的服务器

echo "=========================================="
echo " 中华诗词API - 全面检查与修复"
echo "=========================================="

echo ""
echo "【1】检查是否有旧目录 ~/chinese-poetry-api/（不在 share 下）"
if [ -d ~/chinese-poetry-api ]; then
    echo "  ⚠️  发现旧目录: ~/chinese-poetry-api/"
    OLD_VERSION=$(grep "版本" ~/chinese-poetry-api/public/index.html 2>/dev/null || echo "无法读取")
    echo "  旧目录版本: $OLD_VERSION"
else
    echo "  ✅ 没有旧目录"
fi

echo ""
echo "【2】检查正确目录 ~/share/chinese-poetry-api/"
if [ -d ~/share/chinese-poetry-api ]; then
    CORRECT_VERSION=$(grep "版本" ~/share/chinese-poetry-api/public/index.html 2>/dev/null || echo "无法读取")
    echo "  ✅ 正确目录存在"
    echo "  正确目录版本: $CORRECT_VERSION"
else
    echo "  ❌ 正确目录不存在！"
fi

echo ""
echo "【3】检查 9100 端口被谁占用"
PORT_PID=$(lsof -ti:9100 2>/dev/null || ss -tlnp 2>/dev/null | grep 9100 || netstat -tlnp 2>/dev/null | grep 9100)
if [ -n "$PORT_PID" ]; then
    echo "  端口 9100 被占用，详情："
    lsof -i:9100 2>/dev/null || ss -tlnp 2>/dev/null | grep 9100 || netstat -tlnp 2>/dev/null | grep 9100
    echo ""
    echo "  完整进程信息："
    ps aux | grep "node.*server.js" | grep -v grep
else
    echo "  ✅ 端口 9100 未被占用"
fi

echo ""
echo "【4】检查所有 node server.js 进程"
ps aux | grep "node.*server.js" | grep -v grep
NODE_COUNT=$(ps aux | grep "node.*server.js" | grep -v grep | wc -l)
echo "  共有 $NODE_COUNT 个 server.js 进程"

echo ""
echo "=========================================="
echo " 接下来将执行修复操作"
echo "=========================================="
echo ""
echo "将执行以下操作："
echo "  1. 杀死所有 server.js 进程"
echo "  2. 删除旧目录 ~/chinese-poetry-api/（如果存在）"
echo "  3. 从正确目录 ~/share/chinese-poetry-api/ 启动服务器"
echo ""

read -p "是否继续？(y/n) " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "已取消"
    exit 0
fi

echo ""
echo "========== 开始修复 =========="

# 5. 杀死所有 server.js 进程
echo ""
echo "【5】杀死所有 server.js 进程..."
PIDS=$(ps aux | grep "node.*server.js" | grep -v grep | awk '{print $2}')
if [ -n "$PIDS" ]; then
    for PID in $PIDS; do
        echo "  杀死进程 $PID"
        kill -9 $PID 2>/dev/null
    done
    echo "  ✅ 所有进程已杀死"
else
    echo "  没有运行中的进程"
fi

sleep 1

# 6. 删除旧目录
echo ""
echo "【6】删除旧目录..."
if [ -d ~/chinese-poetry-api ]; then
    echo "  ⚠️  即将删除: ~/chinese-poetry-api/"
    rm -rf ~/chinese-poetry-api
    echo "  ✅ 旧目录已删除"
else
    echo "  没有旧目录需要删除"
fi

# 7. 确认端口释放
echo ""
echo "【7】确认 9100 端口已释放..."
sleep 1
if lsof -i:9100 2>/dev/null | grep -q LISTEN; then
    echo "  ❌ 端口仍然被占用！"
    lsof -i:9100
else
    echo "  ✅ 端口已释放"
fi

# 8. 从正确目录启动服务器
echo ""
echo "【8】从正确目录启动服务器..."
cd ~/share/chinese-poetry-api
nohup node server.js > server.log 2>&1 &
NEW_PID=$!
echo "  新服务器 PID: $NEW_PID"

sleep 2

# 9. 验证
echo ""
echo "【9】验证服务器是否正常启动..."
if ps -p $NEW_PID > /dev/null 2>&1; then
    echo "  ✅ 服务器进程正在运行 (PID: $NEW_PID)"
else
    echo "  ❌ 服务器进程未能启动！"
    echo "  查看日志："
    tail -30 ~/share/chinese-poetry-api/server.log
    exit 1
fi

# 检查返回内容
echo ""
echo "【10】检查服务器返回的版本号..."
sleep 1
RESPONSE_VERSION=$(curl -s http://localhost:9100 2>/dev/null | grep "版本" || echo "无法获取")
echo "  服务器返回: $RESPONSE_VERSION"

# 检查 API
echo ""
echo "【11】测试 API - 元曲作者..."
YUANQU_RESPONSE=$(curl -s "http://localhost:9100/stats/authors?type=yuanqu&limit=5" 2>/dev/null)
if echo "$YUANQU_RESPONSE" | grep -q '"success".*true'; then
    echo "  ✅ 元曲作者 API 正常"
    echo "  前5个作者："
    echo "$YUANQU_RESPONSE" | python3 -c "import sys,json; d=json.load(sys.stdin); [print(f'    {a[\"rank\"]}. {a[\"author\"]} ({a[\"count\"]}首)') for a in d['data']['authors'][:5]]" 2>/dev/null || echo "$YUANQU_RESPONSE"
else
    echo "  ❌ 元曲作者 API 异常:"
    echo "$YUANQU_RESPONSE" | head -5
fi

echo ""
echo "=========================================="
echo " 🎉 修复完成！"
echo "=========================================="
echo ""
echo "请在浏览器中强制刷新（Ctrl+F5）："
echo "  http://192.168.1.100:9100"
echo ""
echo "应该看到版本 2.4，元曲作者应该是关汉卿、马致远等"

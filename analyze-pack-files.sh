#!/bin/bash

# 分析 pack-*.pack 文件的脚本
# 帮您了解这些文件是什么，以及是否可以安全清理

echo "🔍 分析 pack-*.pack 文件..."
echo "=================================="

# 查找所有 pack 文件
PACK_FILES=$(find . -name "pack-*.pack" -o -name "*.pack" 2>/dev/null)

if [ -z "$PACK_FILES" ]; then
    echo "❌ 未找到任何 .pack 文件"
    echo ""
    echo "🔍 查找可能的位置："
    echo "1. Git objects 目录中的 pack 文件"
    echo "2. npm 缓存目录中的 pack 文件"
    echo "3. 数据文件中的 pack 文件"
    echo ""
    
    # 检查 Git pack 文件
    if [ -d ".git/objects/pack" ]; then
        echo "📦 检查 Git pack 文件："
        ls -la .git/objects/pack/ 2>/dev/null || echo "   Git pack 目录为空"
        echo ""
    fi
    
    # 检查 npm 缓存
    if command -v npm &> /dev/null; then
        NPM_CACHE=$(npm config get cache 2>/dev/null || echo "")
        if [ -n "$NPM_CACHE" ] && [ -d "$NPM_CACHE" ]; then
            echo "📦 npm 缓存目录：$NPM_CACHE"
            find "$NPM_CACHE" -name "*.pack" 2>/dev/null | head -5 | while read file; do
                echo "   - $file"
            done
        fi
    fi
    
    exit 0
fi

# 如果找到了 pack 文件
echo "✅ 找到以下 pack 文件："
echo "$PACK_FILES" | while read file; do
    if [ -f "$file" ]; then
        SIZE=$(du -h "$file" 2>/dev/null | cut -f1)
        echo "📦 $file (大小: $SIZE)"
        
        # 判断文件类型
        FILE_TYPE=$(file "$file" 2>/dev/null | cut -d: -f2)
        echo "   类型: $FILE_TYPE"
        
        # 检查文件路径
        DIR_PATH=$(dirname "$file")
        echo "   目录: $DIR_PATH"
        echo ""
    fi
done

# 分析可能的来源
echo "📋 pack 文件常见来源分析："
echo "1. Git pack 文件 (.git/objects/pack/)"
echo "   - 作用: Git 历史记录压缩存储"
echo "   - 安全: ✅ 不建议删除"
echo "   - 清理: git gc --prune=now"
echo ""
echo "2. npm pack 文件"
echo "   - 作用: npm 包临时文件"
echo "   - 安全: ✅ 可以安全删除"
echo "   - 清理: npm cache clean --force"
echo ""
echo "3. 数据 pack 文件"
echo "   - 作用: 数据压缩文件"
echo "   - 安全: ⚠️  需要确认数据备份"
echo "   - 清理: 需要检查数据完整性"
echo ""

# 提供清理建议
echo "🧹 清理建议："
echo "1. Git pack 文件 (如果是):"
echo "   git gc --aggressive --prune=now"
echo ""
echo "2. npm pack 文件 (如果是):"
echo "   npm cache clean --force"
echo ""
echo "3. 数据 pack 文件 (如果是):"
echo "   - 确认数据已解压并可用"
echo "   - 备份原始数据"
echo "   - 然后可以安全删除"
echo ""

# 提供安全的清理命令
echo "🔧 安全清理命令："
echo "# 1. 检查文件 (安全)"
echo "find . -name '*.pack' -exec ls -la {} \\;"
echo ""
echo "# 2. 查看 Git pack 文件"
echo "ls -la .git/objects/pack/"
echo ""
echo "# 3. 清理 npm 缓存"
echo "npm cache clean --force"
echo ""
echo "# 4. Git 垃圾回收 (谨慎)"
echo "git gc --prune=now"

echo "=================================="
echo "💡 建议运行: ./analyze-pack-files.sh 来获取详细分析"
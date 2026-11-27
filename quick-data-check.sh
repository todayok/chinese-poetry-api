#!/bin/bash

# ⚡ 快速数据检查脚本

echo "⚡ 快速数据检查"
echo "=============="

# 检查数据目录
if [ -d "data" ]; then
    echo "✅ 数据目录存在"
    
    # 总体统计
    total_files=$(find data/ -name "*.json" 2>/dev/null | wc -l)
    total_size=$(du -sh data/ 2>/dev/null | cut -f1)
    echo "📊 总计: $total_files 个文件, $total_size"
    
    # 分类型检查
    echo ""
    echo "📋 数据详情:"
    
    # 诗经
    if [ -f "data/shijing/shijing.json" ]; then
        size=$(du -sh data/shijing/shijing.json 2>/dev/null | cut -f1)
        echo "  📖 诗经: ✅ ($size)"
    else
        echo "  📖 诗经: ❌ 缺失"
    fi
    
    # 唐诗
    tang_authors=false
    tang_content=false
    if [ -f "data/tangshi/authors.tang.json" ]; then
        size=$(du -sh data/tangshi/authors.tang.json 2>/dev/null | cut -f1)
        echo "  📜 唐诗作者: ✅ ($size)"
        tang_authors=true
    else
        echo "  📜 唐诗作者: ❌ 缺失"
    fi
    
    tang_files=$(find data/tangshi -name "poet.tang.*.json" 2>/dev/null | wc -l)
    if [ $tang_files -gt 0 ]; then
        echo "  📜 唐诗内容: ✅ ($tang_files 个文件)"
        tang_content=true
    else
        echo "  📜 唐诗内容: ❌ 缺失"
    fi
    
    # 宋词
    song_authors=false
    song_content=false
    if [ -f "data/songci/authors.song.json" ]; then
        size=$(du -sh data/songci/authors.song.json 2>/dev/null | cut -f1)
        echo "  🎵 宋词作者: ✅ ($size)"
        song_authors=true
    else
        echo "  🎵 宋词作者: ❌ 缺失"
    fi
    
    song_files=$(find data/songci -name "ci.song.*.json" 2>/dev/null | wc -l)
    if [ $song_files -gt 0 ]; then
        echo "  🎵 宋词内容: ✅ ($song_files 个文件)"
        song_content=true
    else
        echo "  🎵 宋词内容: ❌ 缺失"
    fi
    
    # 评估数据完整性
    echo ""
    echo "📈 数据完整性评估:"
    components=0
    if [ -f "data/shijing/shijing.json" ]; then components=$((components + 1)); fi
    if [ "$tang_authors" = true ]; then components=$((components + 1)); fi
    if [ "$tang_content" = true ]; then components=$((components + 1)); fi
    if [ "$song_authors" = true ]; then components=$((components + 1)); fi
    if [ "$song_content" = true ]; then components=$((components + 1)); fi
    
    percentage=$((components * 100 / 5))
    echo "  完整度: $components/5 ($percentage%)"
    
    if [ $percentage -ge 80 ]; then
        echo "  状态: ✅ 数据良好"
    elif [ $percentage -ge 60 ]; then
        echo "  状态: ⚠️ 数据部分缺失"
    else
        echo "  状态: ❌ 数据严重缺失"
    fi
    
    echo ""
    echo "🔧 建议操作:"
    if [ $percentage -lt 100 ]; then
        echo "  1. 运行 './fix-missing-data.sh' 修复缺失数据"
        echo "  2. 或运行 './recover-data.sh' 使用恢复工具"
    else
        echo "  1. 数据完整，可正常使用"
        echo "  2. 运行 './status.sh' 查看服务状态"
    fi
    
else
    echo "❌ 数据目录不存在"
    echo "🔧 建议:"
    echo "  1. 运行 './download_poetry_data_api.sh all' 下载数据"
    echo "  2. 或运行 './fix-missing-data.sh' 修复"
fi
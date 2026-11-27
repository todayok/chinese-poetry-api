# ============================================================
# 诗词API服务器 - 本地部署脚本（解决 Z: 网络盘慢的问题）
# 使用方法：右键 -> 用 PowerShell 运行，或在 CMD 中执行
# ============================================================

$NODE = "C:\Users\Administrator\.workbuddy\binaries\node\versions\22.22.2\node.exe"
$LOCAL_DIR = "C:\poetry-server"
$Z_DIR = "Z:\chinese-poetry-api"

Write-Host "=== 诗词API本地部署 ===" -ForegroundColor Cyan

# 1. 创建本地目录
if (-not (Test-Path $LOCAL_DIR)) {
    New-Item -ItemType Directory -Path $LOCAL_DIR -Force | Out-Null
    Write-Host "✅ 创建本地目录: $LOCAL_DIR"
} else {
    Write-Host "📁 本地目录已存在: $LOCAL_DIR"
}

# 2. 复制代码文件（不含数据，数据太大保持指向 Z: 盘）
Write-Host "📋 复制代码文件..."
Copy-Item "$Z_DIR\server.js" "$LOCAL_DIR\server.js" -Force
Copy-Item "$Z_DIR\package.json" "$LOCAL_DIR\package.json" -Force
if (Test-Path "$Z_DIR\api") {
    Copy-Item "$Z_DIR\api" "$LOCAL_DIR\api" -Recurse -Force
}
if (Test-Path "$Z_DIR\public") {
    Copy-Item "$Z_DIR\public" "$LOCAL_DIR\public" -Recurse -Force
}

# 3. 检查 node_modules
if (Test-Path "C:\poetry-modules\node_modules") {
    Write-Host "✅ 本地 node_modules 已存在 (C:\poetry-modules\node_modules)"
    # 为本地目录创建符号链接或直接复制
    if (-not (Test-Path "$LOCAL_DIR\node_modules")) {
        # 创建符号链接
        $result = New-Item -ItemType Junction -Path "$LOCAL_DIR\node_modules" -Target "C:\poetry-modules\node_modules" -ErrorAction SilentlyContinue
        if ($result) {
            Write-Host "✅ 创建 node_modules 链接"
        } else {
            Write-Host "⚠️  无法创建链接，尝试复制..."
            Copy-Item "C:\poetry-modules\node_modules" "$LOCAL_DIR\node_modules" -Recurse -Force
        }
    }
} else {
    Write-Host "📦 安装依赖到本地..."
    Set-Location $LOCAL_DIR
    & $NODE (Join-Path (Split-Path $NODE) "node_modules\npm\bin\npm-cli.js") install express cors compression
}

# 4. 修改 server.js 的数据路径指向 Z: 盘
Write-Host "🔧 配置数据路径..."
$serverContent = Get-Content "$LOCAL_DIR\server.js" -Raw
# 确保 globalPaths 已添加
if ($serverContent -notmatch "poetry-modules") {
    $serverContent = $serverContent -replace "(// ==================== 依赖导入 ====================)", '$1`n// 从本地加载模块`nrequire(''module'').globalPaths.unshift(''C:\\poetry-modules\\node_modules'');'
    Set-Content "$LOCAL_DIR\server.js" $serverContent -Encoding UTF8
    Write-Host "✅ 已添加本地模块路径"
}

# 5. 停止旧的 node 进程
Write-Host "🛑 停止旧的服务器进程..."
Get-Process node -ErrorAction SilentlyContinue | Stop-Process -Force -Confirm:$false
Start-Sleep -Seconds 2

# 6. 启动服务器
Write-Host "🚀 从本地 C: 盘启动服务器..." -ForegroundColor Green
Set-Location $LOCAL_DIR
$env:NODE_PATH = "C:\poetry-modules\node_modules"
$env:DATA_PATH = "Z:\chinese-poetry-api\data"

$proc = Start-Process -FilePath $NODE -ArgumentList "server.js" -WorkingDirectory $LOCAL_DIR -WindowStyle Minimized -PassThru
Write-Host "✅ 服务器已启动，PID: $($proc.Id)"

# 7. 等待端口开放
Write-Host "⏳ 等待服务器就绪..." -ForegroundColor Yellow
$timeout = 120
$start = Get-Date
while (((Get-Date) - $start).TotalSeconds -lt $timeout) {
    $port = netstat -ano | Select-String ":9100\s.*LISTENING"
    if ($port) {
        $elapsed = [int]((Get-Date) - $start).TotalSeconds
        Write-Host "✅ 服务器已就绪！(${elapsed}秒)" -ForegroundColor Green
        Write-Host "🌐 访问地址: http://localhost:9100" -ForegroundColor Cyan
        try {
            $r = Invoke-WebRequest -Uri "http://localhost:9100/status" -TimeoutSec 5 -UseBasicParsing
            Write-Host "✅ HTTP 测试通过: $($r.StatusCode)"
        } catch {}
        break
    }
    $mem = [math]::Round((Get-Process node -ErrorAction SilentlyContinue | Select-Object -First 1).WorkingSet / 1MB, 1)
    Write-Host "   等待中... $([int]((Get-Date) - $start).TotalSeconds)s, 内存: ${mem}MB"
    Start-Sleep -Seconds 5
}

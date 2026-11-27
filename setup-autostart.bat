@echo off
REM 中文诗词API开机自启动配置脚本 (Windows版本)
REM Author: 刘光永
REM Version: 0.91

echo 🚀 配置中文诗词API开机自启动...
echo ==================================

REM 获取当前目录
set "PROJECT_DIR=%~dp0"
echo 📍 项目目录: %PROJECT_DIR%

REM 检查Node.js
node --version >nul 2>&1
if errorlevel 1 (
    echo ❌ 错误: Node.js未安装
    echo 💡 请从 https://nodejs.org 下载安装
    pause
    exit /b 1
)

echo ✅ Node.js已安装

REM 检查项目文件
if not exist "%PROJECT_DIR%package.json" (
    echo ❌ 错误: 未找到package.json文件
    pause
    exit /b 1
)

if not exist "%PROJECT_DIR%server.js" (
    echo ❌ 错误: 未找到server.js文件
    pause
    exit /b 1
)

echo ✅ 项目文件检查完成

REM 方法1: 创建启动脚本
echo.
echo 📝 方法1: 创建Windows启动脚本
echo -------------------------------

set "STARTUP_SCRIPT=%PROJECT_DIR%start-api.bat"
echo @echo off > "%STARTUP_SCRIPT%"
echo title Chinese Poetry API >> "%STARTUP_SCRIPT%"
echo cd /d "%PROJECT_DIR%" >> "%STARTUP_SCRIPT%"
echo echo 🚀 启动中文诗词API... >> "%STARTUP_SCRIPT%"
echo node server.js >> "%STARTUP_SCRIPT%"
echo pause >> "%STARTUP_SCRIPT%"

echo ✅ 启动脚本已创建: %STARTUP_SCRIPT%

REM 方法2: 添加到Windows启动文件夹
echo.
echo 📝 方法2: 添加到Windows启动文件夹
echo ----------------------------------

set "STARTUP_FOLDER=%APPDATA%\Microsoft\Windows\Start Menu\Programs\Startup"
set "LINK_NAME=Chinese-Poetry-API"

REM 创建VBScript来创建快捷方式
set "VBS_SCRIPT=%TEMP%\create-shortcut.vbs"
echo Set oWS = WScript.CreateObject("WScript.Shell") > "%VBS_SCRIPT%"
echo sLinkFile = "%STARTUP_FOLDER%\%LINK_NAME%.lnk" >> "%VBS_SCRIPT%"
echo Set oLink = oWS.CreateShortcut(sLinkFile) >> "%VBS_SCRIPT%"
echo oLink.TargetPath = "%STARTUP_SCRIPT%" >> "%VBS_SCRIPT%"
echo oLink.WorkingDirectory = "%PROJECT_DIR%" >> "%VBS_SCRIPT%"
echo oLink.Description = "Chinese Poetry API Service" >> "%VBS_SCRIPT%"
echo oLink.Save >> "%VBS_SCRIPT%"

cscript //nologo "%VBS_SCRIPT%" >nul 2>&1
del "%VBS_SCRIPT%" >nul 2>&1

if exist "%STARTUP_FOLDER%\%LINK_NAME%.lnk" (
    echo ✅ 已添加到启动文件夹
    echo 📁 启动文件夹: %STARTUP_FOLDER%
    echo 🔗 快捷方式: %LINK_NAME%.lnk
) else (
    echo ⚠️  添加到启动文件夹失败
)

REM 方法3: 创建Windows服务
echo.
echo 📝 方法3: 创建Windows服务 (高级)
echo -------------------------------

echo 💡 提示: 如需创建Windows服务，请使用NSSM工具
echo    1. 下载NSSM: https://nssm.cc/download
echo    2. 安装命令:
echo       nssm install "Chinese-Poetry-API" "node" "%PROJECT_DIR%server.js"
echo       nssm set "Chinese-Poetry-API" AppDirectory "%PROJECT_DIR%"
echo       nssm set "Chinese-Poetry-API" AppEnvironmentExtra "NODE_ENV=production PORT=9100"
echo       nssm start "Chinese-Poetry-API"

REM 方法4: 任务计划程序
echo.
echo 📝 方法4: 使用任务计划程序
echo -------------------------

set "TASK_NAME=ChinesePoetryAPI"
set "VBS_TASK=%TEMP%\create-task.vbs"

echo Set service = CreateObject("Schedule.Service") > "%VBS_TASK%"
echo service.Connect >> "%VBS_TASK%"
echo Set rootFolder = service.GetFolder("\") >> "%VBS_TASK%"
echo Set taskDefinition = service.NewTask(0) >> "%VBS_TASK%"
echo taskDefinition.RegistrationInfo.Description = "Chinese Poetry API Startup Task" >> "%VBS_TASK%"
echo taskDefinition.Settings.StartWhenAvailable = True >> "%VBS_TASK%"
echo taskDefinition.Settings.StopIfGoingOnBatteries = False >> "%VBS_TASK%"
echo Set triggers = taskDefinition.Triggers >> "%VBS_TASK%"
echo Set trigger = triggers.Create(9) >> "%VBS_TASK%"
echo trigger.StartBoundary = "2023-01-01T00:00:00" >> "%VBS_TASK%"
echo trigger.Enabled = True >> "%VBS_TASK%"
echo Set action = taskDefinition.Actions.Create(0) >> "%VBS_TASK%"
echo action.Path = "cmd.exe" >> "%VBS_TASK%"
echo action.Arguments = "/c start /min """%STARTUP_SCRIPT%"""" >> "%VBS_TASK%"
echo action.WorkingDirectory = "%PROJECT_DIR%" >> "%VBS_TASK%"
echo rootFolder.RegisterTaskDefinition "%TASK_NAME%", taskDefinition, 6, , , 3 >> "%VBS_TASK%"

cscript //nologo "%VBS_TASK%" >nul 2>&1
del "%VBS_TASK%" >nul 2>&1

echo ✅ 已创建任务计划程序任务

REM 提供手动操作指导
echo.
echo 📋 手动操作选项:
echo ----------------
echo 1. 测试启动脚本:
echo    "%STARTUP_SCRIPT%"
echo.
echo 2. 手动添加到启动文件夹:
echo    Win + R ^> shell:startup ^> 复制 "%LINK_NAME%.lnk"
echo.
echo 3. 任务计划程序管理:
echo    taskschd.msc
echo.
echo 4. 移除开机启动:
echo    del "%STARTUP_FOLDER%\%LINK_NAME%.lnk"
echo    schtasks /delete /tn "%TASK_NAME%" /f

echo.
echo 🎉 Windows开机启动配置完成！
echo ==================================
echo.
echo 📊 服务访问信息:
echo   本地访问: http://localhost:9100
echo   API文档: http://localhost:9100/docs
echo.
echo 💡 建议: 使用启动文件夹方法最简单稳定
echo.
pause
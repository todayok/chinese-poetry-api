const express = require('express');
const router = express.Router();
const { spawn } = require('child_process');
const path = require('path');
const fs = require('fs').promises;

// 存储同步任务状态
const syncTasks = new Map();

// 创建数据同步任务
router.post('/', async (req, res) => {
    const { action } = req.body;
    
    if (!action) {
        return res.status(400).json({ error: '请指定同步操作' });
    }
    
    // 生成唯一任务ID
    const taskId = `sync_${Date.now()}_${Math.random().toString(36).substr(2, 9)}`;
    
    // 初始化任务状态
    syncTasks.set(taskId, {
        status: 'pending',
        progress: 0,
        message: '任务初始化中...',
        logs: [],
        error: null,
        startTime: new Date().toISOString()
    });
    
    // 返回任务ID
    res.json({ task_id: taskId });
    
    // 异步执行同步任务
    executeSyncTask(taskId, action);
});

// 获取任务状态
router.get('/:taskId', (req, res) => {
    const { taskId } = req.params;
    const task = syncTasks.get(taskId);
    
    if (!task) {
        return res.status(404).json({ error: '任务不存在' });
    }
    
    res.json(task);
});

// 执行同步任务
async function executeSyncTask(taskId, action) {
    const task = syncTasks.get(taskId);
    if (!task) return;
    
    try {
        updateTaskStatus(taskId, 'running', 0, '开始执行同步脚本...');
        
        const scriptPath = path.join(__dirname, '../download_poetry_data_api.sh');
        
        // 检查脚本是否存在
        try {
            await fs.access(scriptPath);
            addTaskLog(taskId, `找到同步脚本: ${scriptPath}`);
        } catch (error) {
            throw new Error(`同步脚本不存在: ${scriptPath}`);
        }
        
        // 执行脚本
        const child = spawn('bash', [scriptPath, action], {
            cwd: path.join(__dirname, '..'),
            stdio: ['pipe', 'pipe', 'pipe']
        });
        
        let output = '';
        let errorOutput = '';
        
        child.stdout.on('data', (data) => {
            const text = data.toString();
            output += text;
            
            // 解析进度信息
            parseAndUpdateProgress(taskId, text);
        });
        
        child.stderr.on('data', (data) => {
            const text = data.toString();
            errorOutput += text;
            addTaskLog(taskId, `错误: ${text.trim()}`);
        });
        
        child.on('close', (code) => {
            if (code === 0) {
                updateTaskStatus(taskId, 'completed', 100, '同步完成');
                addTaskLog(taskId, '✅ 脚本执行成功');
            } else {
                updateTaskStatus(taskId, 'failed', 0, '同步失败');
                addTaskLog(taskId, `❌ 脚本执行失败，退出码: ${code}`);
                addTaskLog(taskId, `错误输出: ${errorOutput}`);
            }
        });
        
        child.on('error', (error) => {
            updateTaskStatus(taskId, 'failed', 0, '执行错误');
            addTaskLog(taskId, `❌ 执行错误: ${error.message}`);
        });
        
        // 设置超时（10分钟）
        setTimeout(() => {
            const currentTask = syncTasks.get(taskId);
            if (currentTask && currentTask.status === 'running') {
                child.kill('SIGTERM');
                updateTaskStatus(taskId, 'failed', 0, '同步超时');
                addTaskLog(taskId, '❌ 同步任务超时，已终止');
            }
        }, 10 * 60 * 1000);
        
    } catch (error) {
        updateTaskStatus(taskId, 'failed', 0, '同步失败', error.message);
        addTaskLog(taskId, `❌ 异步错误: ${error.message}`);
    }
}

// 解析并更新进度
function parseAndUpdateProgress(taskId, text) {
    const lines = text.split('\n');
    
    lines.forEach(line => {
        line = line.trim();
        if (!line) return;
        
        addTaskLog(taskId, line);
        
        // 尝试解析进度信息
        if (line.includes('✅') || line.includes('成功')) {
            // 成功完成某个步骤
            const currentTask = syncTasks.get(taskId);
            if (currentTask) {
                const newProgress = Math.min(currentTask.progress + 20, 90);
                updateTaskStatus(taskId, 'running', newProgress, line);
            }
        } else if (line.includes('开始下载')) {
            updateTaskStatus(taskId, 'running', 10, line);
        } else if (line.includes('下载')) {
            updateTaskStatus(taskId, 'running', 50, line);
        } else if (line.includes('完成')) {
            updateTaskStatus(taskId, 'running', 80, line);
        }
    });
}

// 更新任务状态
function updateTaskStatus(taskId, status, progress, message, error = null) {
    const task = syncTasks.get(taskId);
    if (task) {
        task.status = status;
        task.progress = progress;
        task.message = message;
        task.error = error;
        task.lastUpdate = new Date().toISOString();
        
        syncTasks.set(taskId, task);
    }
}

// 添加任务日志
function addTaskLog(taskId, log) {
    const task = syncTasks.get(taskId);
    if (task) {
        const timestamp = new Date().toLocaleTimeString('zh-CN');
        task.logs.push(`[${timestamp}] ${log}`);
        
        // 限制日志数量，避免内存溢出
        if (task.logs.length > 100) {
            task.logs = task.logs.slice(-50);
        }
        
        syncTasks.set(taskId, task);
    }
}

// 清理过期任务（每30分钟清理一次）
setInterval(() => {
    const now = Date.now();
    const expireTime = 30 * 60 * 1000; // 30分钟
    
    for (const [taskId, task] of syncTasks.entries()) {
        const taskTime = new Date(task.startTime).getTime();
        if (now - taskTime > expireTime && (task.status === 'completed' || task.status === 'failed')) {
            syncTasks.delete(taskId);
            console.log(`清理过期任务: ${taskId}`);
        }
    }
}, 30 * 60 * 1000);

module.exports = router;
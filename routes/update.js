// 后台版本升级：仅 navigation 发行包部署可用（NAVIGATION_MANAGED=1），
// Docker/Render 部署靠镜像自动更新，此接口直接返回不可用。
const express = require('express');
const fs = require('fs');
const path = require('path');
const { spawn } = require('child_process');
const auth = require('./authMiddleware');

const router = express.Router();
const MANAGED = process.env.NAVIGATION_MANAGED === '1';
const ROOT = process.env.NAVIGATION_ROOT || '/opt/navigation';
const MANIFEST_URL = 'https://github.com/kystor/navtest/releases/download/navigation-latest/manifest.json';

function currentVersion() {
  try { return fs.readFileSync(path.join(__dirname, '..', 'VERSION'), 'utf8').trim() || 'dev'; }
  catch (e) { return 'dev'; }
}

router.get('/info', auth, async (req, res) => {
  const current = currentVersion();
  if (!MANAGED) return res.json({ managed: false, current });
  try {
    const r = await fetch(MANIFEST_URL, { redirect: 'follow' });
    if (!r.ok) throw new Error('manifest ' + r.status);
    const m = await r.json();
    res.json({ managed: true, current, latest: m.version, hasUpdate: !!m.version && m.version !== current });
  } catch (e) {
    res.json({ managed: true, current, latest: null, hasUpdate: false, error: '检查新版失败：' + e.message });
  }
});

let updating = false;
router.post('/run', auth, (req, res) => {
  if (!MANAGED) return res.status(400).json({ error: '当前部署方式不支持后台升级' });
  if (updating) return res.status(409).json({ error: '升级正在进行中' });
  updating = true;
  const logFile = path.join(ROOT, 'logs', 'update.log');
  try { fs.mkdirSync(path.dirname(logFile), { recursive: true }); } catch (e) {}
  const fd = fs.openSync(logFile, 'a');
  fs.writeSync(fd, '\n=== ' + new Date().toISOString() + ' 后台触发升级 ===\n');
  // 服务以低权限用户运行，靠安装时写入的受限 sudo 规则执行 update
  const child = spawn('sudo', ['-n', path.join(ROOT, 'bin', 'navigation'), 'update'],
    { detached: true, stdio: ['ignore', fd, fd], env: { ...process.env, NAVIGATION_ROOT: ROOT } });
  child.on('exit', (code) => { updating = false; try { fs.writeSync(fd, '=== 升级进程退出 code=' + code + ' ===\n'); fs.closeSync(fd); } catch (e) {} });
  child.on('error', (e) => { updating = false; try { fs.writeSync(fd, '启动失败：' + e.message + '\n'); fs.closeSync(fd); } catch (e) {} });
  child.unref();
  res.json({ ok: true, message: '升级已开始，服务会自动重启' });
});

router.get('/status', auth, (req, res) => {
  let log = '';
  try {
    const text = fs.readFileSync(path.join(ROOT, 'logs', 'update.log'), 'utf8');
    log = text.split('\n').slice(-30).join('\n');
  } catch (e) {}
  res.json({ managed: MANAGED, updating, current: currentVersion(), log });
});

module.exports = router;

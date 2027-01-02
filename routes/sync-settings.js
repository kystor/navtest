const express = require('express');
const fs = require('fs');
const path = require('path');
const { spawn } = require('child_process');
const auth = require('./authMiddleware');
const router = express.Router();

const MANAGED = process.env.NAVIGATION_MANAGED === '1';
const ROOT = process.env.NAVIGATION_ROOT || '/opt/navigation';
const ENV_FILE = path.join(ROOT, 'config', 'navigation.env');
const KEYS = ['BACKUP_REPO_URL', 'GITHUB_TOKEN', 'R2_ACCOUNT_ID', 'R2_ACCESS_KEY_ID', 'R2_SECRET_ACCESS_KEY', 'R2_BUCKET_NAME', 'R2_PUBLIC_DOMAIN'];

router.get('/info', auth, (req, res) => {
  res.json({
    managed: MANAGED,
    gitConfigured: !!(process.env.GITHUB_TOKEN && process.env.BACKUP_REPO_URL),
    repoUrl: process.env.BACKUP_REPO_URL || '',
    r2Configured: !!(process.env.R2_ACCOUNT_ID && process.env.R2_ACCESS_KEY_ID && process.env.R2_SECRET_ACCESS_KEY && process.env.R2_BUCKET_NAME),
    r2Bucket: process.env.R2_BUCKET_NAME || '',
    r2PublicDomain: process.env.R2_PUBLIC_DOMAIN || '',
    r2AccountId: process.env.R2_ACCOUNT_ID || '',
    hasGithubToken: !!process.env.GITHUB_TOKEN,
    hasR2AccessKey: !!process.env.R2_ACCESS_KEY_ID,
    hasR2Secret: !!process.env.R2_SECRET_ACCESS_KEY
  });
});

router.post('/save', auth, (req, res) => {
  if (!MANAGED) return res.status(400).json({ error: '仅 navigation 发行包部署支持后台改同步设置' });
  const body = req.body || {};
  let lines = [];
  try { lines = fs.readFileSync(ENV_FILE, 'utf8').split('\n'); } catch { return res.status(500).json({ error: '读不到配置文件' }); }
  for (const key of KEYS) {
    const val = typeof body[key] === 'string' ? body[key].trim() : '';
    if (!val) continue; // 空 = 不改，避免误清密钥
    const line = `${key}="${val.replace(/\\/g, '\\\\').replace(/"/g, '\\"').replace(/\$/g, '\\$')}"`;
    const idx = lines.findIndex(l => l.startsWith(key + '='));
    if (idx >= 0) lines[idx] = line; else lines.push(line);
  }
  try { fs.writeFileSync(ENV_FILE, lines.join('\n'), { mode: 0o600 }); }
  catch (e) { return res.status(500).json({ error: '写入配置失败：' + e.message }); }
  res.json({ ok: true, message: '已保存，服务重启后生效' });
  setTimeout(() => {
    const child = spawn('sudo', ['-n', path.join(ROOT, 'bin', 'navigation'), 'restart'], { detached: true, stdio: 'ignore' });
    child.unref();
  }, 500);
});

module.exports = router;

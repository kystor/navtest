<template>
  <div v-if="!isLoggedIn" class="login-container">
    <div class="login-card">
      <div class="login-brand">八方来财 · 导航站</div>
      <h2 class="login-title">后台管理</h2>
      <p class="login-subtitle">登录后管理栏目、网站卡片、友链与系统设置。</p>
      <div class="login-form">
        <input v-model="username" type="text" placeholder="用户名" class="login-input" @keyup.enter="handleLogin" />
        <div class="password-input-wrapper">
          <input
            v-model="password"
            :type="showPassword ? 'text' : 'password'"
            placeholder="密码"
            class="login-input password-input"
            @keyup.enter="handleLogin"
          />
          <span class="toggle-password" @click="showPassword = !showPassword">
            <svg v-if="showPassword" width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="#0c1628" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M1 12s4-7 11-7 11 7 11 7-4 7-11 7S1 12 1 12z"/><circle cx="12" cy="12" r="3"/></svg>
            <svg v-else width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="#0c1628" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M17.94 17.94A10.94 10.94 0 0 1 12 19c-7 0-11-7-11-7a21.77 21.77 0 0 1 5.06-6.06"/><path d="M1 1l22 22"/><path d="M9.53 9.53A3 3 0 0 0 12 15a3 3 0 0 0 2.47-5.47"/></svg>
          </span>
        </div>
        <div class="login-buttons">
          <button @click="goHome" class="back-btn">
            <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
              <path d="M19 12H5M12 19l-7-7 7-7"/>
            </svg>
            返回首页
          </button>
          <button @click="handleLogin" class="login-btn" :disabled="loading">
            {{ loading ? '登录中...' : '登录' }}
          </button>
        </div>
        <p v-if="loginError" class="login-error">{{ loginError }}</p>
      </div>
    </div>
  </div>
  
  <div v-else class="admin-layout">
    <div v-if="siderOpen" class="sider-overlay" @click="closeSider"></div>
    <aside class="admin-sider" :class="{ open: siderOpen }">
      <div class="logo clickable" @click="page='welcome'; closeSider()"><span>八方来财<small>导航站后台</small></span></div>
      <ul class="menu-list">
        <li :class="{active: page==='menu'}" @click="page='menu'; closeSider()">栏目管理</li>
        <li :class="{active: page==='card'}" @click="page='card'; closeSider()">卡片管理</li>
        <li :class="{active: page==='ad'}" @click="page='ad'; closeSider()">广告管理</li>
        <li :class="{active: page==='friend'}" @click="page='friend'; closeSider()">友链管理</li>
        <li :class="{active: page==='system'}" @click="page='system'; closeSider()">系统设置</li>
        <li :class="{active: page==='user'}" @click="page='user'; closeSider()">用户管理</li>
      </ul>
    </aside>
    <main class="admin-main">
      <div class="admin-header">
        <button class="menu-toggle" @click="toggleSider">
          &#9776;
        </button>
        <div class="header-title">{{ pageTitle }}</div>
        <div class="header-actions">
          <span class="home-icon" @click="goHome" title="进入主页">
            <svg width="24" height="24" viewBox="0 0 24 24" fill="none"><path d="M3 10.5L12 4l9 6.5V20a1 1 0 0 1-1 1h-4a1 1 0 0 1-1-1v-4h-4v4a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1V10.5z" stroke="#0c1628" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></svg>
          </span>
          <button class="btn logout-btn" @click="logout">退出登录</button>
        </div>
      </div>
      <div class="admin-content">
        <div v-if="page==='welcome'" class="welcome-page">
          <h2 class="welcome-title">导航站概览</h2>
          <p class="welcome-subtitle">从这里进入栏目、卡片等管理页面；手机上点左上角菜单也能切换。</p>
          <div class="welcome-cards">
            <div class="welcome-card">
              <div class="welcome-icon time-icon">
                <svg width="32" height="32" viewBox="0 0 24 24" fill="none"><circle cx="12" cy="12" r="10" stroke="#4d7c0f" stroke-width="2"/><path d="M12 6v6l4 2" stroke="#4d7c0f" stroke-width="2" stroke-linecap="round"/></svg>
              </div>
              <div class="welcome-label">上次登录时间</div>
              <div class="welcome-value">{{ lastLoginTime || '--' }}</div>
            </div>
            <div class="welcome-card">
              <div class="welcome-icon ip-icon">
                <svg width="32" height="32" viewBox="0 0 24 24" fill="none"><circle cx="12" cy="12" r="10" stroke="#4d7c0f" stroke-width="2"/><path d="M12 8a4 4 0 1 1 0 8 4 4 0 0 1 0-8z" stroke="#4d7c0f" stroke-width="2"/><circle cx="12" cy="12" r="2" fill="#1abc9c"/></svg>
              </div>
              <div class="welcome-label">上次登录IP</div>
              <div class="welcome-value">{{ lastLoginIp || '--' }}</div>
            </div>
          </div>
          <div class="quick-grid">
            <button class="quick-card" @click="page='card'"><strong>卡片管理</strong><span>添加网站、填写描述、拖拽排序和批量整理</span></button>
            <button class="quick-card" @click="page='menu'"><strong>栏目管理</strong><span>维护主菜单与子菜单分类</span></button>
            <button class="quick-card" @click="page='friend'"><strong>友链管理</strong><span>维护首页展示的友情链接</span></button>
            <button class="quick-card" @click="page='ad'"><strong>广告管理</strong><span>维护左右两侧广告位</span></button>
            <button class="quick-card" @click="page='system'"><strong>系统设置</strong><span>站点标题、背景与全局配置</span></button>
            <button class="quick-card" @click="page='user'"><strong>用户管理</strong><span>管理员账号与登录信息</span></button>
          </div>
        </div>
        <MenuManage v-if="page==='menu'" />
        <CardManage v-if="page==='card'" />
        <AdManage v-if="page==='ad'" />
        <FriendLinkManage v-if="page==='friend'" />
        <SystemManage v-if="page==='system'" />
        <UserManage v-if="page==='user'" />
      </div>
      <footer class="admin-footer">
        <p class="admin-copyright">Copyright © 2025 Nav-Item | <a href="https://github.com/eooce/Nav-Item" target="_blank" class="footer-link">Powered by eooce</a></p>
      </footer>
    </main>
  </div>
</template>

<script setup>
import { ref, computed, onMounted, watch } from 'vue';
import { login } from '../api';
import MenuManage from './admin/MenuManage.vue';
import CardManage from './admin/CardManage.vue';
import AdManage from './admin/AdManage.vue';
import FriendLinkManage from './admin/FriendLinkManage.vue';
import SystemManage from './admin/SystemManage.vue';
import UserManage from './admin/UserManage.vue';

const page = ref('welcome');

// [优化核心 1]：初始化时，优先尝试从浏览器的 localStorage（本地硬盘仓库）里读取。
// 这样即使刷新网页或关掉重开，只要缓存还在，界面就能立刻显示信息，不再白板或闪烁。
const lastLoginTime = ref(localStorage.getItem('admin_last_login_time') || '');
const lastLoginIp = ref(localStorage.getItem('admin_last_login_ip') || '');

const isLoggedIn = ref(false);
const username = ref('');
const password = ref('');
const loading = ref(false);
const loginError = ref('');
const showPassword = ref(false);
const siderOpen = ref(false);

const pageTitle = computed(() => {
  switch (page.value) {
    case 'menu': return '栏目管理';
    case 'card': return '卡片管理';
    case 'ad': return '广告管理';
    case 'friend': return '友链管理';
    case 'system': return '系统全局设置';
    case 'user': return '用户管理';
    default: return '概览';
  }
});

// 检查登录状态并验证3天有效期
function checkLoginStatus() {
  const token = localStorage.getItem('token');
  const tokenTimestamp = localStorage.getItem('token_timestamp');
  
  if (token && tokenTimestamp) {
    const now = Date.now();
    const threeDays = 3 * 24 * 60 * 60 * 1000;
    if (now - parseInt(tokenTimestamp) > threeDays) {
      // Token 过期，清除并跳转到登录页
      logout();
      return false;
    }
    isLoggedIn.value = true;
    return true;
  } else if (token) {
    // 兼容旧版：有 token 但没有时间戳，设置时间戳
    localStorage.setItem('token_timestamp', Date.now().toString());
    isLoggedIn.value = true;
    return true;
  }
  isLoggedIn.value = false;
  return false;
}

// 未登录时自动跳转到登录页面
function redirectToLogin() {
  if (!isLoggedIn.value) {
    page.value = 'welcome';
  }
}

onMounted(() => {
  const loggedIn = checkLoginStatus();
  if (loggedIn) {
    // 即使我们从本地读取了缓存，这里依然会去后端拉取最新信息
    // 保证如果有其他设备登录导致数据变化，也能静默同步更新。
    fetchLastLoginInfo();
  } else {
    // 未登录时自动跳转到登录页面
    redirectToLogin();
  }
});

// 监听登录状态变化，自动跳转
watch(isLoggedIn, (newVal) => {
  if (!newVal) {
    redirectToLogin();
  }
});

async function fetchLastLoginInfo() {
  try {
    const res = await fetch('/api/users/me', { headers: { Authorization: `Bearer ${localStorage.getItem('token')}` } });
    if (res.ok) {
      const data = await res.json();
      
      // [优化核心 2]：服务端拉取到数据后，不但更新页面变量，还要同步存入 localStorage 持久化
      if (data.last_login_time) {
        lastLoginTime.value = data.last_login_time;
        localStorage.setItem('admin_last_login_time', data.last_login_time);
      }
      
      // 兼容后端可能返回的驼峰或下划线命名
      const ip = data.lastLoginIp || data.last_login_ip;
      if (ip) {
        lastLoginIp.value = ip;
        localStorage.setItem('admin_last_login_ip', ip);
      }
    }
  } catch (error) {
    console.error('获取用户信息失败:', error);
  }
}

async function handleLogin() {
  if (!username.value || !password.value) {
    loginError.value = '请输入用户名和密码';
    return;
  }
  
  loading.value = true;
  loginError.value = '';
  
  try {
    const response = await login(username.value, password.value);
    if (response.data.token) {
      localStorage.setItem('token', response.data.token);
      // 记录登录时间戳，用于3天有效期检查
      localStorage.setItem('token_timestamp', Date.now().toString());
      isLoggedIn.value = true;
      
      // [优化核心 3]：用户手动登录成功时，第一时间拦截到时间与IP并双向保存
      const time = response.data.lastLoginTime || response.data.last_login_time || '';
      const ip = response.data.lastLoginIp || response.data.last_login_ip || '';
      
      lastLoginTime.value = time;
      lastLoginIp.value = ip;
      
      if (time) localStorage.setItem('admin_last_login_time', time);
      if (ip) localStorage.setItem('admin_last_login_ip', ip);
    }
  } catch (error) {
    loginError.value = error.response?.data?.message || '登录失败，请检查用户名和密码';
  } finally {
    loading.value = false;
  }
}

function logout() {
  localStorage.removeItem('token');
  localStorage.removeItem('token_timestamp');
  
  // [优化核心 4]：退出登录时，为了保护隐私，一定要把本地缓存的IP和时间清空
  localStorage.removeItem('admin_last_login_time');
  localStorage.removeItem('admin_last_login_ip');
  lastLoginTime.value = '';
  lastLoginIp.value = '';
  
  isLoggedIn.value = false;
  username.value = '';
  password.value = '';
  loginError.value = '';
  page.value = 'welcome';
  // 自动跳转到登录页面
  redirectToLogin();
}

function goHome() {
  window.open('/', '_blank');
}
function toggleSider() {
  siderOpen.value = !siderOpen.value;
}
function closeSider() {
  siderOpen.value = false;
}
</script>

<style scoped>
/* Nav admin redesign: ink navy shell, lime accent, mobile-first touch targets */
.login-container,.admin-layout{
  --ink:#0c1628;--ink-2:#152642;--paper:#eef1f6;--card:#fff;--line:#dde3ec;
  --muted:#667085;--lime:#b7e356;--lime-soft:#eff7dc;--danger:#d92d20;
  font-family:"PingFang SC","Hiragino Sans GB","Microsoft YaHei",system-ui,-apple-system,"Segoe UI",sans-serif;
  color:var(--ink);
}
*{box-sizing:border-box}
.login-container{min-height:100dvh;display:flex;align-items:center;justify-content:center;padding:24px;
  background:radial-gradient(720px 420px at 85% -10%,rgba(183,227,86,.28),transparent 60%),radial-gradient(640px 520px at -10% 110%,rgba(45,90,160,.55),transparent 60%),var(--ink)}
.login-card{width:100%;max-width:420px;background:var(--card);border-radius:24px;padding:36px;box-shadow:0 24px 64px rgba(0,0,0,.35)}
.login-brand{display:flex;align-items:center;gap:9px;font-size:14px;font-weight:650;color:var(--muted);letter-spacing:.04em}
.login-brand::before{content:"";width:11px;height:11px;border-radius:50%;background:var(--lime);box-shadow:0 0 0 5px var(--lime-soft)}
.login-title{font-size:30px;line-height:1.2;font-weight:780;letter-spacing:-.02em;margin:18px 0 8px}
.login-subtitle{margin:0 0 26px;color:var(--muted);font-size:14px;line-height:1.6}
.login-form{display:flex;flex-direction:column;gap:14px}
.login-input{width:100%;height:52px;padding:0 16px;border:1px solid var(--line);border-radius:14px;background:#f8fafc;font-size:16px;color:var(--ink)}
.login-input:focus{outline:none;border-color:var(--ink);background:#fff;box-shadow:0 0 0 4px var(--lime-soft)}
.password-input-wrapper{position:relative}
.password-input{padding-right:52px}
.toggle-password{position:absolute;top:0;right:0;width:52px;height:52px;display:flex;align-items:center;justify-content:center;background:none;border:none;cursor:pointer}
.toggle-password svg{display:block}
.login-buttons{display:flex;gap:12px;margin-top:4px}
.back-btn,.login-btn{min-height:52px;border-radius:14px;font-size:16px;font-weight:650;cursor:pointer;transition:transform .15s,background .15s,border-color .15s}
.back-btn{flex:1;display:flex;align-items:center;justify-content:center;gap:8px;background:#fff;color:var(--ink);border:1px solid var(--line)}
.back-btn:hover{border-color:var(--ink)}
.login-btn{flex:1.4;background:var(--ink);color:#fff;border:1px solid var(--ink)}
.login-btn:hover:not(:disabled){background:var(--ink-2);transform:translateY(-1px)}
.login-btn:disabled{opacity:.55;cursor:not-allowed}
.login-error{margin:0;color:var(--danger);font-size:14px;text-align:center}

.admin-layout{display:flex;min-height:100dvh;background:var(--paper)}
.admin-sider{position:fixed;inset:0 auto 0 0;width:216px;height:100dvh;z-index:200;background:var(--ink);color:#dbe4f2;
  display:flex;flex-direction:column;padding:26px 14px 20px;overflow-y:auto}
.logo{display:flex;align-items:center;gap:10px;padding:2px 12px 24px;font-size:21px;font-weight:780;letter-spacing:-.01em;color:#fff;cursor:pointer;user-select:none}
.logo::before{content:"";width:11px;height:11px;border-radius:50%;background:var(--lime);box-shadow:0 0 0 5px rgba(183,227,86,.18);flex-shrink:0}
.logo small{display:block;font-size:12px;font-weight:550;color:#8fa3bf;margin-top:3px;letter-spacing:.02em}
.menu-list{list-style:none;margin:0;padding:0;display:flex;flex-direction:column;gap:4px}
.menu-list li{padding:13px 16px;border-radius:12px;cursor:pointer;font-size:15.5px;color:#c3d0e4;transition:background .15s,color .15s}
.menu-list li:hover{background:rgba(255,255,255,.08);color:#fff}
.menu-list li.active{background:var(--lime);color:var(--ink);font-weight:720}
.sider-overlay{display:none}
.admin-main{flex:1;min-width:0;margin-left:216px;padding-top:64px;display:flex;flex-direction:column}
.admin-header{position:fixed;top:0;left:216px;right:0;height:64px;z-index:150;display:flex;align-items:center;gap:12px;
  padding:0 24px;background:rgba(238,241,246,.88);backdrop-filter:blur(14px);border-bottom:1px solid var(--line)}
.menu-toggle{display:none}
.header-title{flex:1;min-width:0;font-size:20px;font-weight:740;letter-spacing:-.01em;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.header-actions{display:flex;align-items:center;gap:10px}
.home-icon{width:42px;height:42px;display:flex;align-items:center;justify-content:center;border-radius:12px;cursor:pointer;background:#fff;border:1px solid var(--line)}
.home-icon:hover{border-color:var(--ink)}
.btn.logout-btn{min-height:42px;padding:0 16px;border-radius:12px;border:1px solid var(--line);background:#fff;color:var(--danger);font-size:14.5px;font-weight:650;cursor:pointer}
.btn.logout-btn:hover{background:#fef3f2;border-color:#f5c6c0}
.admin-content{flex:1;width:100%;max-width:1280px;margin:0 auto;padding:24px}
.admin-footer{padding:8px 24px 26px;text-align:center}
.admin-copyright{margin:0;color:var(--muted);font-size:13px}
.footer-link{color:var(--muted)}

.welcome-page{width:100%;max-width:980px;margin:8px auto 0}
.welcome-title{font-size:30px;font-weight:780;letter-spacing:-.02em;margin:0 0 8px}
.welcome-subtitle{margin:0 0 26px;color:var(--muted);font-size:15px;line-height:1.65}
.welcome-cards{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:16px;margin-bottom:16px}
.welcome-card{background:var(--card);border:1px solid var(--line);border-radius:20px;padding:24px}
.welcome-icon{width:48px;height:48px;border-radius:14px;background:var(--lime-soft);display:flex;align-items:center;justify-content:center;margin-bottom:16px}
.welcome-label{color:var(--muted);font-size:14px;margin-bottom:6px}
.welcome-value{font-size:27px;font-weight:740;letter-spacing:-.01em;word-break:break-all}
.quick-grid{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:16px}
.quick-card{text-align:left;background:var(--card);border:1px solid var(--line);border-radius:20px;padding:20px;cursor:pointer;font:inherit;color:var(--ink);transition:border-color .15s,transform .15s}
.quick-card:hover{border-color:var(--ink);transform:translateY(-2px)}
.quick-card strong{display:block;font-size:17px;margin-bottom:6px}
.quick-card span{color:var(--muted);font-size:13.5px;line-height:1.55}

@media (max-width:820px){
  .admin-sider{width:min(78vw,280px);transform:translateX(-105%);transition:transform .28s ease}
  .admin-sider.open{transform:translateX(0);box-shadow:24px 0 48px rgba(12,22,40,.28)}
  .sider-overlay{display:block;position:fixed;inset:0;z-index:190;background:rgba(12,22,40,.52);backdrop-filter:blur(2px)}
  .admin-main{margin-left:0;padding-top:58px}
  .admin-header{left:0;height:58px;padding:0 12px}
  .menu-toggle{display:flex;align-items:center;justify-content:center;width:44px;height:44px;flex-shrink:0;
    background:#fff;border:1px solid var(--line);border-radius:12px;font-size:22px;line-height:1;color:var(--ink);cursor:pointer}
  .header-title{font-size:17.5px}
  .home-icon{width:44px;height:44px}
  .btn.logout-btn{min-height:44px;padding:0 12px;font-size:14px}
  .admin-content{padding:16px 12px 24px}
  .welcome-title{font-size:24px}
  .welcome-cards{grid-template-columns:1fr;gap:12px}
  .welcome-card{padding:20px}
  .welcome-value{font-size:23px}
  .quick-grid{grid-template-columns:repeat(2,minmax(0,1fr));gap:12px}
  .quick-card{padding:16px;border-radius:16px}
  .login-container{padding:16px}
  .login-card{padding:28px 22px;border-radius:22px}
  .login-title{font-size:27px}
}
@media (max-width:380px){
  .quick-grid{grid-template-columns:1fr}
  .login-buttons{flex-direction:column-reverse}
  .back-btn,.login-btn{width:100%}
}
@media (prefers-reduced-motion:reduce){*{transition:none!important}}
</style>

<template>
  <div class="card-manage">
    <div class="card-header">
      <div class="header-content">
        <h2 class="page-title">网站卡片</h2>
        <p class="page-subtitle">添加、搜索、排序和批量整理你的网站；添加时可直接填写网站描述。</p>
      </div>
      
      <div class="search-bar">
        <div class="search-input-wrapper">
          <svg class="search-icon" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
            <circle cx="11" cy="11" r="8"/>
            <path d="M21 21l-4.35-4.35"/>
          </svg>
          <input 
            v-model="searchQuery" 
            placeholder="搜索卡片标题、网址或描述..." 
            class="search-input"
            @keydown.enter="handleSearch"
          />
          <button v-if="searchQuery" class="clear-btn" @click="clearSearch">
            <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
              <path d="M18 6L6 18M6 6l12 12"/>
            </svg>
          </button>
        </div>
        <button class="btn search-btn" @click="handleSearch" :disabled="isSearching">
          <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
            <circle cx="11" cy="11" r="8"/>
            <path d="M21 21l-4.35-4.35"/>
          </svg>
          {{ isSearching ? '搜索中...' : '搜索' }}
        </button>
      </div>
      
      <div v-if="showSearchResults" class="search-result-tip">
        <span>找到 {{ searchResults.length }} 个结果</span>
        <button class="clear-search-btn" @click="clearSearch">清除搜索</button>
      </div>
    </div>

    <div v-if="selectedCards.size > 0" class="batch-operations">
      <div class="batch-info">
        <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
          <path d="M9 11l3 3L22 4"/>
          <path d="M21 12v7a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h11"/>
        </svg>
        <span>已选择 <strong>{{ selectedCards.size }}</strong> 张卡片</span>
        <button class="btn-cancel-select" @click="clearSelection" title="取消选择">
          <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
            <path d="M18 6L6 18M6 6l12 12"/>
          </svg>
          取消选择
        </button>
      </div>
      <div class="batch-actions">
        <button class="btn btn-move" @click="showMoveModal = true">
          <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
            <path d="M5 9l-3 3 3 3M9 5l3-3 3 3M15 19l-3 3-3-3M19 9l3 3-3 3M2 12h20M12 2v20"/>
          </svg>
          批量移动
        </button>
        <button class="btn btn-danger" @click="handleBatchDelete">
          <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
            <path d="M3 6h18M8 6V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6"/>
          </svg>
          批量删除
        </button>
      </div>
    </div>

    <div v-if="!showSearchResults" class="card-filter-add">
      <div class="filter-row">
        <select v-model="selectedMenuId" class="input narrow" @change="onMenuChange">
          <option v-for="menu in menus" :value="menu.id" :key="menu.id">{{ menu.name }}</option>
        </select>
        <select v-model="selectedSubMenuId" class="input narrow" @change="onSubMenuChange">
          <option value="">主菜单</option>
          <option v-for="subMenu in currentSubMenus" :value="subMenu.id" :key="subMenu.id">{{ subMenu.name }}</option>
        </select>
      </div>
      <div class="add-row">
        <input v-model="newCardTitle" placeholder="网站标题（留空自动解析）" class="input flex-input" @keydown.enter="addCard" />
        <input v-model="newCardUrl" placeholder="网站链接" inputmode="url" class="input flex-input" @blur="autoParseNewCard" @keydown.enter="addCard" />
        <input v-model="newCardLogo" placeholder="Logo 链接（留空自动解析）" inputmode="url" class="input flex-input" @keydown.enter="addCard" />
        <input v-model="newCardDesc" placeholder="网站描述（可选，如：AI 对话工具）" maxlength="200" class="input flex-input" @keydown.enter="addCard" />
        <button class="btn btn-add-fixed" @click="addCard" :disabled="isParsing">
          <svg v-if="!isParsing" width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
            <path d="M12 5v14M5 12h14"/>
          </svg>
          <svg v-else width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" class="spin">
            <circle cx="12" cy="12" r="10"/><path d="M12 6v6l4 2"/>
          </svg>
          {{ isParsing ? '解析中...' : '添加卡片' }}
        </button>
      </div>
      <p v-if="parseError" class="parse-tip error">{{ parseError }}</p>
      <p v-if="parseSuccess" class="parse-tip success">{{ parseSuccess }}</p>
    </div>

    <div class="card-card">
      <table class="card-table" :class="{ 'with-menu': showSearchResults }">
        <thead>
          <tr>
            <th style="width: 40px; text-align: center;">
              <button class="checkbox-btn" @click="toggleAllSelection" :title="isAllSelected ? '取消全选' : '全选'">
                <svg v-if="isAllSelected" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="#4d7c0f" stroke-width="2">
                  <rect x="3" y="3" width="18" height="18" rx="2"/>
                  <path d="M9 12l2 2 4-4"/>
                </svg>
                <svg v-else width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="#999" stroke-width="2">
                  <rect x="3" y="3" width="18" height="18" rx="2"/>
                </svg>
              </button>
            </th>
            <th style="width: 50px; text-align: center;">排序</th>
            <th style="width: 20%;">标题</th>
            <th style="width: 25%;">Logo</th>
            <th style="width: 25%;">网址</th>
            <th style="width: 20%;">描述</th>
            <th v-if="showSearchResults" style="width: 15%;">所属菜单</th>
            <th style="width: 70px; text-align: center;">操作</th>
          </tr>
        </thead>
        
        <draggable 
          v-model="displayCards" 
          tag="tbody" 
          item-key="id" 
          handle=".drag-handle"
          ghost-class="ghost"
          animation="200"
          :force-fallback="true" 
          :scroll="true"
          :scroll-sensitivity="100"
          :scroll-speed="20"
          @end="onDragEnd"
        >
          <template #item="{ element }">
            <tr :class="{ 'selected-row': selectedCards.has(element.id) }">
              <td class="checkbox-cell col-check">
                <button class="checkbox-btn" @click="toggleCardSelection(element.id)">
                  <svg v-if="selectedCards.has(element.id)" width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="#4d7c0f" stroke-width="2">
                    <rect x="3" y="3" width="18" height="18" rx="2"/>
                    <path d="M9 12l2 2 4-4"/>
                  </svg>
                  <svg v-else width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="#ccc" stroke-width="2">
                    <rect x="3" y="3" width="18" height="18" rx="2"/>
                  </svg>
                </button>
              </td>
              <td class="drag-handle col-drag" title="按住此处拖动进行排序">
                <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="#999" stroke-width="2">
                  <path d="M3 6h18M3 12h18M3 18h18"/>
                </svg>
              </td>
              <td class="col-title">
                <div class="card-title-cell">
                  <input v-model="element.title" @blur="updateCard(element)" class="table-input" placeholder="输入标题" />
                </div>
              </td>
              <td class="col-logo" data-label="Logo">
                <div class="logo-cell">
                  <img :src="getLogo(element)" class="logo-preview" @error="handleLogoError" />
                  <input v-model="element.logo_url" @blur="updateCard(element)" class="table-input logo-input" placeholder="Logo链接" />
                </div>
              </td>
              <td class="col-url" data-label="网址"><input v-model="element.url" @blur="updateCard(element)" class="table-input" placeholder="网页链接" /></td>
              <td class="col-desc" data-label="描述"><input v-model="element.desc" @blur="updateCard(element)" class="table-input" placeholder="描述（可选）" /></td>
              <td v-if="showSearchResults" class="col-menu" data-label="所属菜单">
                <span class="menu-tag">
                  {{ element.menu_name }}
                  <span v-if="element.sub_menu_name"> / {{ element.sub_menu_name }}</span>
                </span>
              </td>
              <td class="col-actions" style="text-align: center;">
                <button class="btn btn-danger btn-icon" @click="deleteCard(element.id)" title="删除">
                  <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
                    <path d="M3 6h18M8 6V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6"/>
                    <path d="M10 11v6M14 11v6"/>
                  </svg>
                </button>
              </td>
            </tr>
          </template>
        </draggable>
      </table>
      
      <div v-if="displayCards.length === 0 && !loading" class="empty-state">
        <svg width="48" height="48" viewBox="0 0 24 24" fill="none" stroke="#ccc" stroke-width="1.5">
          <path d="M3 7v10a2 2 0 002 2h14a2 2 0 002-2V9a2 2 0 00-2-2h-6l-2-2H5a2 2 0 00-2 2z"/>
        </svg>
        <p>{{ showSearchResults ? '没有找到匹配的卡片' : '暂无卡片' }}</p>
      </div>
    </div>

    <div v-if="showMoveModal" class="modal-overlay" @click.self="showMoveModal = false">
      <div class="modal">
        <div class="modal-header">
          <h3>批量移动卡片</h3>
          <button class="modal-close" @click="showMoveModal = false">
            <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2">
              <path d="M18 6L6 18M6 6l12 12"/>
            </svg>
          </button>
        </div>
        <div class="modal-body">
          <div class="form-group">
            <label>选择目标主菜单</label>
            <select v-model="targetMenuId" class="input">
              <option value="">请选择主菜单</option>
              <option v-for="menu in menus" :value="menu.id" :key="menu.id">{{ menu.name }}</option>
            </select>
          </div>
          <div v-if="targetSubMenus.length > 0" class="form-group">
            <label>选择目标子菜单（可选）</label>
            <select v-model="targetSubMenuId" class="input">
              <option value="">主菜单（不选择子菜单）</option>
              <option v-for="sub in targetSubMenus" :value="sub.id" :key="sub.id">{{ sub.name }}</option>
            </select>
          </div>
          <div class="move-preview">
            <p>将移动 <strong>{{ selectedCards.size }}</strong> 张卡片到</p>
            <p v-if="targetMenuId" class="target-preview">
              「{{ getMenuName(targetMenuId) }}」
              <span v-if="targetSubMenuId"> / {{ getSubMenuName(targetSubMenuId) }}</span>
            </p>
          </div>
        </div>
        <div class="modal-footer">
          <button class="btn btn-secondary" @click="showMoveModal = false">取消</button>
          <button class="btn btn-primary" @click="handleBatchMove" :disabled="!targetMenuId">确认移动</button>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, onMounted, watch, computed } from 'vue';
import draggable from 'vuedraggable';
import { getMenus, getCards, addCard as apiAddCard, updateCard as apiUpdateCard, deleteCard as apiDeleteCard, updateCardOrder, searchCards, batchMoveCards, batchDeleteCards, parseLink } from '../../api';

// Vue 数据状态定义
const menus = ref([]);
const cards = ref([]);
const selectedMenuId = ref();
const selectedSubMenuId = ref('');
const newCardTitle = ref('');
const newCardUrl = ref('');
const newCardLogo = ref('');
const newCardDesc = ref('');
const loading = ref(false);
const isParsing = ref(false);
const parseError = ref('');
const parseSuccess = ref('');

const searchQuery = ref('');
const searchResults = ref([]);
const isSearching = ref(false);
const showSearchResults = ref(false);

const selectedCards = ref(new Set());
const showMoveModal = ref(false);
const targetMenuId = ref(null);
const targetSubMenuId = ref(null);

const currentSubMenus = computed(() => {
  if (!selectedMenuId.value) return [];
  const menu = menus.value.find(m => m.id === selectedMenuId.value);
  return menu?.subMenus || [];
});

const targetSubMenus = computed(() => {
  if (!targetMenuId.value) return [];
  const menu = menus.value.find(m => m.id === targetMenuId.value);
  return menu?.subMenus || [];
});

const displayCards = computed({
  get: () => showSearchResults.value ? searchResults.value : cards.value,
  set: (val) => {
    if (showSearchResults.value) { searchResults.value = val; } else { cards.value = val; }
  }
});

const isAllSelected = computed(() => {
  return displayCards.value.length > 0 && selectedCards.value.size === displayCards.value.length;
});

// 页面加载完成时请求数据
onMounted(async () => {
  const res = await getMenus();
  menus.value = res.data;
  if (menus.value.length) {
    selectedMenuId.value = menus.value[0].id;
    selectedSubMenuId.value = '';
  }
});

watch(selectedMenuId, () => { selectedSubMenuId.value = ''; loadCards(); });
watch(selectedSubMenuId, loadCards);

function onMenuChange() { selectedSubMenuId.value = ''; }
function onSubMenuChange() { loadCards(); }

async function loadCards() {
  if (!selectedMenuId.value) return;
  loading.value = true;
  const res = await getCards(selectedMenuId.value, selectedSubMenuId.value || null);
  cards.value = res.data;
  selectedCards.value = new Set();
  loading.value = false;
}

async function handleSearch() {
  if (!searchQuery.value.trim()) { clearSearch(); return; }
  isSearching.value = true;
  try {
    const res = await searchCards(searchQuery.value);
    searchResults.value = res.data || [];
    showSearchResults.value = true;
    selectedCards.value = new Set();
  } catch (err) { console.error('搜索失败:', err); } finally { isSearching.value = false; }
}

function clearSearch() { searchQuery.value = ''; showSearchResults.value = false; searchResults.value = []; }

function toggleCardSelection(cardId) {
  const newSet = new Set(selectedCards.value);
  if (newSet.has(cardId)) { newSet.delete(cardId); } else { newSet.add(cardId); }
  selectedCards.value = newSet;
}

function toggleAllSelection() {
  if (isAllSelected.value) { selectedCards.value = new Set(); } else { selectedCards.value = new Set(displayCards.value.map(c => c.id)); }
}
function clearSelection() { selectedCards.value = new Set(); }

function getLogo(card) {
  if (card.custom_logo_path) { return '/uploads/' + card.custom_logo_path; }
  if (card.logo_url) { return card.logo_url; }
  try { const url = new URL(card.url); return url.origin + '/favicon.ico'; } catch { return '/default-favicon.png'; }
}
function handleLogoError(e) { e.target.src = '/default-favicon.png'; }

function getMenuName(menuId) {
  const menu = menus.value.find(m => m.id === menuId); return menu?.name || '';
}
function getSubMenuName(subMenuId) {
  for (const menu of menus.value) {
    const sub = menu.subMenus?.find(s => s.id === subMenuId);
    if (sub) return sub.name;
  }
  return '';
}

async function addCard() {
  if (!newCardUrl.value.trim()) { parseError.value = '请先填写网站链接'; return; }
  await apiAddCard({ menu_id: selectedMenuId.value, sub_menu_id: selectedSubMenuId.value || null, title: newCardTitle.value.trim(), url: newCardUrl.value.trim(), logo_url: newCardLogo.value.trim(), desc: newCardDesc.value.trim() });
  newCardTitle.value = ''; newCardUrl.value = ''; newCardLogo.value = ''; newCardDesc.value = ''; parseError.value = ''; parseSuccess.value = ''; loadCards();
}

async function autoParseNewCard() {
  if (!newCardUrl.value.trim()) return;
  if (newCardTitle.value.trim() && newCardLogo.value.trim() && newCardDesc.value.trim()) return;
  isParsing.value = true; parseError.value = ''; parseSuccess.value = '';
  try {
    const res = await parseLink(newCardUrl.value.trim());
    if (res.data.success) {
      if (!newCardTitle.value.trim() && res.data.title) newCardTitle.value = res.data.title;
      if (!newCardLogo.value.trim() && res.data.icon) newCardLogo.value = res.data.icon;
      if (!newCardDesc.value.trim() && (res.data.desc || res.data.description)) newCardDesc.value = res.data.desc || res.data.description;
      parseSuccess.value = res.data.message || '已自动填充';
      setTimeout(() => { parseSuccess.value = ''; }, 3000);
    } else {
      if (!newCardLogo.value.trim() && res.data.icon) newCardLogo.value = res.data.icon;
      parseError.value = res.data.message || '自动解析失败，请手动填写';
      setTimeout(() => { parseError.value = ''; }, 5000);
    }
  } catch (err) {
    parseError.value = '网络错误，自动解析失败'; setTimeout(() => { parseError.value = ''; }, 5000);
  } finally { isParsing.value = false; }
}

async function updateCard(card) {
  await apiUpdateCard(card.id, { menu_id: card.menu_id, sub_menu_id: card.sub_menu_id, title: card.title, url: card.url, logo_url: card.logo_url, desc: card.desc, order: card.order });
}

async function deleteCard(id) {
  await apiDeleteCard(id);
  if (showSearchResults.value) { handleSearch(); } else { loadCards(); }
}

async function onDragEnd() {
  const sortedIds = cards.value.map(card => card.id);
  try { await updateCardOrder({ sortedIds }); } catch (error) { console.error('排序保存失败', error); alert('排序保存失败，请刷新页面重试'); }
}

async function handleBatchMove() {
  if (selectedCards.value.size === 0 || !targetMenuId.value) return;
  try {
    const res = await batchMoveCards(Array.from(selectedCards.value), targetMenuId.value, targetSubMenuId.value || null);
    alert(res.message || '移动成功'); showMoveModal.value = false; selectedCards.value = new Set(); targetMenuId.value = null; targetSubMenuId.value = null;
    if (showSearchResults.value) { handleSearch(); } else { loadCards(); }
  } catch (err) { console.error('移动失败:', err); alert('移动失败'); }
}

async function handleBatchDelete() {
  if (selectedCards.value.size === 0) return;
  if (!confirm(`确定要删除选中的 ${selectedCards.value.size} 张卡片吗？`)) return;
  try {
    const res = await batchDeleteCards(Array.from(selectedCards.value));
    alert(res.message || '删除成功'); selectedCards.value = new Set();
    if (showSearchResults.value) { handleSearch(); } else { loadCards(); }
  } catch (err) { console.error('删除失败:', err); alert('删除失败'); }
}
</script>

<style scoped>
/* Card management redesign: ink panel header, lime accent, table becomes cards on mobile */
.card-manage{--ink:#0c1628;--ink-2:#152642;--line:#dde3ec;--muted:#667085;--lime:#b7e356;--lime-soft:#eff7dc;--danger:#d92d20;
  width:100%;max-width:1200px;margin:0 auto;display:flex;flex-direction:column;gap:16px;
  font-family:"PingFang SC","Hiragino Sans GB","Microsoft YaHei",system-ui,-apple-system,"Segoe UI",sans-serif;color:var(--ink)}
*{box-sizing:border-box}
.card-header{background:radial-gradient(520px 240px at 92% -30%,rgba(183,227,86,.32),transparent 62%),var(--ink);
  border-radius:22px;padding:24px;color:#fff}
.page-title{font-size:22px;font-weight:760;letter-spacing:-.015em;margin:0 0 6px}
.page-subtitle{margin:0 0 20px;color:#aebdd2;font-size:14px;line-height:1.6}
.search-bar{display:flex;gap:10px;max-width:640px}
.search-input-wrapper{position:relative;flex:1;min-width:0}
.search-icon{position:absolute;left:14px;top:50%;transform:translateY(-50%);color:#93a5bf;pointer-events:none}
.search-input{width:100%;height:50px;padding:0 42px 0 42px;border-radius:14px;border:1px solid rgba(255,255,255,.22);
  background:rgba(255,255,255,.09);color:#fff;font-size:15.5px}
.search-input::placeholder{color:#93a5bf}
.search-input:focus{outline:none;border-color:var(--lime);background:rgba(255,255,255,.14);box-shadow:0 0 0 4px rgba(183,227,86,.18)}
.clear-btn{position:absolute;right:6px;top:50%;transform:translateY(-50%);width:38px;height:38px;background:none;border:none;color:#c3d0e4;cursor:pointer;display:flex;align-items:center;justify-content:center}
.card-header .search-btn{background:var(--lime);color:var(--ink);font-weight:720;flex-shrink:0}
.card-header .search-btn:hover:not(:disabled){background:#c6ec7d}
.search-result-tip{display:flex;align-items:center;gap:12px;margin-top:14px;font-size:14px;color:#dbe4f2}
.clear-search-btn{background:none;border:none;color:var(--lime);text-decoration:underline;cursor:pointer;font-size:14px;padding:6px 2px}

.batch-operations{background:var(--lime-soft);border:1px solid #d3e8a8;border-radius:16px;padding:14px 16px;
  display:flex;align-items:center;justify-content:space-between;gap:14px;flex-wrap:wrap}
.batch-info{display:flex;align-items:center;gap:9px;font-size:15px;flex-wrap:wrap}
.btn-cancel-select{background:#fff;border:1px solid #b9d67e;color:var(--ink);min-height:38px;padding:0 12px;border-radius:10px;cursor:pointer;font-size:13.5px;display:inline-flex;align-items:center;gap:5px}
.batch-actions{display:flex;gap:10px}
.btn-move{background:var(--ink);color:#fff}

.card-filter-add{background:#fff;border:1px solid var(--line);border-radius:20px;padding:18px}
.filter-row{display:flex;gap:10px;margin-bottom:12px}
.filter-row .input{flex:0 1 220px;min-width:0}
.add-row{display:grid;grid-template-columns:minmax(130px,1fr) minmax(170px,1.25fr) minmax(130px,1fr) minmax(170px,1.25fr) auto;gap:10px;align-items:stretch}
.input{width:100%;height:50px;padding:0 14px;border-radius:13px;border:1px solid var(--line);background:#f8fafc;
  font-size:15px;color:var(--ink);transition:border-color .15s,box-shadow .15s,background .15s}
.input::placeholder{color:#98a2b3}
.input:focus{outline:none;border-color:var(--ink);background:#fff;box-shadow:0 0 0 4px var(--lime-soft)}
.btn-add-fixed{background:var(--ink);color:#fff;white-space:nowrap;padding:0 20px;font-weight:700}
.btn-add-fixed svg{color:var(--lime)}
.parse-tip{font-size:13.5px;margin:12px 0 0;padding:10px 14px;border-radius:11px}
.parse-tip.success{background:var(--lime-soft);color:#3f6212}
.parse-tip.error{background:#fef3f2;color:var(--danger)}
.spin{animation:spin 1s linear infinite}
@keyframes spin{to{transform:rotate(360deg)}}

.card-card{background:#fff;border:1px solid var(--line);border-radius:20px;overflow:hidden}
.card-table{width:100%;border-collapse:collapse}
.card-table th,.card-table td{padding:11px 12px;text-align:left;border-bottom:1px solid #edf0f5;vertical-align:middle}
.card-table thead th{background:#f8fafc;color:var(--muted);font-size:12.5px;font-weight:650;letter-spacing:.02em}
.card-table tbody tr{transition:background .12s}
.card-table tbody tr:hover{background:#fbfcfe}
.card-table tbody tr:last-child td{border-bottom:none}
.selected-row{background:var(--lime-soft)!important}
.drag-handle{cursor:grab;text-align:center;color:#98a2b3;user-select:none;-webkit-user-select:none;touch-action:none}
.drag-handle:active{cursor:grabbing}
.ghost,.sortable-drag,.sortable-chosen{opacity:.55;background:#f3f6ea!important;user-select:none!important;-webkit-user-select:none!important}
.checkbox-cell{text-align:center}
.checkbox-btn{background:none;border:none;cursor:pointer;padding:6px;display:inline-flex;align-items:center;justify-content:center;border-radius:9px}
.menu-tag{background:#eef2f7;color:#475467;padding:4px 9px;border-radius:999px;font-size:12.5px;white-space:nowrap}
.table-input{width:100%;height:42px;padding:0 11px;border-radius:10px;border:1px solid transparent;background:transparent;
  color:var(--ink);font-size:14.5px;transition:border-color .15s,background .15s,box-shadow .15s}
.table-input:hover{border-color:var(--line)}
.table-input:focus{outline:none;border-color:var(--ink);background:#fff;box-shadow:0 0 0 3px var(--lime-soft)}
.logo-cell{display:flex;align-items:center;gap:9px}
.logo-preview{width:34px;height:34px;border-radius:9px;object-fit:contain;background:#f3f6ea;border:1px solid var(--line);flex-shrink:0}
.logo-input{flex:1;min-width:0}
.empty-state{padding:56px 20px;text-align:center;color:#98a2b3}
.empty-state p{margin:12px 0 0;font-size:15px}

.btn{min-height:50px;padding:0 18px;border:none;border-radius:13px;background:var(--ink);color:#fff;cursor:pointer;
  font-weight:650;font-size:15px;display:inline-flex;align-items:center;justify-content:center;gap:7px;transition:background .15s,transform .15s,opacity .15s}
.btn:hover:not(:disabled){background:var(--ink-2)}
.btn:disabled{opacity:.55;cursor:not-allowed}
.btn-icon{width:40px;height:40px;min-height:40px;padding:0;border-radius:11px}
.btn-danger{background:#fef3f2;color:var(--danger)}
.btn-danger:hover:not(:disabled){background:var(--danger);color:#fff}
.btn-secondary{background:#eef2f7;color:var(--ink)}
.btn-secondary:hover:not(:disabled){background:#e2e8f2}
.btn-primary{background:var(--ink);color:#fff}

.modal-overlay{position:fixed;inset:0;background:rgba(12,22,40,.56);backdrop-filter:blur(3px);display:flex;align-items:center;justify-content:center;z-index:9999;padding:20px}
.modal{background:#fff;border-radius:22px;width:100%;max-width:440px;max-height:92dvh;overflow-y:auto;box-shadow:0 24px 56px rgba(12,22,40,.32)}
.modal-header{display:flex;align-items:center;justify-content:space-between;padding:20px 22px 6px}
.modal-header h3{margin:0;font-size:19px;font-weight:740}
.modal-close{width:40px;height:40px;background:#f2f4f7;border:none;border-radius:11px;cursor:pointer;color:#475467;display:flex;align-items:center;justify-content:center}
.modal-body{padding:16px 22px}
.form-group{margin-bottom:16px}
.form-group label{display:block;font-size:14px;font-weight:600;margin-bottom:7px}
.move-preview{background:#f8fafc;border:1px solid var(--line);border-radius:13px;padding:13px 15px}
.move-preview p{margin:0;font-size:14.5px;color:var(--muted)}
.move-preview .target-preview{margin-top:5px;font-weight:700;color:var(--ink)}
.modal-footer{display:flex;gap:11px;padding:6px 22px 22px}
.modal-footer .btn{flex:1}

@media (max-width:1080px){
  .add-row{grid-template-columns:repeat(2,minmax(0,1fr))}
  .btn-add-fixed{grid-column:1/-1}
}
@media (max-width:768px){
  .card-manage{gap:12px}
  .card-header{border-radius:18px;padding:19px 16px}
  .page-title{font-size:19px}
  .page-subtitle{font-size:13.5px;margin-bottom:16px}
  .search-bar{max-width:none}
  .search-input{height:52px;font-size:16px}
  .search-btn{min-height:52px;padding:0 16px}
  .card-filter-add{border-radius:18px;padding:14px}
  .filter-row .input{flex:1}
  .add-row{grid-template-columns:1fr;gap:10px}
  .input{height:52px;font-size:16px}
  .btn-add-fixed{min-height:54px;font-size:16px}
  .batch-operations{flex-direction:column;align-items:stretch}
  .batch-actions{display:grid;grid-template-columns:1fr 1fr}
  .batch-actions .btn{min-height:50px;padding:0 10px}

  /* Table becomes editable cards */
  .card-card{background:transparent;border:none;border-radius:0;overflow:visible}
  .card-table,.card-table tbody{display:block;width:100%}
  .card-table thead{display:none}
  .card-table tbody tr{display:grid;gap:10px;background:#fff;border:1px solid var(--line);border-radius:18px;
    padding:12px;margin-bottom:12px;grid-template-columns:44px 44px minmax(0,1fr) 44px;
    grid-template-areas:"check drag title actions" "logo logo logo logo" "url url url url" "desc desc desc desc"}
  .card-table.with-menu tbody tr{grid-template-areas:"check drag title actions" "logo logo logo logo" "url url url url" "desc desc desc desc" "menu menu menu menu"}
  .card-table td{display:block;min-width:0;padding:0;border-bottom:none}
  .col-check{grid-area:check;display:flex!important;align-items:center;justify-content:center}
  .col-drag{grid-area:drag;display:flex!important;align-items:center;justify-content:center;min-height:48px}
  .col-title{grid-area:title}
  .col-logo{grid-area:logo}
  .col-url{grid-area:url}
  .col-desc{grid-area:desc}
  .col-menu{grid-area:menu}
  .col-actions{grid-area:actions;display:flex!important;align-items:center;justify-content:center}
  .col-logo::before,.col-url::before,.col-desc::before,.col-menu::before{
    content:attr(data-label);display:block;font-size:12px;font-weight:600;color:var(--muted);margin:2px 0 5px 2px}
  .checkbox-btn{width:44px;height:44px;padding:0}
  .table-input{height:48px;font-size:16px;border-color:var(--line);background:#f8fafc;padding:0 13px}
  .col-title .table-input{font-size:16.5px;font-weight:680;background:#fff;border-color:transparent;padding:0 6px}
  .col-title .table-input:focus{border-color:var(--ink);padding:0 12px}
  .logo-preview{width:40px;height:40px}
  .btn-icon{width:44px;height:44px;min-height:44px}
  .empty-state{background:#fff;border:1px solid var(--line);border-radius:18px}

  .modal-overlay{align-items:flex-end;padding:0}
  .modal{max-width:none;border-radius:22px 22px 0 0;padding-bottom:env(safe-area-inset-bottom)}
  .modal-footer .btn{min-height:52px}
}
@media (prefers-reduced-motion:reduce){*{transition:none!important;animation:none!important}}
</style>

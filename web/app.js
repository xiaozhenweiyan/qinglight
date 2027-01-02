/* 轻light 网页版主程序：五项导航、首页即时识别、目录、搜索、设置、个人与原生能力降级 */
'use strict';

const NAV_ITEMS = [
  { id: 'search', label: '搜索', icon: 'search' },
  { id: 'surf', label: '冲浪', icon: 'atom' },
  { id: 'tools', label: '工具', icon: 'squares' },
  { id: 'settings', label: '设置', icon: 'gear' },
  { id: 'account', label: '个人', icon: 'user' },
];
const PAGE_TITLES = { search: '搜索', surf: '冲浪', tools: '轻light', recent: '最近', settings: '设置', account: '个人' };
const SAMPLE_GROUPS = [
  [['clock', '1766769312', '1766769312'], ['drop', '#B54D08', '#B54D08'], ['braces', '{"name":"light"}', '{"name":"light","local":true}']],
  [['clock', '1700000000', '1700000000'], ['drop', '#3A7BD5', '#3A7BD5'], ['braces', '{"ok":true}', '{"ok":true,"from":"light"}']],
  [['clock', '1767225600', '1767225600'], ['drop', '#1E7E43', '#1E7E43'], ['braces', '[1,2,3]', '[1,2,3]']],
];
const AVATAR_CHOICES = ['atom', 'drop', 'compass', 'sun', 'moon', 'bolt', 'hex', 'sparkText'];

function renderTopbar() {
  const bar = document.getElementById('topbar');
  const home = STATE.page === 'tools';
  bar.className = 'topbar' + (home ? ' home' : '');
  const brand = `<div class="brand"><span class="brand-text">轻light</span>
    <svg class="brand-stroke" viewBox="0 0 120 12" aria-hidden="true"><path d="M2 9 C28 14, 72 13, 118 3"/></svg></div>`;
  if (home) {
    bar.innerHTML = `${brand}
      <nav class="desktop-nav" aria-label="主导航">${NAV_ITEMS.map(n =>
        `<button type="button" class="dn-item${STATE.page === n.id ? ' active' : ''}" data-nav="${n.id}">${ico(n.icon, 17)}${n.label}</button>`
      ).join('')}</nav>
      <button type="button" class="icon-btn accent home-search" data-nav="search" aria-label="搜索">${ico('search', 20)}</button>`;
    return;
  }
  bar.innerHTML = `
    ${brand}
    <nav class="desktop-nav" aria-label="主导航">${NAV_ITEMS.map(n =>
      `<button type="button" class="dn-item${(STATE.page === n.id || (STATE.page === 'recent' && n.id === 'tools')) ? ' active' : ''}" data-nav="${n.id}">${ico(n.icon, 17)}${n.label}</button>`
    ).join('')}</nav>
    <div class="top-title">${PAGE_TITLES[STATE.page] || '轻light'}</div>
    <div style="display:flex;align-items:center;gap:6px">
      <span class="top-badge">网页版 · 本地计算</span>
      ${STATE.page !== 'search' ? `<button type="button" class="icon-btn accent" data-nav="search" aria-label="搜索">${ico('search', 19)}</button>` : '<span style="width:40px"></span>'}
    </div>`;
}

function renderBottomNav() {
  const nav = document.getElementById('bottomNav');
  nav.innerHTML = `<div class="nav-spot-layer" aria-hidden="true">
      <div class="nav-trail" id="navTrail"></div>
      <div class="nav-spot" id="navSpot"></div>
    </div>` + NAV_ITEMS.map(n => {
    const active = STATE.page === n.id || (STATE.page === 'recent' && n.id === 'tools');
    return `<button type="button" class="nav-item${active ? ' active' : ''}" data-nav="${n.id}" aria-label="${n.label}">${ico(n.icon, 20, 'nav-icon')}<span class="nav-label">${n.label}</span></button>`;
  }).join('') + (STATE.navSubmenu ? `<div class="nav-submenu">
    <button type="button" class="${STATE.page === 'tools' ? 'active' : ''}" data-nav="tools">${ico('squares', 14)}工具</button>
    <button type="button" class="${STATE.page === 'recent' ? 'active' : ''}" data-nav="recent">${ico('recent', 14)}最近</button>
  </div>` : '');
  syncNavSpot();
}

/* 底部导航黄色圆盘：拖动跟手、跨槽切页、松手 90ms 吸附，尾迹为柔和椭圆径向渐变 */
const NAV_DISC = {
  cx: 0, down: false, dragging: false, startCx: 0, startClientX: 0, pointerId: null,
  velocity: 0, lastPage: null, suppressClick: false, raf: 0,
};
function navSlotCx(i, w) { return (i + 0.5) * w / NAV_ITEMS.length; }
function navActiveIndex() {
  const p = STATE.page === 'recent' ? 'tools' : STATE.page;
  const i = NAV_ITEMS.findIndex(n => n.id === p);
  return i < 0 ? 2 : i;
}
function paintNavSpot(cx, velocity) {
  const nav = document.getElementById('bottomNav');
  if (!nav) return;
  const spot = nav.querySelector('#navSpot'), trail = nav.querySelector('#navTrail');
  if (!spot || !trail) return;
  const w = nav.clientWidth || 1;
  const clamped = clamp(cx, 39, w - 39);
  spot.style.left = clamped + 'px';
  const ratio = clamp(Math.abs(velocity) / 42, 0, 1);
  if (ratio > 0.02) {
    trail.style.left = (clamped - velocity * 1.6) + 'px';
    trail.style.opacity = (0.95 * ratio).toFixed(3);
  } else trail.style.opacity = '0';
}
function syncNavSpot() {
  const nav = document.getElementById('bottomNav');
  if (!nav || !nav.clientWidth) return;
  const target = navSlotCx(navActiveIndex(), nav.clientWidth);
  NAV_DISC.cx = NAV_DISC.dragging ? NAV_DISC.cx : target;
  paintNavSpot(NAV_DISC.cx, NAV_DISC.velocity);
}
function animateNavSpot(from, to) {
  cancelAnimationFrame(NAV_DISC.raf);
  const dur = STATE.reduce ? 0 : 90;
  const t0 = performance.now(), v0 = NAV_DISC.velocity;
  const step = now => {
    const p = dur ? clamp((now - t0) / dur, 0, 1) : 1;
    const ease = 1 - Math.pow(1 - p, 3);
    NAV_DISC.cx = from + (to - from) * ease;
    paintNavSpot(NAV_DISC.cx, v0 * (1 - ease));
    if (p < 1) NAV_DISC.raf = requestAnimationFrame(step);
    else { NAV_DISC.velocity = 0; paintNavSpot(to, 0); }
  };
  NAV_DISC.raf = requestAnimationFrame(step);
}
function navDragToPage(idx) {
  if (idx === NAV_DISC.lastPage) return;
  NAV_DISC.lastPage = idx;
  STATE.page = NAV_ITEMS[idx].id;
  STATE.navSubmenu = false;
  renderTopbar(); renderPage();
  const nav = document.getElementById('bottomNav');
  Array.from(nav.querySelectorAll('.nav-item')).forEach((b, i) => b.classList.toggle('active', i === idx));
  const sub = nav.querySelector('.nav-submenu');
  if (sub) sub.remove();
}
function bindNavDrag() {
  const nav = document.getElementById('bottomNav');
  nav.addEventListener('pointerdown', e => {
    if (e.button !== undefined && e.button !== 0) return;
    if (e.target.closest('.nav-submenu') || !nav.clientWidth) return;
    NAV_DISC.down = true; NAV_DISC.dragging = false; NAV_DISC.pointerId = e.pointerId;
    NAV_DISC.startCx = NAV_DISC.cx; NAV_DISC.startClientX = e.clientX;
    NAV_DISC.velocity = 0; NAV_DISC.lastPage = navActiveIndex();
    cancelAnimationFrame(NAV_DISC.raf);
  });
  nav.addEventListener('pointermove', e => {
    if (!NAV_DISC.down) return;
    const w = nav.clientWidth;
    const dx = e.clientX - NAV_DISC.startClientX;
    if (!NAV_DISC.dragging && Math.abs(dx) > 6) {
      NAV_DISC.dragging = true; NAV_DISC.suppressClick = true;
      try { nav.setPointerCapture(e.pointerId); } catch (_) {}
    }
    if (!NAV_DISC.dragging) return;
    const next = clamp(NAV_DISC.startCx + dx, 39, w - 39);
    NAV_DISC.velocity = next - NAV_DISC.cx;
    NAV_DISC.cx = next;
    paintNavSpot(next, NAV_DISC.velocity);
    const idx = clamp(Math.floor(next / (w / NAV_ITEMS.length)), 0, NAV_ITEMS.length - 1);
    navDragToPage(idx);
  });
  const finish = e => {
    if (!NAV_DISC.down) return;
    NAV_DISC.down = false;
    try { if (nav.hasPointerCapture(e.pointerId)) nav.releasePointerCapture(e.pointerId); } catch (_) {}
    if (!NAV_DISC.dragging) return;
    NAV_DISC.dragging = false;
    const w = nav.clientWidth, from = NAV_DISC.cx;
    const idx = clamp(Math.round(NAV_DISC.cx / (w / NAV_ITEMS.length) - 0.5), 0, NAV_ITEMS.length - 1);
    NAV_DISC.lastPage = null;
    switchPage(NAV_ITEMS[idx].id);
    animateNavSpot(from, navSlotCx(idx, w));
    setTimeout(() => { NAV_DISC.suppressClick = false; }, 80);
  };
  nav.addEventListener('pointerup', finish);
  nav.addEventListener('pointercancel', finish);
}

function noticeCard() {
  return `<div class="paper-card web-notice">${ico('infoCircle', 15)}
    <div>这是轻light网页版，本地计算、不上传内容；完整体验请下载安卓 App。
      <a href="${DOWNLOAD_URL}" target="_blank" rel="noopener" data-act="downloadLink">前往下载</a></div></div>`;
}

/* ============ 首页 ============ */
function renderHero() {
  const text = STATE.instantText;
  const match = detectInstant(text);
  const r = match && match.result;
  const samples = SAMPLE_GROUPS[STATE.sampleIndex % SAMPLE_GROUPS.length];
  let resultHtml = '';
  if (match && !match.tool.fallback && r && (r.ok || r.err)) {
    const okRes = r.ok;
    resultHtml = `<div class="instant-result">
      <div class="instant-line" style="color:${okRes ? 'var(--accent)' : 'var(--destructive)'}">
        ${ico(okRes ? 'checkCircle' : 'infoCircle', 16)}<span>${esc(match.tool.name)}</span>
      </div>
      <div class="instant-value" style="color:${okRes ? 'var(--label)' : 'var(--destructive)'}">
        ${okRes && r.hex ? `<span class="swatch" style="background:${r.hex}"></span>` : ''}
        <span>${esc(okRes ? r.text : r.err)}</span>
      </div>
      <div class="result-actions">
        ${okRes ? `<button type="button" class="qbtn solid" data-act="instantCopy">${ico('docOnDoc', 16)}复制</button>` : ''}
        <button type="button" class="qbtn" data-tool="${match.tool.id}" data-seed="${esc(text.trim())}">${ico('arrowUpRight', 16)}打开工具</button>
        <button type="button" class="qbtn" data-act="surfFromInstant">${ico('atom', 16)}去冲浪</button>
      </div>
    </div>`;
  } else if (text.trim()) {
    resultHtml = `<div class="destination">
      <div class="instant-line" style="color:var(--accent)">${ico('compass', 16)}<span>没识别出类型，送去哪里？</span></div>
      <div class="result-actions">
        <button type="button" class="qbtn solid" data-act="surfFromInstant">${ico('atom', 16)}去冲浪搜一下</button>
        <button type="button" class="qbtn" data-act="searchFromInstant">${ico('search', 16)}搜索工具</button>
        ${match && match.tool.fallback ? `<button type="button" class="qbtn" data-tool="${match.tool.id}" data-seed="${esc(text.trim())}">${ico(match.tool.icon, 16)}${esc(match.tool.name)}</button>` : ''}
      </div>
    </div>`;
  }
  return `<div class="hero-title"><span class="accent-bar"></span><span>粘贴点什么</span><span class="spacer"></span>
      ${text ? `<button type="button" class="icon-btn" data-act="clearInstant" aria-label="清空">${ico('xmarkCircle', 15)}</button>` : ''}
    </div>
    <div class="instant-bar">
      ${ico('docText', 16)}
      <input id="instantInput" type="text" value="${esc(text)}" placeholder="JSON、时间戳、HEX 颜色或一段…" autocomplete="off">
      <span class="instant-sep"></span>
      <button type="button" class="icon-btn" data-act="scan" aria-label="扫码">${ico('scan', 16)}</button>
    </div>
    <div class="sample-head">${ico('sparkle', 15)}<span class="sample-label">试试这些</span>
      <button type="button" class="icon-btn" data-act="shuffleSamples" aria-label="换一组示例">${ico('arrowClockwise', 15)}</button>
    </div>
    <div class="sample-chips">${samples.map(([, label, val]) =>
      `<button type="button" class="qbtn compact" data-sample="${esc(val)}">${esc(label)}</button>`).join('')}</div>
    ${resultHtml}
    <div class="ink-divider hero-divider"></div>`;
}

function renderStickyHeader() {
  return `<div class="sticky-header">
    <div class="switch-bar">
      <span class="switch-tab">全部工具</span>
      <span class="switch-sep"></span>
      <button type="button" class="switch-pill" data-sheet="layout">${layoutLabel(STATE.layout)} ${ico('chevDown', 12)}</button>
      <span class="switch-spacer"></span>
      <button type="button" class="switch-link" data-sheet="catalog">${ico('squares', 13)}目录</button>
      <span style="width:12px"></span>
      <button type="button" class="switch-link accent" data-nav="search">搜索 ${ico('chevRight', 13)}</button>
    </div>
    <div class="catalog-strip">
      <button type="button" class="cat-chip${STATE.quickCatalog ? ' active' : ''}" data-sheet="catalog">${ico('squares', 12)}目录</button>
      ${GROUPS.map(g => `<button type="button" class="cat-chip${STATE.quickGroup === g ? ' active' : ''}" data-jump="${g}">
        <span class="dot" style="background:${GROUP_TINTS[g]}"></span>${g}</button>`).join('')}
    </div>
  </div>`;
}

function renderToolTiles(tools, group, dark) {
  const st = groupStyles(group, dark);
  const align = STATE.layout === 'grid' ? STATE.gridAlign : 'center';
  if (STATE.layout === 'capsule') {
    return `<div class="capsule-list">${tools.map(t => `<button type="button" class="capsule-row" data-tool="${t.id}" style="background:${st.plate}">
      <span class="capsule-icon" style="background:${st.badge};color:${st.icon}">${ico(t.icon, 19)}</span>
      <span class="capsule-text"><div class="capsule-title">${esc(t.name)}</div><div class="capsule-hint">${esc(t.hint)}</div></span>
      <span class="capsule-arrow">${ico('chevRight', 14)}</span></button>`).join('')}</div>`;
  }
  if (STATE.layout === 'twocol') {
    return `<div class="twocol-grid">${tools.map(t => `<button type="button" class="twocol-tile" data-tool="${t.id}" style="background:${st.plate}">
      <span class="capsule-icon" style="background:${st.badge};color:${st.icon}">${ico(t.icon, 19)}</span>
      <span class="twocol-title">${esc(t.name)}</span><span class="twocol-hint">${esc(t.hint)}</span></button>`).join('')}</div>`;
  }
  const cols = window.matchMedia && window.matchMedia('(min-width: 860px)').matches ? 6 : 4;
  const rows = [];
  for (let i = 0; i < tools.length; i += cols) rows.push(tools.slice(i, i + cols));
  return `<div class="tile-grid align-${align}">${rows.map(row =>
    `<div class="tile-row align-${align}">${row.map(t => `<button type="button" class="grid-tile" data-tool="${t.id}">
      <span class="tile-icon" style="background:${st.badge};color:${st.icon}">${ico(t.icon, 19)}</span>
      <span class="tile-name">${esc(t.name)}</span></button>`).join('')}</div>`).join('')}</div>`;
}
function renderGroupSection(group, dark, embedded) {
  const items = TOOLS.filter(t => t.group === group);
  if (!items.length) return '';
  const st = groupStyles(group, dark);
  const align = STATE.layout === 'grid' ? STATE.gridAlign : 'center';
  const head = `<span class="group-title-wrap">
      <span class="group-badge" style="background:${st.badge};color:${st.icon}">${ico(GROUP_HEAD_ICONS[group] || 'squares', 14)}</span>
      <span class="group-name">${group}</span><span class="group-count" style="color:${st.tint}">${items.length}</span>
    </span>`;
  const more = `<button type="button" class="more-link" data-sheet="group" data-val="${group}">更多 ${ico('chevRight', 13)}</button>`;
  const headRow = align === 'center' ? `<span class="head-slot"></span>${head}<span class="head-slot right">${more}</span>`
    : (align === 'right' ? `${more}<span class="head-spacer"></span>${head}`
      : `${head}<span class="head-spacer"></span>${more}`);
  return `<section class="tool-group"${embedded ? '' : ` data-group-anchor="${group}"`}>
    <div class="group-head align-${align}">${headRow}</div>
    ${renderToolTiles(items, group, dark)}
  </section>`;
}
function renderToolsPage() {
  const dark = isDark();
  return noticeCard() + renderHero() + renderStickyHeader() +
    `<div class="tool-catalog">${GROUPS.map(g => renderGroupSection(g, dark, false)).join('')}</div>`;
}

/* ============ 搜索 / 最近 ============ */
function renderToolRow(t, highlight, meta) {
  let title = esc(t.name);
  if (highlight) {
    const i = t.name.toLowerCase().indexOf(highlight.toLowerCase());
    if (i >= 0) title = esc(t.name.slice(0, i)) + '<em>' + esc(t.name.slice(i, i + highlight.length)) + '</em>' + esc(t.name.slice(i + highlight.length));
  }
  return `<button type="button" class="tool-row" data-tool="${t.id}">
    <span class="row-icon">${ico(t.icon, 18)}</span>
    <span class="row-body"><div class="row-title">${title}</div>
      ${meta !== undefined ? '' : `<div class="row-sub">${esc(t.group)} · ${esc(t.hint)}</div>`}</span>
    ${meta !== undefined ? `<span class="row-meta">${esc(meta)}</span>` : ''}
    <span class="row-chev">${ico('chevRight', 15)}</span></button>`;
}
function renderSearchPage() {
  const q = STATE.searchText.trim();
  const hits = searchTools(q);
  return `<div style="height:14px"></div>
    <div class="search-row">
      <div class="search-box">${ico('search', 17)}<input id="searchInput" value="${esc(STATE.searchText)}" placeholder="搜索工具" autocomplete="off">
        ${q ? `<button type="button" class="icon-btn" data-act="clearSearch" aria-label="清除">${ico('xmarkCircle', 16)}</button>` : ''}</div>
      <button type="button" style="border:0;background:transparent;color:var(--accent);font-size:16px;padding:6px" data-nav="tools">取消</button>
    </div>
    <div style="height:20px"></div>
    <div class="section-head">常用搜索</div>
    <div class="glass-group" style="padding:10px 12px;margin-bottom:20px"><div class="chip-wrap">
      ${['JSON', '时间戳', 'Base64', '颜色', '密码', 'URL'].map(s =>
        `<button type="button" class="qbtn chip" data-search-chip="${s}">${esc(s)}</button>`).join('')}
    </div></div>
    <div class="section-head">${q ? `找到 ${hits.length} 个工具` : '全部工具'}</div>
    <div class="glass-group">${hits.length ? hits.map(t => renderToolRow(t, q)).join('') :
      `<div class="empty-state"><div class="empty-icon">${ico('search', 26)}</div>
        <div class="empty-title">没有找到工具</div><div class="empty-sub">试试其他关键词，或回首页直接粘贴内容</div>
        <button type="button" class="qbtn" data-nav="tools">${ico('arrowUpRight', 16)}回到首页</button></div>`}</div>`;
}
function renderRecentPage() {
  return `<div style="height:14px"></div>
    <div class="section-head">最近使用
      ${STATE.log.length ? `<button type="button" class="head-action" data-act="clearLog">清除</button>` : ''}</div>
    <div class="glass-group">${STATE.log.length ? STATE.log.map(item => {
      const t = toolById(item.id);
      const d = new Date(item.at);
      return renderToolRow(t, '', `${p2(d.getHours())}:${p2(d.getMinutes())}`);
    }).join('') : `<div class="empty-state"><div class="empty-icon">${ico('recent', 26)}</div>
      <div class="empty-title">还没有使用记录</div><div class="empty-sub">用过的工具会按时间留在这里</div>
      <button type="button" class="qbtn" data-nav="tools">${ico('arrowUpRight', 16)}去逛逛工具</button></div>`}</div>`;
}

/* ============ 冲浪（网页版降级） ============ */
function renderSurfPage() {
  return `<div style="height:14px"></div>
    <div class="paper-card stripe native-card">
      <h3>${ico('atom', 18)}冲浪 · 需下载安卓 App 使用</h3>
      <p>原生 App 内置 WebView 浏览器，支持手机 UA、内嵌浏览、地址栏与无干扰沉浸体验。网页版受同源与嵌入限制，退化为在系统新标签页打开链接。</p>
      <a class="download-link" href="${DOWNLOAD_URL}" target="_blank" rel="noopener">${ico('arrowUpRight', 16)}下载安卓 App</a>
    </div>
    <div style="height:16px"></div>
    <div class="section-head">网页版跳转</div>
    <div class="glass-group" style="padding:12px">
      <div class="search-row" style="gap:8px">
        <div class="search-box">${ico('link', 17)}<input id="surfInput" placeholder="输入网址或搜索词" autocomplete="off"></div>
        <button type="button" class="qbtn solid" data-act="surfOpen" style="min-height:46px">${ico('arrowUpRight', 16)}打开</button>
      </div>
      <div style="font-size:11.5px;color:var(--label3);margin-top:8px">链接将在新标签页打开；原生 App 体验更完整。</div>
    </div>
    <div style="height:16px"></div>
    <div class="section-head">历史记录
      ${STATE.surfHistory.length ? `<button type="button" class="head-action" data-act="surfClear">清除</button>` : ''}</div>
    <div class="glass-group">${STATE.surfHistory.length ? STATE.surfHistory.map(h =>
      `<button type="button" class="tool-row" data-act="surfHistoryOpen" data-val="${esc(h.url)}">
        <span class="row-icon">${ico('link', 18)}</span><span class="row-body"><div class="row-title">${esc(h.title || h.url)}</div>
        <div class="row-sub">${esc(h.url)}</div></span><span class="row-chev">${ico('chevRight', 15)}</span></button>`
    ).join('') : `<div class="empty-state"><div class="empty-icon">${ico('recent', 26)}</div>
      <div class="empty-title">还没有浏览记录</div><div class="empty-sub">输入网址或搜索词后会出现在这里</div></div>`}</div>`;
}

/* ============ 设置 / 个人 ============ */
const ROLE_TONES = { primary: '#F0A868', sky: '#7FC0E8', plum: '#B79BE0', pine: '#7FD4BC', coral: '#F09A87', wheat: '#E6C274' };
function toneStyle(role) {
  const dark = isDark();
  const t = dark ? ROLE_TONES[role] : {
    primary: '#B5622E', sky: '#2F6FA3', plum: '#6B4C9E', pine: '#2A8A70', coral: '#B45340', wheat: '#9A7324',
  }[role];
  return { color: dark ? mixHex(t, '#FFFFFF', 0.16) : mixHex(t, '#000000', 0.22), bg: rgba(t, dark ? 0.20 : 0.14) };
}
function settingRow(icon, title, sub, role, act, extra) {
  const ts = toneStyle(role);
  return `<button type="button" class="setting-row" ${act ? `data-act="${act}"` : ''} ${extra || ''}>
    <span class="setting-icon" style="background:${ts.bg};color:${ts.color}">${ico(icon, 19)}</span>
    <span class="setting-text"><div class="setting-title">${esc(title)}</div>${sub ? `<div class="setting-sub">${esc(sub)}</div>` : ''}</span>
    ${act ? `<span class="setting-chev">${ico('chevRight', 15)}</span>` : ''}</button>`;
}
function renderSettingsPage() {
  const acc = currentAccount();
  const dark = isDark();
  const darkModeName = ['跟随系统', '浅色', '深色'][STATE.darkMode];
  const accentName = STATE.accent === 'custom' ? '自定义' :
    (ACCENTS.find(a => a.id === STATE.accent) || SCHEMES.find(s => s.id === STATE.accent) || ACCENTS[0]).name;
  const layoutLeft = toneStyle('sky'), layoutRight = toneStyle('plum');
  return `<div class="settings-top">
      <button type="button" class="round-btn" data-sheet="layout" style="background:${layoutLeft.bg};color:${layoutLeft.color}" aria-label="工具排列">${ico('squares', 19)}</button>
      <button type="button" class="round-btn" data-sheet="accent" style="background:${layoutRight.bg};color:${layoutRight.color}" aria-label="主题颜色">${ico('dots', 19)}</button>
    </div>
    <button type="button" class="settings-profile" data-nav="account">
      <span class="avatar-circle">${ico(acc ? acc.avatar : 'atom', 36)}</span>
      <span class="profile-name">${esc(acc ? acc.nickname : '轻light')}</span>
      <span class="profile-sub">${acc ? '@' + esc(acc.username) : '登录 / 注册'}</span>
    </button>
    <div class="paper-card">
      ${settingRow('user', '账号', acc ? '@' + acc.username : '登录 / 注册', 'pine', 'navAccount')}
      ${settingRow('sun', '外观模式', darkModeName, 'wheat', 'cycleDark')}
      ${settingRow('paintbrush', '主题颜色', accentName, 'plum', 'openAccent')}
      ${settingRow('squares', '工具排列', layoutSummary(), 'sky', 'openLayout')}
      <button type="button" class="setting-row" data-act="toggleReduce">
        <span class="setting-icon" style="background:${toneStyle('coral').bg};color:${toneStyle('coral').color}">${ico('bolt', 19)}</span>
        <span class="setting-text"><div class="setting-title">减少动态效果</div><div class="setting-sub">${STATE.reduce ? '已开启' : '已关闭'}</div></span>
        <span class="switch${STATE.reduce ? ' on' : ''}"></span>
      </button>
    </div>
    <div style="height:12px"></div>
    <div class="paper-card">
      ${settingRow('arrowClockwise', '检查更新', '需下载安卓 App 使用', 'pine', 'checkUpdate')}
      ${settingRow('trash', '清除使用记录', '', 'coral', 'clearLog')}
    </div>
    <div style="height:12px"></div>
    <div class="paper-card">
      ${settingRow('infoCircle', '关于', '版本信息与意见反馈', 'primary', 'openAbout')}
      ${settingRow('checkCircle', '版本', `${APP_VERSION} (${APP_BUILD})`, 'wheat', null)}
      ${settingRow('checkList', '工具', `${TOOLS.length} 个`, 'sky', null)}
      ${settingRow('chat', '反馈邮箱', FEEDBACK_EMAIL, 'pine', 'copyEmail')}
    </div>
    <div class="settings-footer">轻light 客户端 · ${APP_VERSION.replace('alpha ', '')}</div>
    ${noticeCard()}`;
}
function renderAccountPage() {
  const acc = currentAccount();
  if (!acc) {
    return `<div class="section-head">轻light 账号</div>
      <div class="paper-card" style="padding:16px">
        <div class="form-row" style="gap:20px;margin-bottom:16px;border-bottom:0.8px solid var(--divider);padding-bottom:8px">
          <button type="button" class="switch-pill selected" data-act="authMode" data-val="0" style="font-size:16px;font-weight:600;color:var(--accent)">登录</button>
          <button type="button" class="switch-pill" data-act="authMode" data-val="1" style="font-size:16px;font-weight:600">注册</button>
        </div>
        ${fieldLabel('user', '用户名', true)}${fieldBox('authUser', '', '2～20 位中文 / 字母 / 数字 / 下划线')}
        <div style="height:10px"></div>
        ${fieldLabel('key', '密码')}${fieldBox('authPass', '', '至少 6 位')}
        <div id="authNickWrap" style="display:none">
          <div style="height:10px"></div>${fieldLabel('pencil', '昵称（选填）')}${fieldBox('authNick', '', '默认与用户名相同')}
        </div>
        <div id="authErr" style="font-size:13px;color:var(--destructive);margin-top:10px"></div>
        ${btnRow([{ icon: 'arrowUpRight', label: '登录', solid: true, act: 'authSubmit' }])}
      </div>
      ${nativeNotice('网页版账号仅保存在本机浏览器；相册头像上传与账号云服务需下载安卓 App。')}
      ${noticeCard()}`;
  }
  return `<div class="paper-card" style="padding:16px">
      <div style="display:flex;align-items:center;gap:14px">
        <span class="avatar-circle" style="width:64px;height:64px">${ico(acc.avatar, 28)}</span>
        <div><div style="font-size:20px;font-weight:600">${esc(acc.nickname)}</div>
          <div style="font-size:13px;color:var(--label2)">@${esc(acc.username)}</div></div>
      </div>
      <div style="height:16px"></div>
      ${fieldLabel('star', '选择头像符号')}
      <div class="chip-wrap">${AVATAR_CHOICES.map(a =>
        `<button type="button" class="qbtn chip${acc.avatar === a ? ' selected' : ''}" data-act="pickAvatar" data-val="${a}">${ico(a, 15)}</button>`).join('')}</div>
      <div style="height:14px"></div>
      ${fieldLabel('pencil', '昵称')}${fieldBox('profNick', acc.nickname || '', '昵称')}
      <div style="height:10px"></div>
      ${fieldLabel('docText', '简介')}${fieldBox('profBio', acc.bio || '', '介绍一下自己')}
      ${btnRow([{ icon: 'checkmark', label: '保存资料', solid: true, act: 'saveProfile' }, { icon: 'logout', label: '退出登录', act: 'logout' }])}
    </div>
    ${nativeNotice('头像图片上传与原生相册读取需下载安卓 App；网页版支持内置线描头像符号。')}
    ${noticeCard()}`;
}

/* ============ 弹层与工具面板 ============ */
function nativeModal(title, desc) {
  return `<div class="paper-card stripe native-card">
    <h3>${ico('shield', 18)}${esc(title)} · 需下载安卓 App 使用</h3>
    <p>${esc(desc)}</p>
    <p class="native-note">轻light网页版仅提供纯本地前端能力；完整体验请下载安卓 App。</p>
    <a class="download-link" href="${DOWNLOAD_URL}" target="_blank" rel="noopener">${ico('arrowUpRight', 16)}下载安卓 App</a>
  </div>`;
}
function modalHeader(title, sub, iconName = 'squares') {
  return `<div class="sheet-header">
    <span class="sheet-head-icon">${ico(iconName, 18)}</span>
    <span class="sheet-head-text"><div class="sheet-title">${esc(title)}</div>${sub ? `<div class="sheet-sub">${esc(sub)}</div>` : ''}</span>
    <button type="button" class="icon-btn" data-act="closeModal" aria-label="关闭">${ico('xmark', 18)}</button>
  </div>`;
}
function renderLayoutModal() {
  const modes = [
    { id: 'grid', name: '网格', desc: '四列图标方格' },
    { id: 'capsule', name: '胶囊', desc: '分类色整行按钮' },
    { id: 'twocol', name: '双列', desc: '带说明的双列卡片' },
  ];
  return `<div class="scheme-list">${modes.map(m => `<button type="button" class="scheme-row${STATE.layout === m.id ? ' selected' : ''}" data-act="pickLayout" data-val="${m.id}">
      <span class="setting-icon" style="background:var(--accent-wash);color:var(--accent)">${ico(m.id === 'capsule' ? 'bullet' : 'squares', 18)}</span>
      <span class="setting-text"><div class="setting-title">${m.name}</div><div class="setting-sub">${m.desc}</div></span>
      ${STATE.layout === m.id ? ico('checkmark', 17, 'ico', 'color:var(--accent)') : ''}
    </button>`).join('')}</div>
    <div style="height:18px"></div>${fieldLabel('squares', '网格对齐方式')}
    ${chips(['center', 'left', 'right'].map(a => ({ label: gridAlignLabel(a), value: a })), STATE.gridAlign, 'pickAlign')}`;
}
function renderAccentModal() {
  const dark = isDark();
  return `${fieldLabel('paintbrush', '预设主题色', true)}
    <div class="chip-wrap">${ACCENTS.map(a => {
      const c = dark ? a.dark : a.light;
      return `<button type="button" class="qbtn chip${STATE.accent === a.id ? ' selected' : ''}" data-act="pickAccent" data-val="${a.id}">
        <span class="accent-dot" style="background:${c}"></span>${a.name}</button>`;
    }).join('')}</div>
    <div style="height:18px"></div>${fieldLabel('star', '四色配色方案')}
    <div class="scheme-list">${SCHEMES.map(s => `<button type="button" class="scheme-row${STATE.accent === s.id ? ' selected' : ''}" data-act="pickScheme" data-val="${s.id}">
      <span class="scheme-dots"><i style="background:${s.bg}"></i><i style="background:${s.surface}"></i><i style="background:${s.button}"></i><i style="background:${s.highlight}"></i></span>
      <span class="setting-text"><div class="setting-title" style="font-size:15px">${s.name}</div></span>
      ${STATE.accent === s.id ? ico('checkmark', 17, 'ico', 'color:var(--accent)') : ''}</button>`).join('')}</div>
    <div style="height:18px"></div>${fieldLabel('drop', '自定义颜色')}
    <div class="form-row">
      <span style="font-size:13px;color:var(--label2)">背景色</span><input type="color" id="customBg" value="${STATE.bgColor !== null ? rgbFromInt(STATE.bgColor) : (dark ? '#000000' : '#F2F2F7')}">
      <span style="flex:1"></span><span style="font-size:13px;color:var(--label2)">按钮色</span><input type="color" id="customBtn" value="${rgbFromInt(STATE.buttonColor)}">
    </div>`;
}
function renderCatalogModal() {
  const recent = [];
  for (const item of STATE.log) {
    const t = toolById(item.id);
    if (!recent.some(x => x.id === t.id)) recent.push(t);
    if (recent.length >= 6) break;
  }
  const dark = isDark();
  return `${recent.length ? `<div class="chip-wrap" style="margin-bottom:10px">${recent.map(t =>
      `<button type="button" class="qbtn chip" data-tool="${t.id}">${ico(t.icon, 14)}${esc(t.name)}</button>`).join('')}</div><div class="ink-divider"></div>` : ''}
    <div class="catalog-strip" style="padding-top:6px">${GROUPS.map(g =>
      `<button type="button" class="cat-chip" data-modal-jump="${g}"><span class="dot" style="background:${GROUP_TINTS[g]}"></span>${g}</button>`).join('')}</div>
    <div style="margin-top:8px">${GROUPS.map(g => renderGroupSection(g, dark, true)).join('')}</div>`;
}
function renderAboutModal() {
  return `<div class="paper-card stripe native-card" style="margin-bottom:12px">
      <h3>${ico('sparkle', 18)}轻light · 网页版</h3>
      <p>${APP_VERSION} (${APP_BUILD}) · 内置 ${TOOLS.length} 个工具 · 夜空山景与琥珀暖色</p>
      <p>这是轻light网页版，本地计算、不上传内容；完整体验请下载安卓 App。</p>
      <button type="button" class="qbtn" data-act="copyEmail">${ico('chat', 16)}复制反馈邮箱 ${FEEDBACK_EMAIL}</button>
      <a class="download-link" href="${DOWNLOAD_URL}" target="_blank" rel="noopener">${ico('arrowUpRight', 16)}下载安卓 App</a>
    </div>`;
}
function renderModal() {
  const root = document.getElementById('modalRoot');
  const s = STATE.sheet;
  if (!s) { root.innerHTML = ''; return; }
  let html = '', cls = 'modal-card', bodyId = '';
  if (s.type === 'tool') {
    const tool = toolById(s.toolId);
    cls = ''; bodyId = 'sheetBody';
    html = modalHeader(tool.name, `${tool.group} · ${tool.hint}`, tool.icon) +
      `<div class="sheet-body" id="sheetBody">${renderPanel(tool, s.seed || STATE.seed)}</div>`;
  } else if (s.type === 'group') {
    html = modalHeader(`${s.group} · ${TOOLS.filter(t => t.group === s.group).length} 个工具`, '', 'squares') +
      `<div class="sheet-body">${renderGroupSection(s.group, isDark(), true)}</div>`;
  } else if (s.type === 'catalog') {
    html = modalHeader(`快捷目录 · ${TOOLS.length} 个工具`, '点分类跳转或点工具直接打开', 'squares') +
      `<div class="sheet-body">${renderCatalogModal()}</div>`;
  } else if (s.type === 'layout') {
    html = modalHeader('工具排列', '网格 / 胶囊 / 双列与对齐方式', 'squares') +
      `<div class="sheet-body">${renderLayoutModal()}</div>`;
  } else if (s.type === 'accent') {
    html = modalHeader('主题颜色', '自动多色与预设配色', 'paintbrush') +
      `<div class="sheet-body">${renderAccentModal()}</div>`;
  } else if (s.type === 'about') {
    html = modalHeader('关于', '版本信息与意见反馈', 'infoCircle') +
      `<div class="sheet-body">${renderAboutModal()}</div>`;
  } else if (s.type === 'native') {
    html = modalHeader(s.title || '原生能力', '', 'shield') +
      `<div class="sheet-body">${nativeModal(s.title || '该功能', s.desc || '')}${s.extra || ''}</div>`;
  }
  root.innerHTML = `<div class="sheet-backdrop" data-backdrop="1"><div class="sheet-card ${cls}">${html}</div></div>`;
  if (bodyId && s.type === 'tool') {
    const tool = toolById(s.toolId);
    mountPanel(document.getElementById(bodyId), tool, s.seed || STATE.seed);
  }
}

/* ============ 页面调度 ============ */
function renderPage() {
  const page = document.getElementById('page');
  switch (STATE.page) {
    case 'search': page.innerHTML = renderSearchPage(); break;
    case 'recent': page.innerHTML = renderRecentPage(); break;
    case 'surf': page.innerHTML = renderSurfPage(); break;
    case 'settings': page.innerHTML = renderSettingsPage(); break;
    case 'account': page.innerHTML = renderAccountPage(); break;
    default: page.innerHTML = renderToolsPage();
  }
}
function renderAll() {
  applyTheme();
  renderTopbar();
  renderBottomNav();
  renderPage();
  renderModal();
}
function switchPage(page) {
  STATE.page = page;
  STATE.navSubmenu = false;
  renderAll();
  window.scrollTo({ top: 0, behavior: 'auto' });
}
function openTool(id, seed = '') {
  const t = toolById(id);
  recordTool(t.id);
  STATE.seed = seed || '';
  STATE.sheet = { type: 'tool', toolId: t.id, seed: STATE.seed };
  renderModal();
  renderPage();
}
function openNative(title, desc, extra) {
  STATE.sheet = { type: 'native', title, desc, extra };
  renderModal();
}
function closeModal() { STATE.sheet = null; renderModal(); }
function jumpToGroup(group) {
  STATE.quickGroup = group;
  if (STATE.page !== 'tools') switchPage('tools');
  else renderAll();
  const el = document.querySelector(`[data-group-anchor="${group}"]`);
  if (el) {
    const topbar = document.getElementById('topbar').offsetHeight;
    window.scrollTo({ top: el.getBoundingClientRect().top + window.scrollY - topbar - 84, behavior: STATE.reduce ? 'auto' : 'smooth' });
  }
}
function saveSetting(key, val) { STATE[key] = val; Store.set(key, val); applyTheme(); }

/* ============ 事件绑定（全局委托，只绑定一次） ============ */
let authMode = 0;
let undoLog = null;

document.addEventListener('click', e => {
  const el = e.target.closest('[data-nav], [data-tool], [data-sheet], [data-jump], [data-sample], [data-act], [data-search-chip], [data-modal-jump], [data-backdrop], [data-copy]');
  if (!el) return;
  if (el.closest('#bottomNav') && NAV_DISC.suppressClick) { NAV_DISC.suppressClick = false; return; }
  if (el.dataset.backdrop && e.target !== el) return;

  if (el.dataset.backdrop) { closeModal(); return; }
  if (el.dataset.nav) {
    const target = el.dataset.nav;
    if (target === 'tools' && STATE.page === 'tools' && el.classList.contains('nav-item')) {
      STATE.navSubmenu = !STATE.navSubmenu; renderBottomNav(); return;
    }
    switchPage(target); return;
  }
  if (el.dataset.tool) { openTool(el.dataset.tool, el.dataset.seed || ''); return; }
  if (el.dataset.sample !== undefined) {
    STATE.instantText = el.dataset.sample; renderPage(); return;
  }
  if (el.dataset.searchChip) { STATE.searchText = el.dataset.searchChip; renderPage(); return; }
  if (el.dataset.jump) { jumpToGroup(el.dataset.jump); return; }
  if (el.dataset.modalJump) {
    const target = document.querySelector(`#modalRoot [data-group-anchor="${el.dataset.modalJump}"]`);
    if (target) target.scrollIntoView({ behavior: STATE.reduce ? 'auto' : 'smooth', block: 'start' });
    return;
  }
  if (el.dataset.sheet) {
    const type = el.dataset.sheet;
    STATE.sheet = type === 'group' ? { type: 'group', group: el.dataset.val } : { type };
    renderModal(); return;
  }
  if (el.dataset.copy) { copyText(el.dataset.copy); return; }

  const act = el.dataset.act;
  if (!act) return;
  switch (act) {
    case 'closeModal': closeModal(); break;
    case 'clearInstant': STATE.instantText = ''; renderPage(); break;
    case 'shuffleSamples': STATE.sampleIndex++; renderPage(); toast('已换一组示例'); break;
    case 'scan': openNative('扫码（相机）', '网页版无法直接调用系统摄像头扫码。扫码后识别网址与文本并交给「冲浪」打开需使用原生 App。'); break;
    case 'instantCopy': {
      const m = detectInstant(STATE.instantText);
      if (m && m.result && m.result.ok) copyText(m.result.text);
      break;
    }
    case 'surfFromInstant': {
      const raw = STATE.instantText.trim();
      const url = normalizeSurf(raw);
      if (url) {
        STATE.surfHistory = [{ url, title: (() => { try { return new URL(url).host; } catch (_) { return url; } })() }, ...STATE.surfHistory.filter(h => h.url !== url)].slice(0, 10);
        Store.set('surfHistory', STATE.surfHistory);
        window.open(url, '_blank', 'noopener,noreferrer');
        toast('已在新标签页打开 · 原生 App 内嵌体验更完整');
        renderPage();
      }
      break;
    }
    case 'searchFromInstant':
      STATE.searchText = STATE.instantText.trim(); switchPage('search'); break;
    case 'clearSearch': STATE.searchText = ''; renderPage(); break;
    case 'clearLog': {
      undoLog = STATE.log.slice();
      STATE.log = []; Store.set('log', []); renderPage();
      toast('已清除使用记录', '撤销', () => { STATE.log = undoLog || []; Store.set('log', STATE.log); renderPage(); });
      break;
    }
    case 'checkUpdate': openNative('检查更新与 APK 安装', '原生自动更新、断点续传与 APK 安装权限仅安卓 App 支持；网页版每次打开即为最新版本。'); break;
    case 'cycleDark': {
      const next = (STATE.darkMode + 1) % 3;
      saveSetting('darkMode', next); renderAll();
      toast('已切换为' + ['跟随系统', '浅色', '深色'][next] + '外观');
      break;
    }
    case 'toggleReduce': saveSetting('reduce', !STATE.reduce); renderAll(); toast(STATE.reduce ? '已开启减少动态效果' : '已关闭减少动态效果'); break;
    case 'openAccent': STATE.sheet = { type: 'accent' }; renderModal(); break;
    case 'openLayout': STATE.sheet = { type: 'layout' }; renderModal(); break;
    case 'openAbout': STATE.sheet = { type: 'about' }; renderModal(); break;
    case 'copyEmail': copyText(FEEDBACK_EMAIL, '已复制反馈邮箱'); break;
    case 'navAccount': switchPage('account'); break;
    case 'pickLayout': saveSetting('layout', el.dataset.val); renderAll(); toast('已切换为' + layoutLabel(STATE.layout) + '排列'); break;
    case 'pickAlign': saveSetting('gridAlign', el.dataset.val); renderAll(); toast('网格已设为' + gridAlignLabel(STATE.gridAlign)); break;
    case 'pickAccent': saveSetting('accent', el.dataset.val); saveSetting('bgColor', null); renderAll(); break;
    case 'pickScheme': {
      const s = SCHEMES.find(x => x.id === el.dataset.val);
      if (s) {
        saveSetting('accent', s.id);
        saveSetting('bgColor', parseInt(s.bg.slice(1), 16));
        saveSetting('buttonColor', parseInt(s.button.slice(1), 16));
        renderAll(); toast('已切换为' + s.name);
      }
      break;
    }
    case 'surfOpen': {
      const input = document.getElementById('surfInput');
      const url = normalizeSurf(input ? input.value : '');
      if (!url) { toast('请输入网址或搜索词'); break; }
      STATE.surfHistory = [{ url, title: (() => { try { return new URL(url).host; } catch (_) { return url; } })() }, ...STATE.surfHistory.filter(h => h.url !== url)].slice(0, 10);
      Store.set('surfHistory', STATE.surfHistory);
      window.open(url, '_blank', 'noopener,noreferrer');
      toast('已在新标签页打开 · 原生 App 内嵌体验更完整');
      renderPage(); break;
    }
    case 'surfHistoryOpen': {
      const url = normalizeSurf(el.dataset.val || '');
      if (url) window.open(url, '_blank', 'noopener,noreferrer');
      break;
    }
    case 'surfClear': STATE.surfHistory = []; Store.set('surfHistory', []); renderPage(); toast('已清除浏览记录'); break;
    case 'authMode': {
      authMode = +el.dataset.val;
      $$({ querySelectorAll: s => document.querySelectorAll(s) }, '[data-act="authMode"]').forEach((b, i) => {
        b.classList.toggle('selected', i === authMode); b.style.color = i === authMode ? 'var(--accent)' : '';
      });
      const wrap = document.getElementById('authNickWrap');
      if (wrap) wrap.style.display = authMode === 1 ? 'block' : 'none';
      const btn = document.querySelector('[data-act="authSubmit"]');
      if (btn) btn.innerHTML = ico('arrowUpRight', 16) + (authMode === 1 ? '注册' : '登录');
      break;
    }
    case 'authSubmit': {
      const u = (document.getElementById('authUser').value || '').trim();
      const pw = document.getElementById('authPass').value || '';
      const nick = (document.getElementById('authNick')?.value || '').trim();
      const errBox = document.getElementById('authErr');
      let error = '';
      if (u.length < 2 || u.length > 20) error = '用户名需要 2～20 个字符';
      else if (!/^[\u4e00-\u9fa5A-Za-z0-9_]+$/.test(u)) error = '用户名仅支持中文、字母、数字与下划线';
      else if (pw.length < 6) error = '密码至少需要 6 位';
      else if (authMode === 1 && STATE.accounts.some(a => a.username.toLowerCase() === u.toLowerCase())) error = '该用户名已被注册';
      if (error) { errBox.textContent = error; break; }
      if (authMode === 1) {
        const salt = String(Date.now()) + u;
        const acc = { id: 'ql_' + Date.now(), username: u, nickname: nick || u, avatar: 'atom', bio: '', passHash: accountHash(salt, u, pw), salt, createdAt: Date.now() };
        STATE.accounts.push(acc); STATE.session = acc.id; accountSave(); toast('账号已创建，' + acc.nickname);
      } else {
        const acc = STATE.accounts.find(a => a.username.toLowerCase() === u.toLowerCase() && a.passHash === accountHash(a.salt, a.username, pw));
        if (!acc) { errBox.textContent = '用户名或密码不正确'; break; }
        STATE.session = acc.id; accountSave(); toast('欢迎回来，' + acc.nickname);
      }
      renderAll(); break;
    }
    case 'pickAvatar': {
      const acc = currentAccount();
      if (!acc) break;
      acc.avatar = el.dataset.val; accountSave(); renderAll(); toast('头像已更新'); break;
    }
    case 'saveProfile': {
      const acc = currentAccount();
      if (!acc) break;
      const nick = document.getElementById('profNick').value.trim();
      if (nick) acc.nickname = nick;
      acc.bio = document.getElementById('profBio').value;
      accountSave(); renderAll(); toast('资料已保存'); break;
    }
    case 'logout': STATE.session = ''; accountSave(); renderAll(); toast('已退出登录'); break;
    case 'downloadLink': break;
  }
});

document.addEventListener('input', e => {
  const id = e.target.id;
  if (id === 'instantInput') { STATE.instantText = e.target.value; const pos = e.target.selectionStart; renderPage(); const inp = document.getElementById('instantInput'); if (inp) { inp.focus(); inp.setSelectionRange(pos, pos); } }
  else if (id === 'searchInput') { STATE.searchText = e.target.value; const pos = e.target.selectionStart; renderPage(); const inp = document.getElementById('searchInput'); if (inp) { inp.focus(); inp.setSelectionRange(pos, pos); } }
  else if (id === 'customBg' || id === 'customBtn') {
    saveSetting('accent', 'custom');
    if (id === 'customBg') saveSetting('bgColor', parseInt(e.target.value.slice(1), 16));
    else saveSetting('buttonColor', parseInt(e.target.value.slice(1), 16));
    applyTheme();
  }
});
document.addEventListener('keydown', e => {
  if (e.key === 'Escape' && STATE.sheet) { closeModal(); return; }
  if (e.key === 'Enter') {
    if (e.target.id === 'instantInput' || e.target.id === 'searchInput' || e.target.id === 'surfInput') {
      e.target.dispatchEvent(new KeyboardEvent('click'));
    }
  }
});

/* ============ 启动 ============ */
bindNavDrag();
applyTheme();
renderAll();
setInterval(timerTick, 200);
let lastDesktop = window.matchMedia && window.matchMedia('(min-width: 860px)').matches;
window.addEventListener('resize', () => {
  const desktop = window.matchMedia && window.matchMedia('(min-width: 860px)').matches;
  if (desktop !== lastDesktop) { lastDesktop = desktop; renderPage(); }
  syncNavSpot();
});

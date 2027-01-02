/* 轻light 网页版工具面板：全部 29 项与 Flutter 源码 tool_bundle.dart / visual_tools.dart 对齐 */
'use strict';

const $ = (root, sel) => root.querySelector(sel);
const $$ = (root, sel) => Array.from(root.querySelectorAll(sel));

function fieldLabel(icon, text, first = false) {
  return `<div class="field-label${first ? ' first' : ''}">${ico(icon, 14)}${esc(text)}</div>`;
}
function fieldBox(id, value, hint, multi = false) {
  const v = esc(value || '');
  if (multi) return `<textarea class="field-box multi" id="${id}" placeholder="${esc(hint || '')}">${v}</textarea>`;
  return `<input class="field-box" id="${id}" type="text" value="${v}" placeholder="${esc(hint || '')}">`;
}
function btnRow(buttons) {
  return `<div class="btn-row">${buttons.map(b =>
    `<button type="button" class="qbtn${b.solid ? ' solid' : ''}" data-act="${b.act}">${ico(b.icon || 'docText', 16)}${esc(b.label)}</button>`
  ).join('')}</div>`;
}
function resultCardHtml(id, title, value = '', error = '', hint = '', large = false) {
  return `<div class="result-card" data-result="${id}">${resultCardInner(title, value, error, hint, large)}</div>`;
}
function resultCardInner(title, value, error, hint, large) {
  const head = `<div class="result-head"><div class="field-label">${ico('docText', 14)}${esc(title)}</div>` +
    (value && !error ? `<button type="button" class="copy-pill" data-copy-result="${esc(title)}">${ico('docOnDoc', 13)}复制</button>` : '') + `</div>`;
  let body;
  if (error) body = `<div class="result-error">${esc(error)}</div>`;
  else if (value) body = `<div class="output-box${large ? ' large' : ''}">${esc(value)}</div>`;
  else body = `<div class="result-hint">${esc(hint || '操作后自动显示结果')}</div>`;
  return head + body;
}
function setResult(root, id, title, value, error, hint, large) {
  const el = $(root, `[data-result="${id}"]`);
  if (el) el.innerHTML = resultCardInner(title, value, error, hint, large);
}
function kvList(rows) {
  return `<div class="glass-group kv-list">${rows.map(([icon, name, val]) =>
    `<div class="kv-row">${ico(icon, 16)}<span class="kv-name">${esc(name)}</span><span class="kv-val">${esc(val)}</span></div>`
  ).join('')}</div>`;
}
function chips(options, selected, act, styleFn) {
  return `<div class="chip-wrap">${options.map((o, i) => {
    const label = typeof o === 'string' ? o : o.label;
    const val = typeof o === 'string' ? o : o.value;
    const st = styleFn ? styleFn(o, i) : '';
    return `<button type="button" class="qbtn chip${selected === val ? ' selected' : ''}" data-act="${act}" data-val="${esc(val)}"${st ? ` style="${st}"` : ''}>${esc(label)}</button>`;
  }).join('')}</div>`;
}
function nativeNotice(text) {
  return `<div class="paper-card" style="margin-top:12px"><div class="pad" style="font-size:12px;color:var(--label3);display:flex;gap:7px;align-items:flex-start">${ico('infoCircle', 15)}${esc(text)}</div></div>`;
}

/* ============ 全局计时器状态（跨页面保留） ============ */
const TIMERS = {
  hourglass: {
    mode: 'countdown',
    durationMs: 5 * 60 * 1000, remainingMs: 5 * 60 * 1000,
    countdownRunning: false, endAt: 0,
    stopwatchMs: 0, stopwatchRunning: false, swStartAt: 0, laps: [],
  },
  pomodoro: {
    phase: 0, minutes: [25, 5, 15], names: ['专注', '短休', '长休'],
    remainingMs: 25 * 60 * 1000, running: false, endAt: 0,
    completed: STATE.pomodoroCompleted,
  },
};
function fmtClock(ms) {
  const neg = ms < 0; ms = Math.abs(ms);
  const total = Math.floor(ms / 1000);
  const h = Math.floor(total / 3600), m = Math.floor(total % 3600 / 60), s = total % 60;
  const cs = Math.floor(ms % 1000 / 10);
  return (neg ? '-' : '') + (h > 0 ? `${p2(h)}:${p2(m)}:${p2(s)}` : `${p2(m)}:${p2(s)}`) + (h > 0 ? '' : `.${p2(cs)}`);
}
function timerTick() {
  const now = Date.now();
  const h = TIMERS.hourglass;
  if (h.countdownRunning) {
    h.remainingMs = Math.max(0, h.endAt - now);
    if (h.remainingMs <= 0) { h.countdownRunning = false; toast('时间到了'); }
  }
  if (h.stopwatchRunning) h.stopwatchMs = h.swBaseMs + (now - h.swStartAt);
  const p = TIMERS.pomodoro;
  if (p.running) {
    p.remainingMs = Math.max(0, p.endAt - now);
    if (p.remainingMs <= 0) {
      p.running = false;
      toast(p.phase === 0 ? '专注完成，休息一下' : '休息结束，开始专注');
      if (p.phase === 0) { p.completed++; STATE.pomodoroCompleted = p.completed; Store.set('pomodoroCompleted', p.completed); }
    }
  }
  $$({ querySelectorAll: (s) => document.querySelectorAll(s) }, '[data-timer]').forEach(el => {
    const key = el.dataset.timer;
    if (key === 'hourglass') {
      const t = h.mode === 'countdown' ? fmtClock(Math.ceil(h.remainingMs / 1000) * 1000) : fmtClock(h.stopwatchMs);
      el.textContent = t;
    } else if (key === 'pomodoro') {
      el.textContent = fmtClock(Math.ceil(p.remainingMs / 1000) * 1000);
    }
  });
  $$({ querySelectorAll: (s) => document.querySelectorAll(s) }, '[data-progress]').forEach(el => {
    const key = el.dataset.progress;
    if (key === 'hourglass') el.style.width = `${clamp(100 - h.remainingMs / h.durationMs * 100, 0, 100)}%`;
    else if (key === 'pomodoro') el.style.width = `${clamp(100 - p.remainingMs / (p.minutes[p.phase] * 60000) * 100, 0, 100)}%`;
  });
}

/* ============ 声明式表单视图 ============ */
function renderFormTool(tool, seed) {
  const form = tool.form;
  const initial = form.initialText != null ? form.initialText : (seed || '');
  return `
    ${fieldLabel(form.fieldIcon, form.fieldLabel, true)}
    ${fieldBox('formInput', initial, form.hint, form.multiLine !== false)}
    ${btnRow([
      ...form.actions.map(a => ({ icon: a.icon, label: a.label, solid: !!a.solid, act: 'formAction', data: a.label })),
      { icon: 'docOnDoc', label: '复制', act: 'formCopy' },
    ])}
    ${resultCardHtml('formResult', form.outputLabel || '结果', '', '', form.live ? '输入后自动显示结果' : '点上方按钮查看结果', false)}
  `;
}
function mountFormTool(root, tool) {
  const form = tool.form;
  const input = $(root, '#formInput');
  const liveAction = form.actions.find(a => !a.fillInput) || form.actions[0];
  let lastLabel = liveAction.label;
  function run(action) {
    lastLabel = action.label;
    if (action.fillInput) input.value = action.fillInput(input.value);
    try {
      const out = action.run(input.value);
      setResult(root, 'formResult', form.outputLabel || `${lastLabel}结果`, out, '', form.live ? '输入后自动显示结果' : `点上方「${lastLabel}」查看结果`, false);
    } catch (e) {
      setResult(root, 'formResult', form.outputLabel || `${lastLabel}结果`, '', errMsg(e), '', false);
    }
  }
  if (form.live && input.value.trim()) run(liveAction);
  input.addEventListener('input', () => {
    if (!form.live) return;
    if (!input.value.trim()) setResult(root, 'formResult', form.outputLabel || `${lastLabel}结果`, '', '', '输入后自动显示结果', false);
    else run(liveAction);
  });
  root.addEventListener('click', e => {
    const b = e.target.closest('[data-act="formAction"]');
    if (b) {
      const a = form.actions.find(x => x.label === b.dataset.data);
      if (a) run(a);
      return;
    }
    if (e.target.closest('[data-act="formCopy"]')) {
      const el = $(root, '[data-result="formResult"] .output-box');
      copyText(el ? el.textContent : '');
      return;
    }
    if (e.target.closest('[data-copy-result]')) {
      const el = $(root, '[data-result="formResult"] .output-box');
      copyText(el ? el.textContent : '');
    }
  });
}

/* ============ 自定义面板 ============ */
const PANELS = {};

PANELS.count = {
  render(seed) {
    return `${fieldLabel('textAlign', '粘贴文本（实时统计）', true)}
      ${fieldBox('countInput', seed, '输入或粘贴任意文本', true)}
      ${btnRow([{ icon: 'docOnDoc', label: '复制统计', act: 'copyStats' }])}
      <div id="countRows">${kvList(countDetails(seed || ''))}</div>`;
  },
  mount(root) {
    const input = $(root, '#countInput');
    const update = () => { $(root, '#countRows').innerHTML = kvList(countDetails(input.value)); };
    input.addEventListener('input', update);
    root.addEventListener('click', e => {
      if (e.target.closest('[data-act="copyStats"]')) {
        copyText(countDetails(input.value).map(r => `${r[1]}：${r[2]}`).join('\n'), '已复制统计结果');
      }
    });
  },
};

PANELS.replace = {
  render(seed) {
    return `${fieldLabel('docText', '原文', true)}
      ${fieldBox('repText', seed, '粘贴要处理的原文', true)}
      ${fieldLabel('search', '查找内容')}
      ${fieldBox('repFrom', '', '输入要查找的文字')}
      ${fieldLabel('swap', '替换为')}
      ${fieldBox('repTo', '', '留空表示删除查找到的内容')}
      <div class="form-row" style="margin:14px 0">
        <button type="button" class="qbtn chip" id="repCase" data-act="caseToggle"></button>
        <span style="flex:1"></span><span style="font-size:12px;color:var(--label3)" id="repHits"></span>
      </div>
      <div id="repResult">${resultCardHtml('replace', '替换结果', '', '', '填入查找内容后自动显示替换结果')}</div>`;
  },
  mount(root) {
    const text = $(root, '#repText'), from = $(root, '#repFrom'), to = $(root, '#repTo');
    const caseBtn = $(root, '#repCase'), hits = $(root, '#repHits');
    let sensitive = false;
    const update = () => {
      caseBtn.className = 'qbtn chip' + (sensitive ? ' selected' : '');
      caseBtn.innerHTML = `${ico('textformat', 13)}区分大小写：${sensitive ? '开' : '关'}`;
      const f = from.value;
      if (!f || !text.value) {
        hits.textContent = '命中 0 处';
        setResult(root, 'replace', '替换结果', '', '', '填入查找内容后自动显示替换结果', false);
        return;
      }
      const src = sensitive ? text.value : text.value.toLowerCase();
      const needle = sensitive ? f : f.toLowerCase();
      hits.textContent = `命中 ${src.split(needle).length - 1} 处`;
      let out;
      if (!sensitive) {
        const re = new RegExp(f.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'), 'gi');
        out = text.value.replace(re, () => to.value);
      } else out = text.value.split(f).join(to.value);
      setResult(root, 'replace', '替换结果', out, '', '填入查找内容后自动显示替换结果', false);
    };
    [text, from, to].forEach(el => el.addEventListener('input', update));
    root.addEventListener('click', e => {
      if (e.target.closest('[data-act="caseToggle"]')) { sensitive = !sensitive; update(); }
      if (e.target.closest('[data-copy-result]')) copyText($(root, '[data-result="replace"] .output-box')?.textContent || '');
    });
    update();
  },
};

function hslText(hex) {
  const h = hslOf(hex);
  return `hsl(${Math.round(h.h)}°, ${Math.round(h.s * 100)}%, ${Math.round(h.l * 100)}%)`;
}
function hsvToHex(h, s, v) { return rgbToHex(...hsvToRgb(h, s, v)); }
function downloadDataUrl(url, name) {
  const a = document.createElement('a');
  a.href = url; a.download = name;
  document.body.appendChild(a); a.click(); a.remove();
}
function imageToolPickerBlock(id, title) {
  return `${fieldLabel('image', title, true)}
    <div class="glass-group" style="padding:12px">
      <input type="file" id="${id}File" class="ql-file-input" accept="image/*">
      <label class="qbtn solid ql-file-btn" for="${id}File" id="${id}FileBtn">${ico('image', 16)}从相册选择图片</label>
      <div class="ql-image-meta" id="${id}Meta"></div>
    </div>`;
}
function bindImagePicker(root, id, onReady) {
  const input = $(root, `#${id}File`), meta = $(root, `#${id}Meta`), btn = $(root, `#${id}FileBtn`);
  input.addEventListener('change', () => {
    const file = input.files && input.files[0];
    if (!file) return;
    meta.textContent = '正在处理图片…';
    meta.className = 'ql-image-meta';
    const reader = new FileReader();
    reader.onerror = () => { meta.textContent = '图片处理失败：无法读取文件'; meta.className = 'ql-image-meta err'; };
    reader.onload = () => {
      const img = new Image();
      img.onerror = () => { meta.textContent = '图片处理失败：无法解码图片'; meta.className = 'ql-image-meta err'; };
      img.onload = () => {
        const c = document.createElement('canvas');
        c.width = img.naturalWidth; c.height = img.naturalHeight;
        const ctx = c.getContext('2d', { willReadFrequently: true });
        ctx.drawImage(img, 0, 0);
        const data = ctx.getImageData(0, 0, c.width, c.height).data;
        btn.innerHTML = ico('image', 16) + '重新选择图片';
        meta.textContent = `${file.name} · ${c.width} × ${c.height}`;
        onReady({ name: file.name, width: c.width, height: c.height, data });
      };
      img.src = reader.result;
    };
    reader.readAsDataURL(file);
  });
}

/* 颜色调色台：合并旧「颜色转换」与「互补色」，对齐 _ColorPanel 与 QColorPicker */
PANELS.color = {
  render(seed) {
    const s = String(seed || '').trim();
    const m = s.match(/^#?([0-9a-fA-F]{6})$/);
    const rgb = s.match(/^rgb\(\s*(\d{1,3})\s*,\s*(\d{1,3})\s*,\s*(\d{1,3})\s*\)$/);
    let initial = '#B54D08';
    if (m) initial = '#' + m[1].toUpperCase();
    else if (rgb) initial = rgbToHex(...rgb.slice(1).map(v => clamp(parseInt(v, 10), 0, 255)));
    return `${fieldLabel('drop', '输入色号或拖动色轮调色', true)}
      <div class="glass-group" style="padding:12px">
        <div class="color-tool-preview-row">
          <span class="color-tool-preview" id="colorToolPreview"></span>
          <span class="color-tool-readout"><div class="color-tool-hex" id="colorToolHexReadout"></div>
            <div class="color-tool-sub" id="colorToolSubReadout"></div></span>
        </div>
        <div style="height:12px"></div>
        <div class="color-tool-cap">HEX 色号（支持 #F97316 / #F73 / F97316）</div>
        ${fieldBox('colorToolHex', initial, '#B54D08')}
        <div style="height:10px"></div>
        <div class="color-tool-cap">RGB 通道（0~255）</div>
        <div class="color-tool-rgb">
          <label><span>R 红</span><input class="field-box" id="colorToolR" type="text" inputmode="numeric"></label>
          <label><span>G 绿</span><input class="field-box" id="colorToolG" type="text" inputmode="numeric"></label>
          <label><span>B 蓝</span><input class="field-box" id="colorToolB" type="text" inputmode="numeric"></label>
        </div>
        <div class="color-tool-error" id="colorToolError"></div>
      </div>
      ${fieldLabel('paintbrush', '色轮与预设色（拖动或点选）')}
      <div class="glass-group" style="padding:12px">
        <div class="color-wheel-wrap"><canvas id="colorToolWheel" class="color-wheel" width="176" height="176" aria-label="色轮"></canvas></div>
        <div class="range-row" style="margin-top:6px"><span class="color-tool-cap" style="width:30px;flex:none">明度</span>
          <input type="range" id="colorToolValue" min="0.05" max="1" step="0.005"></div>
        <div class="color-swatch-list" style="margin-top:10px;gap:10px">
          ${Q_COLOR_SWATCHES.map(c => `<button type="button" class="color-swatch-btn round" data-act="colorToolSwatch" data-val="${c}" style="background:${c}" title="${c}"></button>`).join('')}
        </div>
      </div>
      ${fieldLabel('invert', '点色卡一键复制')}
      <div id="colorToolCards"></div>
      <div style="height:12px"></div>
      ${resultCardHtml('colorToolResult', '完整色值', '', '', '输入色号或点选颜色后自动显示')}`;
  },
  mount(root, opts) {
    const s = String((opts && opts.seed) || '').trim();
    const m = s.match(/^#?([0-9a-fA-F]{6})$/);
    const rgb = s.match(/^rgb\(\s*(\d{1,3})\s*,\s*(\d{1,3})\s*,\s*(\d{1,3})\s*\)$/);
    const initial = m ? '#' + m[1].toUpperCase() :
      (rgb ? rgbToHex(...rgb.slice(1).map(v => clamp(parseInt(v, 10), 0, 255))) : '#B54D08');
    const WHEEL = 176, RING = 14, DISC_R = WHEEL / 2 - RING - 2;
    const hexEl = $(root, '#colorToolHex'), rEl = $(root, '#colorToolR'), gEl = $(root, '#colorToolG'), bEl = $(root, '#colorToolB');
    const valEl = $(root, '#colorToolValue'), errEl = $(root, '#colorToolError');
    const wheel = $(root, '#colorToolWheel');
    let color = '#B54D08', copied = null;

    function drawWheel(h, s, v) {
      const dpr = Math.min(window.devicePixelRatio || 1, 2);
      if (wheel.width !== WHEEL * dpr) { wheel.width = WHEEL * dpr; wheel.height = WHEEL * dpr; }
      wheel.style.width = WHEEL + 'px'; wheel.style.height = WHEEL + 'px';
      const ctx = wheel.getContext('2d');
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      ctx.clearRect(0, 0, WHEEL, WHEEL);
      const cx = WHEEL / 2, cy = WHEEL / 2, outerR = WHEEL / 2 - 1;
      ctx.lineWidth = RING + 1;
      for (let a = 0; a < 360; a += 1) {
        ctx.beginPath(); ctx.strokeStyle = hsvToHex(a, 1, 1);
        ctx.arc(cx, cy, outerR - RING / 2, a * Math.PI / 180, (a + 1.3) * Math.PI / 180);
        ctx.stroke();
      }
      ctx.save();
      ctx.beginPath(); ctx.arc(cx, cy, DISC_R, 0, Math.PI * 2); ctx.clip();
      ctx.fillStyle = hsvToHex(h, 1, v); ctx.fillRect(0, 0, WHEEL, WHEEL);
      const grad = ctx.createRadialGradient(cx, cy, 0, cx, cy, DISC_R);
      grad.addColorStop(0, `rgba(255,255,255,${v})`);
      grad.addColorStop(1, 'rgba(255,255,255,0)');
      ctx.fillStyle = grad; ctx.fillRect(0, 0, WHEEL, WHEEL);
      ctx.restore();
      ctx.beginPath(); ctx.arc(cx, cy, DISC_R, 0, Math.PI * 2);
      ctx.strokeStyle = 'rgba(255,255,255,.35)'; ctx.lineWidth = 1; ctx.stroke();
      const ang = h * Math.PI / 180;
      const mr = s >= 0.999 ? outerR - RING / 2 : s * DISC_R;
      const mx = cx + Math.cos(ang) * mr, my = cy + Math.sin(ang) * mr;
      ctx.beginPath(); ctx.arc(mx, my, 6, 0, Math.PI * 2);
      ctx.fillStyle = '#FFFFFF'; ctx.fill();
      ctx.beginPath(); ctx.arc(mx, my, 4.2, 0, Math.PI * 2);
      ctx.fillStyle = rgbToHex(...hsvToRgb(h, s, v)); ctx.fill();
      ctx.strokeStyle = 'rgba(0,0,0,.45)'; ctx.lineWidth = 1; ctx.stroke();
    }

    function updateCards() {
      const [r, g, b] = hexToRgb(color);
      const inv = rgbToHex(255 - r, 255 - g, 255 - b);
      const gv = Math.round(r * 0.299 + g * 0.587 + b * 0.114);
      const gray = rgbToHex(gv, gv, gv);
      $(root, '#colorToolCards').innerHTML = [
        ['origin', '原色', color], ['inverse', '互补色', inv], ['gray', '灰度色', gray],
      ].map(([k, title, c]) => {
        const [rr, gg, bb] = hexToRgb(c);
        return `<button type="button" class="color-card${copied === k ? ' copied' : ''}" data-act="colorToolCopy" data-key="${k}" data-val="${c}">
          <span class="color-block" style="background:${c}"></span>
          <span class="color-meta"><div class="color-name">${title}</div><div class="color-hex">${c}</div><div class="color-rgb">rgb(${rr}, ${gg}, ${bb})</div></span>
          ${ico(copied === k ? 'checkmark' : 'docOnDoc', 15)}
        </button>`;
      }).join('');
    }

    function apply(hex, syncHex = true, syncRgb = true) {
      color = hex; copied = null;
      const [r, g, b] = hexToRgb(hex);
      if (syncHex) hexEl.value = hex;
      if (syncRgb) { rEl.value = r; gEl.value = g; bEl.value = b; }
      errEl.textContent = '';
      $(root, '#colorToolPreview').style.background = hex;
      $(root, '#colorToolHexReadout').textContent = hex;
      $(root, '#colorToolSubReadout').textContent = `rgb(${r}, ${g}, ${b}) · ${hslText(hex)}`;
      const hsv = rgbToHsv(r, g, b);
      valEl.value = Math.max(0.05, hsv.v).toFixed(3);
      drawWheel(hsv.h, hsv.s, Math.max(0.05, hsv.v));
      updateCards();
      setResult(root, 'colorToolResult', '完整色值', `${hex} · rgb(${r}, ${g}, ${b}) · ${hslText(hex)}`);
    }

    hexEl.addEventListener('input', () => {
      const r = fmtColor(hexEl.value);
      if (!r.ok || !r.hex) { errEl.textContent = r.err || '色号格式有误'; return; }
      apply(r.hex, false, true);
    });
    hexEl.addEventListener('blur', () => { if (fmtColor(hexEl.value).ok) hexEl.value = color; });
    const fromRgb = () => {
      const cr = parseInt(rEl.value.trim(), 10), cg = parseInt(gEl.value.trim(), 10), cb = parseInt(bEl.value.trim(), 10);
      if ([cr, cg, cb].some(v => !Number.isInteger(v) || v < 0 || v > 255)) {
        errEl.textContent = 'R / G / B 请填 0~255 的整数'; return;
      }
      apply(rgbToHex(cr, cg, cb), true, false);
    };
    [rEl, gEl, bEl].forEach(el => el.addEventListener('input', fromRgb));
    valEl.addEventListener('input', () => {
      const [r, g, b] = hexToRgb(color);
      const hsv = rgbToHsv(r, g, b);
      apply(hsvToHex(hsv.h, hsv.s, clamp(parseFloat(valEl.value), 0.05, 1)), true, true);
    });

    function wheelEmit(e) {
      const rect = wheel.getBoundingClientRect();
      const dx = (e.clientX - rect.left) * WHEEL / rect.width - WHEEL / 2;
      const dy = (e.clientY - rect.top) * WHEEL / rect.height - WHEEL / 2;
      const dist = Math.hypot(dx, dy);
      const ang = (Math.atan2(dy, dx) * 180 / Math.PI + 360) % 360;
      const [r, g, b] = hexToRgb(color);
      const hsv = rgbToHsv(r, g, b);
      const sat = dist >= DISC_R + 2 ? hsv.s : clamp(dist / DISC_R, 0, 1);
      apply(hsvToHex(ang, sat, Math.max(0.05, hsv.v)), true, true);
    }
    wheel.addEventListener('pointerdown', e => { wheel.setPointerCapture(e.pointerId); wheelEmit(e); });
    wheel.addEventListener('pointermove', e => { if (wheel.hasPointerCapture(e.pointerId)) wheelEmit(e); });
    wheel.addEventListener('pointerup', e => { if (wheel.hasPointerCapture(e.pointerId)) wheel.releasePointerCapture(e.pointerId); });

    root.addEventListener('click', e => {
      const sw = e.target.closest('[data-act="colorToolSwatch"]');
      if (sw) { apply(sw.dataset.val, true, true); return; }
      const card = e.target.closest('[data-act="colorToolCopy"]');
      if (card) { copied = card.dataset.key; updateCards(); copyText(card.dataset.val, `已复制 ${card.dataset.val}`); return; }
      if (e.target.closest('[data-copy-result]')) copyText($(root, '[data-result="colorToolResult"] .output-box')?.textContent || '');
    });
    apply(initial, true, true);
  },
};

/* 像素转化：选图 → 按长边格数块内平均色重采样 → 无锯齿像素画与 PNG 保存 */
PANELS.pixel = {
  render() {
    return `${imageToolPickerBlock('px', '选一张图片转成像素画')}
      ${fieldLabel('grid', '像素格数（按长边）')}
      <div class="glass-group" style="padding:12px"><div class="choice-grid">
        ${[16, 24, 32, 48, 64].map(n => `<button type="button" class="qbtn chip${n === 32 ? ' selected' : ''}" data-act="pxSize" data-val="${n}">${n} 格</button>`).join('')}
      </div></div>
      <div id="pxResult"></div>`;
  },
  mount(root) {
    let size = 32, src = null, pngUrl = '';
    const result = $(root, '#pxResult');
    function build() {
      if (!src) return;
      const { cols, rows } = gridDims(src.width, src.height, size);
      const grid = samplePixelGrid(src.data, src.width, src.height, cols, rows);
      const cell = 10;
      const canvas = document.createElement('canvas');
      canvas.width = cols * cell; canvas.height = rows * cell;
      const ctx = canvas.getContext('2d');
      ctx.imageSmoothingEnabled = false;
      ctx.fillStyle = '#10141C'; ctx.fillRect(0, 0, canvas.width, canvas.height);
      const colors = new Set();
      for (let y = 0; y < rows; y++) for (let x = 0; x < cols; x++) {
        const [r, g, b] = grid[y][x];
        ctx.fillStyle = `rgb(${r},${g},${b})`;
        ctx.fillRect(x * cell, y * cell, cell, cell);
        colors.add((r << 16) | (g << 8) | b);
      }
      pngUrl = canvas.toDataURL('image/png');
      result.innerHTML = `${fieldLabel('drop', '像素效果预览')}
        <div class="glass-group" style="padding:12px">
          <img class="pixel-preview" id="pxPreview" src="${pngUrl}" alt="像素画预览" width="${canvas.width}" height="${canvas.height}">
          <div class="visual-stat-row"><span>${cols} × ${rows} 像素 · ${colors.size} 种颜色</span>
            <button type="button" class="qbtn compact" data-act="pxSave">${ico('share', 15)}保存 PNG</button></div>
        </div>`;
    }
    root.addEventListener('click', e => {
      const sz = e.target.closest('[data-act="pxSize"]');
      if (sz) {
        size = +sz.dataset.val;
        $$(root, '[data-act="pxSize"]').forEach(b => b.classList.toggle('selected', b === sz));
        build(); return;
      }
      if (e.target.closest('[data-act="pxSave"]')) {
        if (!pngUrl) { toast('请先选择图片'); return; }
        downloadDataUrl(pngUrl, '轻light像素画.png');
        toast('像素画 PNG 已保存');
      }
    });
    bindImagePicker(root, 'px', info => { src = info; build(); });
  },
};

/* 拼豆转化：38 色拼豆色板 A1~H3 最近色映射 → 带色号图纸、用量清单、复制与 PNG 保存 */
PANELS.bead = {
  render() {
    return `${imageToolPickerBlock('bd', '选一张图片转成拼豆图纸')}
      ${fieldLabel('grid', '拼豆宽度（按原图比例自动算高度）')}
      <div class="glass-group" style="padding:12px"><div class="choice-grid">
        ${[16, 24, 32, 40].map(n => `<button type="button" class="qbtn chip${n === 24 ? ' selected' : ''}" data-act="bdSize" data-val="${n}">${n} 格</button>`).join('')}
      </div></div>
      ${fieldLabel('drop', '38 色拼豆色板 A1~H3')}
      <div class="glass-group" style="padding:10px 12px"><div class="bead-palette">
        ${BEAD_PALETTE.map(b => `<span class="bead-chip" style="background:${b.hex}" title="${b.code} ${b.name} ${b.hex}">${b.code}</span>`).join('')}
      </div></div>
      <div id="bdResult"></div>`;
  },
  mount(root) {
    let size = 24, src = null, tally = [], chartUrl = '';
    const result = $(root, '#bdResult');
    function build() {
      if (!src) return;
      const { cols, rows } = gridDims(src.width, src.height, size);
      const grid = samplePixelGrid(src.data, src.width, src.height, cols, rows);
      const indices = grid.map(row => row.map(([r, g, b]) => beadNearestIndex(r, g, b)));
      tally = beadTally(indices);
      const cell = 20, pad = 6;
      const canvas = document.createElement('canvas');
      canvas.width = cols * cell + pad * 2; canvas.height = rows * cell + pad * 2;
      const ctx = canvas.getContext('2d');
      ctx.fillStyle = '#141921'; ctx.fillRect(0, 0, canvas.width, canvas.height);
      ctx.textAlign = 'center'; ctx.textBaseline = 'middle';
      ctx.font = '700 7.5px ui-monospace, monospace';
      for (let y = 0; y < rows; y++) for (let x = 0; x < cols; x++) {
        const bead = BEAD_PALETTE[indices[y][x]];
        const px = pad + x * cell, py = pad + y * cell;
        ctx.fillStyle = bead.hex; ctx.fillRect(px, py, cell, cell);
        ctx.strokeStyle = 'rgba(255,255,255,.4)'; ctx.lineWidth = .4;
        ctx.strokeRect(px + .2, py + .2, cell - .4, cell - .4);
        ctx.fillStyle = luminance(bead.hex) > 0.45 ? '#111111' : '#FFFFFF';
        ctx.fillText(bead.code, px + cell / 2, py + cell / 2 + .5);
      }
      chartUrl = canvas.toDataURL('image/png');
      result.innerHTML = `${fieldLabel('squares', '拼豆色号图纸')}
        <div class="glass-group" style="padding:12px;overflow-x:auto"><img class="bead-chart" src="${chartUrl}" alt="拼豆色号图纸" width="${canvas.width}" height="${canvas.height}"></div>
        <div class="visual-stat-row"><span>共 ${cols} × ${rows} 颗 · ${tally.length} 种色号</span>
          <button type="button" class="qbtn compact" data-act="bdSave">${ico('share', 15)}保存图纸</button></div>
        <div style="height:14px"></div>
        ${fieldLabel('docText', '色号用量清单')}
        <div class="glass-group" style="padding:4px 0">
          ${tally.map(({ bead, count }) => `<div class="bead-tally-row">
            <span class="bead-tally-swatch" style="background:${bead.hex}"></span>
            <span class="bead-tally-code">${bead.code}</span><span class="bead-tally-name">${bead.name}</span>
            <span class="bead-tally-count">× ${count}</span></div>`).join('')}
          <div style="padding:10px 12px 4px"><button type="button" class="qbtn compact" data-act="bdCopy">${ico('docOnDoc', 15)}复制色号清单</button></div>
        </div>`;
    }
    root.addEventListener('click', e => {
      const sz = e.target.closest('[data-act="bdSize"]');
      if (sz) {
        size = +sz.dataset.val;
        $$(root, '[data-act="bdSize"]').forEach(b => b.classList.toggle('selected', b === sz));
        build(); return;
      }
      if (e.target.closest('[data-act="bdSave"]')) {
        if (!chartUrl) { toast('请先选择图片'); return; }
        downloadDataUrl(chartUrl, '轻light拼豆图纸.png');
        toast('拼豆图纸 PNG 已保存');
      }
      if (e.target.closest('[data-act="bdCopy"]')) {
        copyText(tally.map(({ bead, count }) => `${bead.code} ${bead.name} ${bead.hex} × ${count} 颗`).join('\n'), '已复制拼豆色号清单');
      }
    });
    bindImagePicker(root, 'bd', info => { src = info; build(); });
  },
};

PANELS.password = {
  render() {
    const pw = generatePassword(16);
    return `${fieldLabel('key', '长度', true)}
      <div class="glass-group" style="padding:10px 14px">${kvList([['number', '字符数', '16']])}</div>
      <div class="range-row" style="margin:16px 0 4px"><input type="range" id="pwLen" min="8" max="40" step="1" value="16"></div>
      ${btnRow([{ icon: 'arrowClockwise', label: '重新生成', solid: true, act: 'pwGen' }, { icon: 'docOnDoc', label: '复制', act: 'pwCopy' }])}
      ${fieldLabel('key', '密码')}
      <div class="output-box large" id="pwOut">${esc(pw)}</div>`;
  },
  mount(root) {
    const len = $(root, '#pwLen'), out = $(root, '#pwOut');
    const gen = () => { out.textContent = generatePassword(+len.value); $(root, '.kv-val').textContent = len.value; };
    len.addEventListener('input', gen);
    root.addEventListener('click', e => {
      if (e.target.closest('[data-act="pwGen"]')) gen();
      if (e.target.closest('[data-act="pwCopy"]')) copyText(out.textContent);
    });
  },
};

PANELS.calc = {
  render(seed) {
    const keys = [['7', '8', '9', '÷'], ['4', '5', '6', '×'], ['1', '2', '3', '−'], ['0', '.', '(', ')'], ['C', '⌫', '+', '=']];
    return `${fieldLabel('calc', '算式（可直接输入或点按键）', true)}
      ${fieldBox('calcExpr', seed || '', '(12 + 8) * 3 / 4')}
      <div style="height:6px"></div>
      <div id="calcResult">${resultCardHtml('calc', '结果', '', '', '点按键或输入算式后自动计算', true)}</div>
      <div class="glass-group" style="padding:10px;margin-top:14px"><div class="calc-keys">${keys.flat().map(k =>
        `<button type="button" class="calc-key${(k === '=' || k === 'C') ? ' accent' : ''}" data-act="calcKey" data-val="${esc(k)}">${esc(k)}</button>`
      ).join('')}</div></div>`;
  },
  mount(root) {
    const expr = $(root, '#calcExpr');
    const update = () => {
      try { setResult(root, 'calc', '结果', calcExpr(expr.value), '', '点按键或输入算式后自动计算', true); }
      catch (e) { setResult(root, 'calc', '结果', '', errMsg(e), '', true); }
    };
    expr.addEventListener('input', update);
    root.addEventListener('click', e => {
      const b = e.target.closest('[data-act="calcKey"]');
      if (!b) { if (e.target.closest('[data-copy-result]')) copyText($(root, '[data-result="calc"] .output-box')?.textContent || ''); return; }
      const k = b.dataset.val;
      if (k === 'C') expr.value = '';
      else if (k === '⌫') expr.value = expr.value.slice(0, -1);
      else if (k === '=') {
        try { expr.value = calcExpr(expr.value); toast('= ' + expr.value); }
        catch (err) { toast(errMsg(err)); }
      } else expr.value += k;
      update();
    });
    update();
  },
};

PANELS.percent = {
  render(seed) {
    return `${fieldLabel('number', '基数 / 原值', true)}${fieldBox('pcA', seed || '', '例如 200')}
      ${fieldLabel('percent', '比较值 / 百分比')}${fieldBox('pcB', '', '例如 50（占比）或 250（增长后）')}
      <div style="height:14px"></div>
      <div id="pcRows">${kvList([['percent', '占比', '—'], ['calc', '求百分比', '—'], ['swap', '增长率', '—']])}</div>`;
  },
  mount(root) {
    const a = $(root, '#pcA'), b = $(root, '#pcB');
    const run = (fn, raw) => {
      if (!a.value.trim() || !raw.trim()) return '—';
      try { return fn(`${a.value.trim()} ${raw.trim()}`); } catch (e) { return errMsg(e); }
    };
    const update = () => {
      $(root, '#pcRows').innerHTML = kvList([
        ['percent', '占比', run(percentRatio, b.value)],
        ['calc', '求百分比', run(percentOf, b.value)],
        ['swap', '增长率', run(percentGrowth, b.value)],
      ]);
    };
    a.addEventListener('input', update); b.addEventListener('input', update);
  },
};

PANELS.unit = {
  render(seed) {
    return `${fieldLabel('number', '数值', true)}${fieldBox('unVal', seed || '', '例如 10')}
      ${fieldLabel('swap', '换算方式')}
      <div class="glass-group" style="padding:10px">
        ${chips(UNIT_PAIRS.map(u => u.label), UNIT_PAIRS[0].label, 'unitPair')}
        <div class="form-row" style="margin-top:10px"><span id="unDir" style="font-size:13px;font-weight:500;color:var(--accent)"></span><span style="flex:1"></span>
          <button type="button" class="qbtn chip" data-act="unitReverse">${ico('swap', 13)}反向</button></div>
      </div>
      <div style="height:14px"></div>
      <div id="unResult">${resultCardHtml('unit', '换算结果', '', '', '输入数值后自动换算', true)}</div>`;
  },
  mount(root) {
    let idx = 0, reversed = false;
    const val = $(root, '#unVal');
    const update = () => {
      const pair = UNIT_PAIRS[idx];
      $(root, '#unDir').textContent = `当前：${reversed ? pair.reverse : pair.forward}`;
      if (!val.value.trim()) { setResult(root, 'unit', '换算结果', '', '', '输入数值后自动换算', true); return; }
      try { setResult(root, 'unit', '换算结果', (reversed ? pair.inv : pair.fn)(val.value.trim()), '', '', true); }
      catch (e) { setResult(root, 'unit', '换算结果', '', errMsg(e), '', true); }
    };
    val.addEventListener('input', update);
    root.addEventListener('click', e => {
      const p = e.target.closest('[data-act="unitPair"]');
      if (p) { idx = Math.max(0, UNIT_PAIRS.findIndex(u => u.label === p.dataset.val)); update(); return; }
      if (e.target.closest('[data-act="unitReverse"]')) { reversed = !reversed; update(); return; }
      if (e.target.closest('[data-copy-result]')) copyText($(root, '[data-result="unit"] .output-box')?.textContent || '');
    });
    update();
  },
};

PANELS.timestamp = {
  render() {
    const now = new Date();
    const local = `${now.getFullYear()}-${p2(now.getMonth() + 1)}-${p2(now.getDate())}T${p2(now.getHours())}:${p2(now.getMinutes())}:${p2(now.getSeconds())}`;
    return `${fieldLabel('clock', '单位', true)}${chips(['秒', '毫秒'], '秒', 'tsUnit')}
      ${btnRow([{ icon: 'clock', label: '设为现在', solid: true, act: 'tsNow' }])}
      ${fieldLabel('calendar', '选择时间')}
      <div class="glass-group" style="padding:12px"><input type="datetime-local" class="field-box" id="tsDate" value="${local}"></div>
      <div style="height:14px"></div>
      ${resultCardHtml('tsStamp', '时间戳', '', '', '', true)}
      <div style="height:10px"></div>
      ${resultCardHtml('tsRead', '可读时间', '', '', '', false)}
      <div style="height:14px"></div>
      ${fieldLabel('clock', '反查：粘贴时间戳或日期')}${fieldBox('tsParse', '', '例如 1766769312 或 2026-01-01 12:00:00')}
      <div id="tsParseOut" style="margin-top:10px">${resultCardHtml('tsReverse', '反查结果', '', '', '输入时间戳或日期后自动转换')}</div>`;
  },
  mount(root) {
    let millis = false;
    const dateInput = $(root, '#tsDate'), parseInput = $(root, '#tsParse');
    const fmtDate = d => `${d.getFullYear()}-${p2(d.getMonth() + 1)}-${p2(d.getDate())} ${p2(d.getHours())}:${p2(d.getMinutes())}:${p2(d.getSeconds())}`;
    const update = () => {
      const d = new Date(dateInput.value);
      if (isNaN(d.getTime())) return;
      setResult(root, 'tsStamp', '时间戳', millis ? `${d.getTime()} 毫秒` : `${Math.floor(d.getTime() / 1000)} 秒`, '', '', true);
      setResult(root, 'tsRead', '可读时间', fmtDate(d), '', '', false);
    };
    const updateReverse = () => {
      const s = parseInput.value.trim();
      if (!s) { setResult(root, 'tsReverse', '反查结果', '', '', '输入时间戳或日期后自动转换', false); return; }
      const r = fmtStamp(s);
      setResult(root, 'tsReverse', '反查结果', r.ok ? r.text : '', r.ok ? '' : r.err, '', false);
    };
    dateInput.addEventListener('input', update);
    parseInput.addEventListener('input', updateReverse);
    root.addEventListener('click', e => {
      const u = e.target.closest('[data-act="tsUnit"]');
      if (u) {
        millis = u.dataset.val === '毫秒';
        $$({ querySelectorAll: s => root.querySelectorAll(s) }, '[data-act="tsUnit"]').forEach(b => b.classList.toggle('selected', b.dataset.val === u.dataset.val));
        update(); return;
      }
      if (e.target.closest('[data-act="tsNow"]')) {
        const n = new Date();
        dateInput.value = `${n.getFullYear()}-${p2(n.getMonth() + 1)}-${p2(n.getDate())}T${p2(n.getHours())}:${p2(n.getMinutes())}:${p2(n.getSeconds())}`;
        update(); return;
      }
      const c = e.target.closest('[data-copy-result]');
      if (c) {
        const card = c.closest('[data-result]');
        copyText(card?.querySelector('.output-box')?.textContent || '');
      }
    });
    update();
  },
};

PANELS.datediff = {
  render() {
    const today = new Date();
    const iso = d => `${d.getFullYear()}-${p2(d.getMonth() + 1)}-${p2(d.getDate())}`;
    const plus7 = new Date(today.getTime() + 7 * 86400000);
    return `${fieldLabel('date', '计算方式', true)}${chips(['距今天数', '两日期相隔'], '距今天数', 'ddMode')}
      <div class="glass-group" style="padding:12px;margin-top:12px">
        ${fieldLabel('calendar', '目标日期 / 起始日期')}
        <input type="date" class="field-box" id="ddA" value="${iso(today)}">
        <div id="ddBWrap" style="display:none;margin-top:12px">
          ${fieldLabel('calendar', '结束日期')}
          <input type="date" class="field-box" id="ddB" value="${iso(plus7)}">
        </div>
      </div>
      <div style="display:flex;justify-content:flex-end;margin-top:10px">
        <button type="button" class="qbtn chip" data-act="ddToday">${ico('calendar', 13)}设为今天</button>
      </div>
      <div style="height:6px"></div>
      <div id="ddResult">${resultCardHtml('dd', '间隔结果', '', '', '', true)}</div>`;
  },
  mount(root) {
    let mode = '距今天数';
    const a = $(root, '#ddA'), b = $(root, '#ddB'), bWrap = $(root, '#ddBWrap');
    const update = () => {
      bWrap.style.display = mode === '两日期相隔' ? 'block' : 'none';
      try { setResult(root, 'dd', '间隔结果', mode === '距今天数' ? dateDays(a.value) : dateDays(`${a.value}, ${b.value}`), '', '', true); }
      catch (e) { setResult(root, 'dd', '间隔结果', '', errMsg(e), '', true); }
    };
    a.addEventListener('input', update); b.addEventListener('input', update);
    root.addEventListener('click', e => {
      const m = e.target.closest('[data-act="ddMode"]');
      if (m) { mode = m.dataset.val; $$({ querySelectorAll: s => root.querySelectorAll(s) }, '[data-act="ddMode"]').forEach(x => x.classList.toggle('selected', x.dataset.val === mode)); update(); return; }
      if (e.target.closest('[data-act="ddToday"]')) {
        const n = new Date(), iso = `${n.getFullYear()}-${p2(n.getMonth() + 1)}-${p2(n.getDate())}`;
        a.value = iso; if (mode === '两日期相隔') b.value = iso;
        update(); return;
      }
      if (e.target.closest('[data-copy-result]')) copyText($(root, '[data-result="dd"] .output-box')?.textContent || '');
    });
    update();
  },
};

PANELS.bmi = {
  render() {
    return `${fieldLabel('number', '身高与体重', true)}
      <div class="glass-group" style="padding:12px">
        <div class="form-row"><span style="font-size:13px;color:var(--label2);width:74px">身高 · cm</span>
          <input type="range" id="bmiHRange" min="100" max="220" value="170" style="flex:1;accent-color:var(--accent)">
          <input type="number" class="field-box" id="bmiH" value="170" min="100" max="220" style="width:76px"></div>
        <div class="form-row" style="margin-top:10px"><span style="font-size:13px;color:var(--label2);width:74px">体重 · kg</span>
          <input type="range" id="bmiWRange" min="30" max="200" value="65" style="flex:1;accent-color:var(--accent)">
          <input type="number" class="field-box" id="bmiW" value="65" min="30" max="200" style="width:76px"></div>
      </div>
      <div style="height:14px"></div>
      <div id="bmiResult">${resultCardHtml('bmi', 'BMI 结果', '', '', '', true)}</div>
      <div class="glass-group" style="padding:12px 14px;margin-top:10px">
        <div class="form-row"><span style="font-size:12.5px;font-weight:500;color:var(--label2)">区间位置</span><span style="flex:1"></span><span id="bmiIdeal" style="font-size:11.5px;color:var(--accent)"></span></div>
        <div class="form-row" style="margin-top:8px;gap:4px;flex-wrap:nowrap" id="bmiBars"></div>
        <div class="form-row" style="margin-top:6px;justify-content:space-between;font-size:10.5px;color:var(--label3)" id="bmiLabels"></div>
      </div>
      <div class="glass-group" style="padding:12px 16px;margin-top:10px">
        <div class="form-row" style="font-size:13px;font-weight:500;color:var(--label2)">${ico('infoCircle', 15)}区间参考</div>
        <div style="font-size:12.5px;margin-top:6px">&lt;18.5 偏瘦 · 18.5–23.9 正常</div>
        <div style="font-size:12.5px;margin-top:3px">24–27.9 偏重 · ≥28 肥胖</div>
      </div>`;
  },
  mount(root) {
    const h = $(root, '#bmiH'), w = $(root, '#bmiW'), hr = $(root, '#bmiHRange'), wr = $(root, '#bmiWRange');
    const levels = ['偏瘦', '正常', '偏重', '肥胖'];
    const update = () => {
      const H = clamp(+h.value || 170, 100, 220), W = clamp(+w.value || 65, 30, 200);
      hr.value = H; wr.value = W;
      const m = H / 100, bmi = W / (m * m);
      const idx = bmi < 18.5 ? 0 : (bmi < 24 ? 1 : (bmi < 28 ? 2 : 3));
      setResult(root, 'bmi', 'BMI 结果', bmiValue(`${H} ${W}`), '', '', true);
      $(root, '#bmiIdeal').textContent = `理想 ${(18.5 * m * m).toFixed(1)}–${(23.9 * m * m).toFixed(1)} kg`;
      $(root, '#bmiBars').innerHTML = levels.map((_, i) =>
        `<div style="flex:1;height:${i === idx ? 8 : 5}px;border-radius:2px;background:${i === idx ? 'var(--accent)' : 'rgba(255,159,74,0.35)'}"></div>`).join('');
      $(root, '#bmiLabels').innerHTML = levels.map((lv, i) =>
        `<span style="font-weight:${i === idx ? 700 : 400}">${lv}</span>`).join('');
    };
    [h, w, hr, wr].forEach(el => el.addEventListener('input', update));
    root.addEventListener('click', e => {
      const c = e.target.closest('[data-copy-result]');
      if (c) copyText($(root, '[data-result="bmi"] .output-box')?.textContent || '');
    });
    update();
  },
};

PANELS.rmb = {
  render(seed) {
    const quick = ['100', '500', '1234.56', '10000', '88888.88'];
    return `${fieldLabel('rmb', '金额（元）', true)}${fieldBox('rmbAmt', seed || '', '例如 1234.56')}
      <div style="height:10px"></div>${chips(quick, '', 'rmbQuick')}
      <div style="height:14px"></div>
      <div id="rmbResult">${resultCardHtml('rmb', '人民币大写', '', '', '输入金额或点常用金额，自动显示大写', true)}</div>
      <div id="rmbBreak"></div>`;
  },
  mount(root) {
    const amt = $(root, '#rmbAmt');
    const update = () => {
      const s = amt.value.trim();
      if (!s) { setResult(root, 'rmb', '人民币大写', '', '', '输入金额或点常用金额，自动显示大写', true); $(root, '#rmbBreak').innerHTML = ''; return; }
      try { setResult(root, 'rmb', '人民币大写', rmbUpper(s), '', '', true); }
      catch (e) { setResult(root, 'rmb', '人民币大写', '', errMsg(e), '', true); }
      const m = s.replace(/,/g, '').match(/^(\d+)(?:\.(\d{1,2}))?$/);
      if (m) {
        const intPart = parseInt(m[1], 10), cents = (m[2] || '').padEnd(2, '0');
        const fmt = String(intPart).replace(/\B(?=(\d{3})+(?!\d))/g, ',');
        $(root, '#rmbBreak').innerHTML = `<div class="paper-card stripe" style="margin-top:10px"><div class="pad">
          <div style="font-size:12.5px;font-weight:500;color:var(--label2)">票据核对</div>
          <div style="font-family:ui-monospace,monospace;font-size:12px;margin-top:5px">¥${fmt}.${cents} · 整数 ${intPart} 元 / 角 ${cents[0]} / 分 ${cents[1]}</div></div></div>`;
      } else $(root, '#rmbBreak').innerHTML = '';
    };
    amt.addEventListener('input', update);
    root.addEventListener('click', e => {
      const q = e.target.closest('[data-act="rmbQuick"]');
      if (q) {
        amt.value = q.dataset.val;
        $$({ querySelectorAll: s => root.querySelectorAll(s) }, '[data-act="rmbQuick"]').forEach(b => b.classList.toggle('selected', b === q));
        update(); return;
      }
      if (e.target.closest('[data-copy-result]')) copyText($(root, '[data-result="rmb"] .output-box')?.textContent || '');
    });
    update();
  },
};

PANELS.split = {
  render(seed) {
    return `${fieldLabel('split', '总金额（元）', true)}${fieldBox('spAmt', seed || '', '例如 235.5')}
      ${fieldLabel('user', '参与人数')}
      <div class="glass-group" style="padding:12px"><div class="form-row">
        <input type="range" id="spPeopleRange" min="1" max="30" value="3" style="flex:1;accent-color:var(--accent)">
        <input type="number" class="field-box" id="spPeople" value="3" min="1" style="width:76px"><span style="font-size:12px;color:var(--label3)">人</span>
      </div></div>
      ${btnRow([{ icon: 'split', label: '计算', solid: true, act: 'spCalc' }])}
      <div id="spResult">${resultCardHtml('sp', '每人应付', '', '', '输入总金额后自动计算', true)}</div>`;
  },
  mount(root) {
    const amt = $(root, '#spAmt'), people = $(root, '#spPeople'), range = $(root, '#spPeopleRange');
    const update = () => {
      const n = clamp(Math.round(+people.value || 1), 1, 999);
      range.value = clamp(n, 1, 30);
      const clean = amt.value.trim().replace(/¥|元/g, '').trim();
      if (!clean) { setResult(root, 'sp', '每人应付', '', '', '输入总金额后自动计算', true); return; }
      try { setResult(root, 'sp', '每人应付', splitBill(`${clean} ${n}`), '', '', true); }
      catch (e) { setResult(root, 'sp', '每人应付', '', errMsg(e), '', true); }
    };
    [amt, people, range].forEach(el => el.addEventListener('input', update));
    root.addEventListener('click', e => {
      if (e.target.closest('[data-act="spCalc"]')) update();
      if (e.target.closest('[data-copy-result]')) copyText($(root, '[data-result="sp"] .output-box')?.textContent || '');
    });
    update();
  },
};

PANELS.discount = {
  render(seed) {
    const quick = { '5折': 50, '6折': 60, '7折': 70, '7.5折': 75, '8折': 80, '8.5折': 85, '9折': 90, '9.5折': 95, '原价': 100 };
    const fullQuick = { '满200减30': [200, 30], '满300减50': [300, 50], '满500减100': [500, 100], '满1000减200': [1000, 200] };
    return `<div class="form-row" style="gap:22px;border-bottom:0.8px solid var(--divider);padding-bottom:8px">
        ${['按折扣', '满减凑单', '比一比'].map((t, i) => `<button type="button" class="switch-pill${i === 0 ? ' selected' : ''}" data-act="disMode" data-val="${i}" style="font-size:16px;font-weight:600;${i === 0 ? 'color:var(--accent)' : ''}">${t}</button>`).join('')}
      </div>
      ${fieldLabel('number', '原价（元）')}${fieldBox('disPrice', seed || '', '例如 299')}
      <div id="disPercentWrap">
        ${fieldLabel('percent', '折扣（滑动选择）')}
        <div class="glass-group" style="padding:6px 14px">
          <div class="form-row"><span id="disOffText" style="font-size:13px;font-weight:500;color:var(--accent)"></span><span style="flex:1"></span><span id="disOffCut" style="font-size:13px;color:var(--label2)"></span></div>
          <input type="range" id="disSlider" min="1" max="100" value="80" style="width:100%;accent-color:var(--accent)">
          <div style="padding:0 4px 6px">${chips(Object.keys(quick), '8折', 'disQuick')}</div>
          <div class="form-row" id="disQtyWrap" style="border-top:0.8px solid var(--divider);padding-top:8px;margin-top:4px">
            <span style="font-size:12.5px;color:var(--label2)">购买件数</span><span style="flex:1"></span>
            <input type="number" class="field-box" id="disQty" value="1" min="1" style="width:64px;text-align:center">件
          </div>
        </div>
      </div>
      <div id="disFullWrap" style="display:none;margin-top:12px">
        ${fieldLabel('tag', '满减规则')}
        <div class="glass-group" style="padding:10px">
          ${chips(Object.keys(fullQuick), '满300减50', 'disFullQuick')}
          <div class="form-row" style="margin-top:10px">
            <span style="font-size:12.5px;color:var(--label2)">满</span><input type="number" class="field-box" id="disTh" value="300" min="1" style="width:90px">
            <span style="font-size:12.5px;color:var(--label2)">减</span><input type="number" class="field-box" id="disCut" value="50" min="0" style="width:90px">
          </div>
        </div>
      </div>
      <div style="height:14px"></div><div id="disResult"></div>`;
  },
  mount(root) {
    let mode = 0, off = 80, threshold = 300, cut = 50, qty = 1;
    const price = $(root, '#disPrice');
    const cleanPrice = () => price.value.trim().replace(/¥|￥|元|,|，/g, '').trim();
    const offLabel = () => off % 10 === 0 ? `${off / 10}折` : `${off / 10}折`;
    const fullLabel = () => `满${threshold}减${cut}`;
    const parsePrice = () => { const s = cleanPrice(); return s === '' ? null : Number(s); };
    const update = () => {
      $(root, '#disPercentWrap').style.display = (mode === 0 || mode === 2) ? '' : 'none';
      $(root, '#disFullWrap').style.display = (mode === 1 || mode === 2) ? '' : 'none';
      $(root, '#disQtyWrap').style.display = mode === 0 ? '' : 'none';
      $(root, '#disOffText').textContent = `当前 ${off % 10 === 0 ? (off / 10) + ' 折' : (off / 10) + ' 折'}`;
      $(root, '#disOffCut').textContent = `立减 ${100 - off}%`;
      const p = parsePrice();
      const priceErr = cleanPrice() !== '' && (p === null || !isFinite(p) || p < 0) ? '请输入有效原价' : '';
      const a = p !== null && isFinite(p) && p >= 0 && !priceErr ? quotePercent(p, off) : null;
      const b = p !== null && isFinite(p) && p >= 0 && !priceErr ? quoteReduction(p, threshold, cut) : null;
      let html = '';
      if (mode === 0) {
        let val = '', error = priceErr;
        if (a) { try { val = discountPrice(`${cleanPrice()} ${off}`, true); } catch (e) { error = errMsg(e); } }
        html += resultCardHtml('dis', '折后价', val, error, '输入原价，滑动选择折扣后自动计算', true);
        if (a) {
          const info = quoteInfo(a);
          html += `<div class="paper-card stripe" style="margin-top:12px"><div class="pad">
            <div style="font-size:10px;font-weight:700;letter-spacing:1.1px;color:var(--label3)">账单明细</div>
            <div class="bill-grid" style="margin-top:10px">
              <div class="bill-cell"><div class="bill-k">原价</div><div class="bill-v" style="color:var(--label2)">${money(a.original)}</div></div>
              <div class="bill-cell"><div class="bill-k">实付</div><div class="bill-v">${money(a.paid)}</div></div>
              <div class="bill-cell"><div class="bill-k">省下</div><div class="bill-v" style="color:var(--accent)">${money(a.saved)}</div></div>
            </div>
            <div class="ink-divider"></div>
            <div style="font-size:11.5px;color:var(--label2)">每 ¥100 省 ${info.perHundredSaved} · 等效 ${info.foldLabel}</div>
            ${qty > 1 ? `<div style="font-size:11.5px;color:var(--accent);margin-top:4px">${qty} 件合计 ${money(a.paid * qty)} · 共省 ${money(a.saved * qty)}</div>` : ''}
          </div></div>`;
        }
      } else if (mode === 1) {
        const val = b ? `实付 ${money(b.paid)} · 省 ${money(b.saved)}` : '';
        const info = b ? quoteInfo(b) : null;
        html += resultCardHtml('dis', '实付金额', val, priceErr, '输入原价并设置满减后自动计算', true);
        if (b) html += `<div class="paper-card stripe" style="margin-top:12px"><div class="pad">
          <div class="form-row"><span style="font-size:16px;font-weight:700;color:${b.reached ? 'var(--accent)' : 'var(--label2)'}">${fullLabel()}</span><span style="flex:1"></span>
            <span style="font-size:12px;font-weight:500;color:${b.reached ? 'var(--success)' : 'var(--label3)'}">${b.reached ? '已满足' : '未达门槛'}</span></div>
          <div class="ink-divider"></div>
          <div style="font-size:12px;color:var(--label2)">${b.reached
            ? `省 ${money(b.saved)} · 等效 ${info.foldLabel} · 每 ¥100 省 ${info.perHundredSaved}`
            : `还差 ${money(b.gap)} 可减 ${money(cut)}，凑单后实付 ${money(b.original - Math.min(cut, b.original))}`}</div>
        </div></div>`;
      } else {
        if (a && b) {
          const ia = quoteInfo(a), ib = quoteInfo(b), aBetter = a.saved >= b.saved, diff = Math.abs(a.saved - b.saved);
          const col = (title, tag, q, info, better) => `<div class="compare-col">
            <div class="cc-tag">${tag}</div><div class="cc-title" style="color:${better ? 'var(--accent)' : 'var(--label2)'}">${title}${better ? ' · 更省' : ''}</div>
            <div class="cc-val">${money(q.paid)}</div>
            <div class="cc-sub">${q.reached ? `省 ${money(q.saved)} · ${info.foldLabel}` : `差 ${money(q.gap)} · 未生效`}</div></div>`;
          html += `${fieldLabel('split', '两种方案对比')}
            <div class="paper-card stripe"><div class="pad"><div class="compare-grid">
              ${col(offLabel(), '按折扣', a, ia, aBetter)}<div class="compare-divider"></div>${col(fullLabel(), '按满减', b, ib, !aBetter)}
            </div></div></div>
            <div class="paper-card" style="margin-top:10px"><div class="pad" style="font-size:12.5px;font-weight:500;color:${diff < 0.005 ? 'var(--label2)' : 'var(--accent)'}">
              ${diff < 0.005 ? '两种方案省得一样多' : `选 ${aBetter ? offLabel() : fullLabel()}更省 ${money(diff)}` + (b.reached ? '' : `（满减还差 ${money(b.gap)}）`)}
            </div></div>`;
        } else html += resultCardHtml('dis', '方案对比', '', priceErr, '输入原价后同时对比折扣与满减', false);
      }
      $(root, '#disResult').innerHTML = html;
    };
    price.addEventListener('input', update);
    $(root, '#disSlider').addEventListener('input', e => { off = +e.target.value; update(); });
    $(root, '#disQty').addEventListener('input', e => { qty = Math.max(1, parseInt(e.target.value, 10) || 1); update(); });
    $(root, '#disTh').addEventListener('input', e => { threshold = Math.max(0, +e.target.value || 0); update(); });
    $(root, '#disCut').addEventListener('input', e => { cut = Math.max(0, +e.target.value || 0); update(); });
    root.addEventListener('click', e => {
      const m = e.target.closest('[data-act="disMode"]');
      if (m) {
        mode = +m.dataset.val;
        $$({ querySelectorAll: s => root.querySelectorAll(s) }, '[data-act="disMode"]').forEach((b, i) => {
          b.classList.toggle('selected', i === mode); b.style.color = i === mode ? 'var(--accent)' : '';
        });
        update(); return;
      }
      const q = e.target.closest('[data-act="disQuick"]');
      if (q) {
        const map = { '5折': 50, '6折': 60, '7折': 70, '7.5折': 75, '8折': 80, '8.5折': 85, '9折': 90, '9.5折': 95, '原价': 100 };
        off = map[q.dataset.val]; $(root, '#disSlider').value = off;
        $$({ querySelectorAll: s => root.querySelectorAll(s) }, '[data-act="disQuick"]').forEach(b => b.classList.toggle('selected', b === q));
        update(); return;
      }
      const f = e.target.closest('[data-act="disFullQuick"]');
      if (f) {
        const map = { '满200减30': [200, 30], '满300减50': [300, 50], '满500减100': [500, 100], '满1000减200': [1000, 200] };
        [threshold, cut] = map[f.dataset.val]; $(root, '#disTh').value = threshold; $(root, '#disCut').value = cut;
        $$({ querySelectorAll: s => root.querySelectorAll(s) }, '[data-act="disFullQuick"]').forEach(b => b.classList.toggle('selected', b === f));
        update(); return;
      }
      const c = e.target.closest('[data-copy-result]');
      if (c) copyText(c.closest('[data-result]')?.querySelector('.output-box')?.textContent || '');
    });
    update();
  },
};

/* ============ 随手记（localStorage） ============ */
PANELS.note = {
  render() {
    return `<div id="noteRoot"></div>${nativeNotice('随手记保存在本机浏览器，不上传内容；换设备或清理浏览器数据会丢失。多端同步与富媒体附件需下载安卓 App。')}`;
  },
  mount(root, api) {
    let editing = null; // null 列表 / 'new' / note id
    let query = '';
    const box = $(root, '#noteRoot');
    function list() {
      const items = STATE.notes.filter(n => !query || (n.title + n.body).toLowerCase().includes(query.toLowerCase()));
      return `${btnRow([{ icon: 'plus', label: '新建笔记', solid: true, act: 'noteNew' }])}
        <div class="glass-group" style="padding:10px 12px;margin-bottom:12px">
          <input class="field-box" id="noteSearch" placeholder="搜索笔记" value="${esc(query)}">
        </div>
        ${items.length ? `<div class="note-list">${items.map(n => `<button type="button" class="note-item" data-act="noteOpen" data-val="${n.id}">
          <div class="note-t">${esc(n.title || '无标题')}</div>
          <div class="note-b">${esc(n.body || '空笔记')}</div>
          <div class="note-at">${new Date(n.at).toLocaleString('zh-CN', { hour12: false })}</div>
        </button>`).join('')}</div>` : `<div class="glass-group">${`<div class="empty-state"><div class="empty-icon">${ico('note', 26)}</div><div class="empty-title">还没有笔记</div><div class="empty-sub">点「新建笔记」记下一点什么吧</div></div>`}</div>`}`;
    }
    function editor(note) {
      return `<div class="note-editor">
        ${fieldLabel('pencil', note.id ? '编辑笔记' : '新建笔记', true)}
        ${fieldBox('noteTitle', note.title || '', '标题')}
        ${fieldBox('noteBody', note.body || '', '写点什么…', true)}
        <div class="btn-row">
          <button type="button" class="qbtn solid" data-act="noteSave">${ico('checkmark', 16)}保存</button>
          <button type="button" class="qbtn" data-act="noteCancel">${ico('chevLeft', 16)}返回</button>
          ${note.id ? `<button type="button" class="qbtn" data-act="noteDelete" style="color:var(--destructive)">${ico('trash', 16)}删除</button>` : ''}
        </div>
      </div>`;
    }
    function draw() {
      const note = editing && editing !== 'new' ? STATE.notes.find(n => n.id === editing) : null;
      box.innerHTML = editing === 'new' ? editor({}) : (note ? editor(note) : list());
      const s = $(root, '#noteSearch');
      if (s) s.addEventListener('input', e => { query = e.target.value; const pos = e.target.selectionStart; draw(); const ns = $(root, '#noteSearch'); if (ns) { ns.focus(); ns.setSelectionRange(pos, pos); } });
    }
    root.addEventListener('click', e => {
      const b = e.target.closest('[data-act]');
      if (!b) return;
      const act = b.dataset.act;
      if (act === 'noteNew') { editing = 'new'; draw(); }
      else if (act === 'noteOpen') { editing = b.dataset.val; draw(); }
      else if (act === 'noteCancel') { editing = null; draw(); }
      else if (act === 'noteSave') {
        const title = $(root, '#noteTitle').value.trim(), body = $(root, '#noteBody').value;
        if (!title && !body.trim()) { toast('先写点内容再保存'); return; }
        if (editing === 'new') {
          STATE.notes.unshift({ id: 'n' + Date.now(), title, body, at: Date.now() });
          toast('已保存笔记');
        } else {
          const n = STATE.notes.find(x => x.id === editing);
          if (n) { n.title = title; n.body = body; n.at = Date.now(); }
          toast('已更新笔记');
        }
        Store.set('notes', STATE.notes); editing = null; draw();
      } else if (act === 'noteDelete') {
        STATE.notes = STATE.notes.filter(n => n.id !== editing);
        Store.set('notes', STATE.notes); editing = null; draw(); toast('已删除笔记');
      }
    });
    draw();
  },
};

/* ============ 计时与秒表 ============ */
PANELS.hourglass = {
  render() {
    const h = TIMERS.hourglass;
    return `<div class="form-row" style="gap:22px;border-bottom:0.8px solid var(--divider);padding-bottom:8px">
        ${[['countdown', '倒计时', 'hourglass'], ['stopwatch', '秒表', 'stopwatch']].map(([m, label, ic]) =>
          `<button type="button" class="switch-pill${h.mode === m ? ' selected' : ''}" data-act="hgMode" data-val="${m}" style="font-size:16px;font-weight:600;${h.mode === m ? 'color:var(--accent)' : ''}">${ico(ic, 16)}${label}</button>`).join('')}
      </div>
      <div id="hgBody" style="margin-top:14px"></div>
      ${nativeNotice('网页版计时需保持页面打开；后台计时、锁屏运行与系统通知需下载安卓 App。')}`;
  },
  mount(root) {
    const h = TIMERS.hourglass;
    function draw() {
      const body = $(root, '#hgBody');
      if (h.mode === 'countdown') {
        body.innerHTML = `
          <div class="timer-display" data-timer="hourglass">${fmtClock(Math.ceil(h.remainingMs / 1000) * 1000)}</div>
          <div class="timer-sub">${h.countdownRunning ? '倒计时中' : (h.remainingMs < h.durationMs ? '已暂停' : '待开始')}</div>
          <div class="progress-track"><div class="progress-fill" data-progress="hourglass" style="width:${clamp(100 - h.remainingMs / h.durationMs * 100, 0, 100)}%"></div></div>
          ${fieldLabel('hourglass', '更换时长（分钟）')}
          ${chips([1, 3, 5, 10, 25, 45, 60].map(v => ({ label: `${v} 分`, value: v })), Math.round(h.durationMs / 60000), 'hgPreset')}
          <div class="form-row" style="margin-top:10px"><span style="font-size:12.5px;color:var(--label2)">自定义</span>
            <input type="number" class="field-box" id="hgMin" value="${Math.floor(h.durationMs / 60000)}" min="0" style="width:78px">分
            <input type="number" class="field-box" id="hgSec" value="${Math.floor(h.durationMs % 60000 / 1000)}" min="0" max="59" style="width:78px">秒</div>
          ${btnRow([
            { icon: h.countdownRunning ? 'minus' : 'play', label: h.countdownRunning ? '暂停' : (h.remainingMs <= 0 ? '重新开始' : '开始'), solid: true, act: 'hgToggle' },
            { icon: 'arrowClockwise', label: '重置', act: 'hgReset' },
          ])}`;
      } else {
        body.innerHTML = `
          <div class="timer-display" data-timer="hourglass">${fmtClock(h.stopwatchMs)}</div>
          <div class="timer-sub">${h.stopwatchRunning ? '计时中' : '已暂停'}</div>
          ${btnRow([
            { icon: h.stopwatchRunning ? 'minus' : 'play', label: h.stopwatchRunning ? '暂停' : '开始', solid: true, act: 'hgToggle' },
            { icon: 'stopwatch', label: '计次', act: 'hgLap' },
            { icon: 'arrowClockwise', label: '重置', act: 'hgReset' },
          ])}
          ${h.laps.length ? `<div class="glass-group lap-list">${h.laps.slice().reverse().map((lap, i) =>
            `<div class="lap-line"><span>第 ${h.laps.length - i} 次</span><span>+${fmtClock(lap)}</span></div>`).join('')}</div>` : ''}`;
      }
    }
    root.addEventListener('click', e => {
      const b = e.target.closest('[data-act]');
      if (!b) return;
      const act = b.dataset.act, now = Date.now();
      if (act === 'hgMode') {
        h.mode = b.dataset.val;
        $$({ querySelectorAll: s => root.querySelectorAll(s) }, '[data-act="hgMode"]').forEach(x => {
          const on = x.dataset.val === h.mode; x.classList.toggle('selected', on); x.style.color = on ? 'var(--accent)' : '';
        });
        draw(); return;
      }
      if (act === 'hgPreset') {
        h.durationMs = +b.dataset.val * 60000; h.remainingMs = h.durationMs; h.countdownRunning = false; draw(); return;
      }
      if (act === 'hgToggle') {
        if (h.mode === 'countdown') {
          if (h.countdownRunning) { h.remainingMs = Math.max(0, h.endAt - now); h.countdownRunning = false; }
          else { if (h.remainingMs <= 0) h.remainingMs = h.durationMs; h.endAt = now + h.remainingMs; h.countdownRunning = true; }
        } else {
          if (h.stopwatchRunning) { h.stopwatchMs = h.swBaseMs + (now - h.swStartAt); h.stopwatchRunning = false; }
          else { h.swBaseMs = h.stopwatchMs; h.swStartAt = now; h.stopwatchRunning = true; }
        }
        draw(); return;
      }
      if (act === 'hgReset') {
        if (h.mode === 'countdown') { h.countdownRunning = false; h.remainingMs = h.durationMs; }
        else { h.stopwatchRunning = false; h.stopwatchMs = 0; h.swBaseMs = 0; h.laps = []; }
        draw(); return;
      }
      if (act === 'hgLap') {
        const total = h.swBaseMs + (h.stopwatchRunning ? now - h.swStartAt : 0);
        const prev = h.laps.length ? h.laps[0] : 0;
        h.laps.push(total - prev); draw(); return;
      }
    });
    root.addEventListener('input', e => {
      if (e.target.id === 'hgMin' || e.target.id === 'hgSec') {
        const m = Math.max(0, +$(root, '#hgMin').value || 0), s = clamp(+$(root, '#hgSec').value || 0, 0, 59);
        h.durationMs = (m * 60 + s) * 1000; h.remainingMs = h.durationMs; h.countdownRunning = false;
        const disp = $(root, '[data-timer="hourglass"]'); if (disp) disp.textContent = fmtClock(h.remainingMs);
      }
    });
    draw();
  },
};

/* ============ 番茄钟 ============ */
PANELS.pomodoro = {
  render() {
    return `<div id="pomoBody"></div>${nativeNotice('网页版番茄钟需保持页面打开；后台计时与系统通知需下载安卓 App。')}`;
  },
  mount(root) {
    const p = TIMERS.pomodoro;
    const draw = () => {
      const phase = p.phase, mins = p.minutes[phase], total = mins * 60000;
      $(root, '#pomoBody').innerHTML = `
        ${chips(p.names.map((n, i) => ({ label: `${n} ${p.minutes[i]} 分`, value: i })), phase, 'pmPhase')}
        <div class="timer-display" data-timer="pomodoro">${fmtClock(Math.ceil(p.remainingMs / 1000) * 1000)}</div>
        <div class="timer-sub">${p.names[phase]} · ${mins} 分</div>
        <div class="progress-track"><div class="progress-fill" data-progress="pomodoro" style="width:${clamp(100 - p.remainingMs / total * 100, 0, 100)}%"></div></div>
        ${btnRow([
          { icon: p.running ? 'minus' : 'play', label: p.running ? '暂停' : (p.remainingMs <= 0 ? '开始下一段' : '开始'), solid: true, act: 'pmToggle' },
          { icon: 'arrowClockwise', label: '重置', act: 'pmReset' },
        ])}
        ${p.remainingMs <= 0 ? `<div class="paper-card stripe"><div class="pad" style="font-size:13px;color:var(--label2)">${phase === 0 ? '专注完成 · 该休息了' : '休息结束 · 开始下一轮'}</div></div>` : ''}
        <div class="glass-group" style="padding:12px 16px;margin-top:12px;font-size:13px;color:var(--label2)">累计完成 ${p.completed} 个番茄</div>`;
    };
    const setPhase = i => { p.phase = i; p.remainingMs = p.minutes[i] * 60000; p.running = false; draw(); };
    root.addEventListener('click', e => {
      const b = e.target.closest('[data-act]');
      if (!b) return;
      const act = b.dataset.act, now = Date.now();
      if (act === 'pmPhase') { setPhase(+b.dataset.val); return; }
      if (act === 'pmToggle') {
        if (p.running) { p.remainingMs = Math.max(0, p.endAt - now); p.running = false; }
        else {
          if (p.remainingMs <= 0) { p.phase = (p.phase + 1) % 3; p.remainingMs = p.minutes[p.phase] * 60000; }
          p.endAt = now + p.remainingMs; p.running = true;
        }
        draw(); return;
      }
      if (act === 'pmReset') { p.running = false; p.remainingMs = p.minutes[p.phase] * 60000; draw(); }
    });
    draw();
  },
};

function renderPanel(tool, seed) {
  const p = PANELS[tool.panel];
  if (p) return p.render(seed);
  if (tool.form) return renderFormTool(tool, seed);
  return '';
}
function mountPanel(root, tool, seed) {
  const p = PANELS[tool.panel];
  if (p) p.mount(root, { seed });
  else if (tool.form) mountFormTool(root, tool);
}

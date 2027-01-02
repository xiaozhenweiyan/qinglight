/* 轻light 网页版核心：与 Flutter 源码 tools.dart / tool_bundle.dart 同口径的纯函数、工具注册表与本机状态 */
'use strict';

const APP_VERSION = 'alpha 2.31.15';
const APP_BUILD = 73;
const FEEDBACK_EMAIL = 'xiaozhen.weiyan@gmail.com';
const DOWNLOAD_URL = 'https://xiaozhenweiyan.github.io/qinglight/';
const STORE_PREFIX = 'qlweb_';

/* ============ 本机存储 ============ */
const Store = {
  get(key, def) {
    try {
      const raw = localStorage.getItem(STORE_PREFIX + key);
      return raw === null ? def : JSON.parse(raw);
    } catch (_) { return def; }
  },
  set(key, val) {
    try { localStorage.setItem(STORE_PREFIX + key, JSON.stringify(val)); } catch (_) {}
  },
};

/* ============ 颜色与排版工具 ============ */
function hexToRgb(hex) {
  const h = hex.replace('#', '');
  const s = h.length === 3 ? h.split('').map(c => c + c).join('') : h.slice(0, 6);
  return [parseInt(s.slice(0, 2), 16), parseInt(s.slice(2, 4), 16), parseInt(s.slice(4, 6), 16)];
}
function rgbToHex(r, g, b) {
  return '#' + [r, g, b].map(v => Math.max(0, Math.min(255, Math.round(v))).toString(16).padStart(2, '0')).join('').toUpperCase();
}
function rgba(hex, a) {
  const [r, g, b] = hexToRgb(hex);
  return `rgba(${r},${g},${b},${a})`;
}
function mixHex(hexA, hexB, t) {
  const a = hexToRgb(hexA), b = hexToRgb(hexB);
  return rgbToHex(a[0] * (1 - t) + b[0] * t, a[1] * (1 - t) + b[1] * t, a[2] * (1 - t) + b[2] * t);
}
function luminance(hex) {
  const [r, g, b] = hexToRgb(hex).map(v => {
    const x = v / 255;
    return x <= 0.03928 ? x / 12.92 : Math.pow((x + 0.055) / 1.055, 2.4);
  });
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}
function hslOf(hex) {
  const [r0, g0, b0] = hexToRgb(hex).map(v => v / 255);
  const max = Math.max(r0, g0, b0), min = Math.min(r0, g0, b0), d = max - min;
  let h = 0, s = 0;
  const l = (max + min) / 2;
  if (d !== 0) {
    s = d / (1 - Math.abs(2 * l - 1));
    if (max === r0) h = ((g0 - b0) / d) % 6;
    else if (max === g0) h = (b0 - r0) / d + 2;
    else h = (r0 - g0) / d + 4;
    h *= 60; if (h < 0) h += 360;
  }
  return { h, s, l };
}
function hslToHex(h, s, l) {
  const c = (1 - Math.abs(2 * l - 1)) * s;
  const x = c * (1 - Math.abs(((h / 60) % 2) - 1));
  const m = l - c / 2;
  let r = 0, g = 0, b = 0;
  if (h < 60) [r, g, b] = [c, x, 0];
  else if (h < 120) [r, g, b] = [x, c, 0];
  else if (h < 180) [r, g, b] = [0, c, x];
  else if (h < 240) [r, g, b] = [0, x, c];
  else if (h < 300) [r, g, b] = [x, 0, c];
  else [r, g, b] = [c, 0, x];
  return rgbToHex((r + m) * 255, (g + m) * 255, (b + m) * 255);
}
function hsvToRgb(h, s, v) {
  const c = v * s;
  const x = c * (1 - Math.abs(((h / 60) % 2) - 1));
  const m = v - c;
  let r = 0, g = 0, b = 0;
  if (h < 60) [r, g, b] = [c, x, 0];
  else if (h < 120) [r, g, b] = [x, c, 0];
  else if (h < 180) [r, g, b] = [0, c, x];
  else if (h < 240) [r, g, b] = [0, x, c];
  else if (h < 300) [r, g, b] = [x, 0, c];
  else [r, g, b] = [c, 0, x];
  return [Math.round((r + m) * 255), Math.round((g + m) * 255), Math.round((b + m) * 255)];
}
function rgbToHsv(r, g, b) {
  const r0 = r / 255, g0 = g / 255, b0 = b / 255;
  const max = Math.max(r0, g0, b0), min = Math.min(r0, g0, b0), d = max - min;
  let h = 0;
  if (d !== 0) {
    if (max === r0) h = ((g0 - b0) / d) % 6;
    else if (max === g0) h = (b0 - r0) / d + 2;
    else h = (r0 - g0) / d + 4;
    h = (h * 60 + 360) % 360;
  }
  return { h, s: max === 0 ? 0 : d / max, v: max };
}
function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)); }
function esc(s) {
  return String(s == null ? '' : s).replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
}
function p2(n) { return String(n).padStart(2, '0'); }
function utf8Bytes(s) { return Array.from(new TextEncoder().encode(s)); }
function splitLines(s) {
  const t = String(s).replace(/\r\n?/g, '\n');
  if (t === '') return [];
  const trimmed = t.endsWith('\n') ? t.slice(0, -1) : t;
  return trimmed.split('\n');
}
function ok(text, hex) { return { ok: true, text, hex: hex || null }; }
function err(msg) { return { ok: false, text: null, err: msg, hex: null }; }
function unwrap(r) {
  if (r.ok) return r.text;
  throw new Error(r.err || '无法处理');
}
function errMsg(e) {
  return (e && e.message ? e.message : String(e)).replace(/^Error:\s*/, '').split('\n')[0] || '无法处理';
}

/* ============ 与 tools.dart 对齐的纯函数 ============ */
function fmtJSON(raw, minify = false) {
  try {
    const obj = JSON.parse(raw);
    return ok(minify ? JSON.stringify(obj) : JSON.stringify(obj, null, 2));
  } catch (e) {
    return err('JSON 语法有误：' + errMsg(e));
  }
}
function jsonStats(raw) {
  const base = fmtJSON(raw);
  if (!base.ok) return base;
  const data = JSON.parse(raw);
  let objects = 0, arrays = 0, keys = 0, scalars = 0;
  (function walk(node) {
    if (node && typeof node === 'object' && !Array.isArray(node)) {
      objects++; keys += Object.keys(node).length;
      Object.values(node).forEach(walk);
    } else if (Array.isArray(node)) {
      arrays++; node.forEach(walk);
    } else scalars++;
  })(data);
  return ok(`对象 ${objects} · 数组 ${arrays} · 键 ${keys} · 值 ${scalars}`);
}
function fmtStamp(raw) {
  const s = String(raw).trim();
  if (/^\d{9,13}$/.test(s)) {
    const ms = s.length <= 10 ? parseInt(s, 10) * 1000 : parseInt(s, 10);
    const d = new Date(ms);
    if (isNaN(d.getTime())) return err('无法识别的时间');
    return ok(`${d.getFullYear()}-${p2(d.getMonth() + 1)}-${p2(d.getDate())} ${p2(d.getHours())}:${p2(d.getMinutes())}:${p2(d.getSeconds())}`);
  }
  let d = null;
  if (/^\d{4}-\d{1,2}-\d{1,2}T\d{1,2}:\d{1,2}/.test(s)) d = new Date(s);
  if (!d || isNaN(d.getTime())) {
    const m = s.match(/(\d{4})-(\d{1,2})-(\d{1,2})(?:[ T](\d{1,2}):(\d{1,2})(?::(\d{1,2}))?)?/);
    if (m) d = new Date(+m[1], +m[2] - 1, +m[3], +(m[4] || 0), +(m[5] || 0), +(m[6] || 0));
  }
  if (!d || isNaN(d.getTime())) return err('无法识别的时间');
  return ok(`${Math.floor(d.getTime() / 1000)} 秒 · ${d.getTime()} 毫秒`);
}
function fmtColor(raw) {
  let s = String(raw).trim();
  if (!/^#?([0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/.test(s)) return err('请输入 3 / 6 / 8 位 HEX 颜色');
  if (s[0] === '#') s = s.slice(1);
  if (s.length === 3) s = s.split('').map(c => c + c).join('');
  const [r, g, b] = hexToRgb(s);
  return ok(`rgb(${r}, ${g}, ${b})`, '#' + s.slice(0, 6).toUpperCase());
}
function fmtCount(raw) {
  const chars = Array.from(raw).length;
  const words = (raw.match(/[A-Za-z0-9_]+|[\u4e00-\u9fff]/g) || []).length;
  const lines = raw === '' ? 0 : splitLines(raw).length;
  const bytes = utf8Bytes(raw).length;
  return ok(`${chars} 字符 · ${words} 词 / 字 · ${lines} 行 · ${bytes} 字节`);
}
function encodeURIComponentDart(s) {
  return Array.from(utf8Bytes(s)).map(byte => {
    const c = String.fromCharCode(byte);
    return /^[A-Za-z0-9\-_.!~*'()]$/.test(c) ? c : '%' + byte.toString(16).toUpperCase().padStart(2, '0');
  }).join('');
}
function decodeURIComponentDart(s) {
  try { return decodeURIComponent(s); } catch (_) { throw new Error('无法解码'); }
}
function base64EncodeText(s) {
  const bytes = utf8Bytes(s);
  let bin = '';
  for (let i = 0; i < bytes.length; i += 0x8000) bin += String.fromCharCode.apply(null, bytes.slice(i, i + 0x8000));
  return btoa(bin);
}
function base64DecodeText(s) {
  try {
    const bin = atob(s.trim());
    const bytes = Uint8Array.from(bin, c => c.charCodeAt(0));
    return new TextDecoder('utf-8', { fatal: true }).decode(bytes);
  } catch (_) { throw new Error('无法解码 Base64 或不是有效 UTF-8 文本'); }
}
function titleCase(s) { return s.replace(/\b\w/g, c => c.toUpperCase()); }
function generatePassword(length) {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789!@#$%&*';
  const buf = new Uint32Array(length);
  crypto.getRandomValues(buf);
  return Array.from(buf, v => chars[v % chars.length]).join('');
}
function num(v) {
  if (!isFinite(v)) throw new Error('结果无效');
  if (v === 0) return '0';
  if (v === Math.round(v) && Math.abs(v) < 1e15) return v.toFixed(0);
  return v.toFixed(6).replace(/\.?0+$/, '');
}
function reverseText(s) { return Array.from(s).reverse().join(''); }
function cleanLines(s) { return s.split('\n').map(l => l.trim()).filter(Boolean).join('\n'); }
function dedupeLines(s) {
  const seen = new Set(), out = [];
  for (const line of cleanLines(s).split('\n')) if (!seen.has(line) && seen.add(line)) out.push(line);
  return out.join('\n');
}
function dedupeLinesIgnoreCase(s) {
  const seen = new Set(), out = [];
  for (const line of cleanLines(s).split('\n')) {
    const k = line.toLowerCase();
    if (!seen.has(k) && seen.add(k)) out.push(line);
  }
  return out.join('\n');
}
function duplicateLines(s) {
  const counts = new Map();
  for (const line of cleanLines(s).split('\n')) counts.set(line, (counts.get(line) || 0) + 1);
  const out = [...counts.entries()].filter(([, c]) => c > 1).map(([k, c]) => `${k} ×${c}`);
  return out.length ? out.join('\n') : '没有重复行';
}
function textToHex(s) {
  return utf8Bytes(s).map(b => b.toString(16).toUpperCase().padStart(2, '0')).join(' ');
}
function hexToText(s) {
  const clean = s.replace(/[\s,，]/g, '').replace(/0x/gi, '');
  if (!clean || clean.length % 2 || !/^[0-9a-fA-F]+$/.test(clean)) throw new Error('请输入成对的十六进制字符');
  const bytes = [];
  for (let i = 0; i < clean.length; i += 2) bytes.push(parseInt(clean.slice(i, i + 2), 16));
  try { return new TextDecoder('utf-8', { fatal: true }).decode(new Uint8Array(bytes)); }
  catch (_) { throw new Error('不是有效的 UTF-8 文本'); }
}
const MORSE = {
  A: '.-', B: '-...', C: '-.-.', D: '-..', E: '.', F: '..-.', G: '--.', H: '....', I: '..',
  J: '.---', K: '-.-', L: '.-..', M: '--', N: '-.', O: '---', P: '.--.', Q: '--.-', R: '.-.',
  S: '...', T: '-', U: '..-', V: '...-', W: '.--', X: '-..-', Y: '-.--', Z: '--..',
  0: '-----', 1: '.----', 2: '..---', 3: '...--', 4: '....-', 5: '.....', 6: '-....', 7: '--...', 8: '---..', 9: '----.',
};
const MORSE_REV = Object.fromEntries(Object.entries(MORSE).map(([k, v]) => [v, k]));
function toMorse(s) {
  return s.toUpperCase().trim().split(/\s+/).map(word => {
    return Array.from(word).map(ch => {
      const code = MORSE[ch];
      if (!code) throw new Error('仅支持字母与数字');
      return code;
    }).join(' ');
  }).join(' / ');
}
function fromMorse(s) {
  return s.trim().split(' / ').map(word => {
    let out = '';
    for (const code of word.split(' ')) {
      if (!code) continue;
      const ch = MORSE_REV[code];
      if (!ch) throw new Error('摩斯码格式有误');
      out += ch;
    }
    return out;
  }).join(' ');
}
function parseDate(raw) {
  const s = String(raw).trim();
  let d = /^\d{4}-\d{1,2}-\d{1,2}T/.test(s) ? new Date(s) : null;
  if (!d || isNaN(d.getTime())) {
    const m = s.match(/(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})/);
    if (m) d = new Date(+m[1], +m[2] - 1, +m[3]);
  }
  return d && !isNaN(d.getTime()) ? d : null;
}
function dateDays(raw) {
  const parts = String(raw).trim().split(/[,，\s]+/).filter(Boolean);
  if (parts.length === 1) {
    const d = parseDate(parts[0]);
    if (!d) throw new Error('无法识别日期');
    const now = new Date();
    const today = new Date(now.getFullYear(), now.getMonth(), now.getDate());
    const diff = Math.round((d - today) / 86400000);
    return diff === 0 ? '就是今天' : (diff > 0 ? `还有 ${diff} 天` : `已过去 ${-diff} 天`);
  }
  if (parts.length >= 2) {
    const a = parseDate(parts[0]), b = parseDate(parts[1]);
    if (!a || !b) throw new Error('无法识别日期，用逗号分隔两个日期');
    const diff = Math.round((b - a) / 86400000);
    return `相隔 ${Math.abs(diff)} 天 · 约 ${(Math.abs(diff) / 7).toFixed(1)} 周`;
  }
  throw new Error('请输入日期');
}
function calcExpr(raw) {
  const s = String(raw).replace(/×/g, '*').replace(/÷/g, '/').replace(/−/g, '-');
  let i = 0;
  const ws = () => { while (i < s.length && (s[i] === ' ' || s[i] === '\t')) i++; };
  function add() {
    let v = mul();
    while (true) {
      ws();
      if (i < s.length && (s[i] === '+' || s[i] === '-')) {
        const op = s[i++], r = mul();
        v = op === '+' ? v + r : v - r;
      } else return v;
    }
  }
  function mul() {
    let v = pow();
    while (true) {
      ws();
      if (i < s.length && (s[i] === '*' || s[i] === '/' || s[i] === '%')) {
        const op = s[i++], r = pow();
        if ((op === '/' || op === '%') && r === 0) throw new Error('不能除以 0');
        v = op === '*' ? v * r : (op === '/' ? v / r : v % r);
      } else return v;
    }
  }
  function pow() {
    const v = unary();
    ws();
    if (i < s.length && s[i] === '^') { i++; return Math.pow(v, pow()); }
    return v;
  }
  function unary() {
    ws();
    if (i < s.length && s[i] === '-') { i++; return -unary(); }
    if (i < s.length && s[i] === '+') { i++; return unary(); }
    return primary();
  }
  function primary() {
    ws();
    if (i < s.length && s[i] === '(') {
      i++; const v = add(); ws();
      if (i >= s.length || s[i] !== ')') throw new Error('括号未闭合');
      i++; return v;
    }
    const start = i;
    while (i < s.length && /[0-9.]/.test(s[i])) i++;
    if (i === start) throw new Error('表达式格式有误');
    const n = Number(s.slice(start, i));
    if (!isFinite(n)) throw new Error('数字格式有误');
    return n;
  }
  const v = add();
  ws();
  if (i !== s.length) throw new Error('表达式末尾有多余字符');
  return num(v);
}
function twoNums(raw) {
  const parts = String(raw).trim().split(/[\s,，/]+/).filter(Boolean);
  if (parts.length < 2) throw new Error('请输入两个数字，用空格或逗号隔开');
  const a = Number(parts[0]), b = Number(parts[1]);
  if (!isFinite(a) || !isFinite(b) || parts[0].trim() === '' || parts[1].trim() === '') throw new Error('请检查输入的数字');
  return [a, b];
}
function oneNum(s) {
  const v = Number(String(s).trim());
  if (String(s).trim() === '' || !isFinite(v)) throw new Error('请输入一个数字');
  return v;
}
function percentRatio(s) { const n = twoNums(s); if (n[0] === 0) throw new Error('基数不能为 0'); return `${num(n[1] / n[0] * 100)}%`; }
function percentOf(s) { const n = twoNums(s); return num(n[0] * n[1] / 100); }
function percentGrowth(s) { const n = twoNums(s); if (n[0] === 0) throw new Error('原值不能为 0'); return `${num((n[1] - n[0]) / n[0] * 100)}%`; }
const UNIT_PAIRS = [
  { label: '公里⇄英里', forward: '公里→英里', reverse: '英里→公里', fn: s => `${num(oneNum(s) * 0.621371)} 英里`, inv: s => `${num(oneNum(s) / 0.621371)} 公里` },
  { label: '公斤⇄斤', forward: '公斤→斤', reverse: '斤→公斤', fn: s => `${num(oneNum(s) * 2)} 斤`, inv: s => `${num(oneNum(s) / 2)} 公斤` },
  { label: '℃⇄℉', forward: '℃→℉', reverse: '℉→℃', fn: s => `${num(oneNum(s) * 9 / 5 + 32)} ℉`, inv: s => `${num((oneNum(s) - 32) * 5 / 9)} ℃` },
  { label: '米⇄英尺', forward: '米→英尺', reverse: '英尺→米', fn: s => `${num(oneNum(s) * 3.28084)} 英尺`, inv: s => `${num(oneNum(s) / 3.28084)} 米` },
  { label: '厘米⇄英寸', forward: '厘米→英寸', reverse: '英寸→厘米', fn: s => `${num(oneNum(s) / 2.54)} 英寸`, inv: s => `${num(oneNum(s) * 2.54)} 厘米` },
];
function complementColor(raw) {
  const r = fmtColor(raw);
  if (!r.ok) throw new Error(r.err);
  const [cr, cg, cb] = hexToRgb(r.hex).map(v => 255 - v);
  return `${rgbToHex(cr, cg, cb)} · rgb(${cr}, ${cg}, ${cb})`;
}
function grayColor(raw) {
  const r = fmtColor(raw);
  if (!r.ok) throw new Error(r.err);
  const [rr, gg, bb] = hexToRgb(r.hex);
  const v = Math.round(rr * 0.299 + gg * 0.587 + bb * 0.114);
  const h = v.toString(16).padStart(2, '0').toUpperCase();
  return `#${h}${h}${h} · rgb(${v}, ${v}, ${v})`;
}
function randomPick(raw) {
  const options = cleanLines(raw).split('\n').filter(Boolean);
  if (!options.length) throw new Error('请每行输入一个选项');
  const buf = new Uint32Array(1); crypto.getRandomValues(buf);
  return options[buf[0] % options.length];
}
function splitBill(raw) {
  const n = twoNums(String(raw).replace(/¥|￥|元/g, ''));
  const amount = n[0], people = Math.round(n[1]);
  if (amount < 0 || people < 1) throw new Error('金额需非负、人数至少 1');
  const each = amount / people;
  return `每人 ¥${each.toFixed(2)} · ${people} 人合计 ¥${amount.toFixed(2)}`;
}
function discountPrice(raw, percent = false) {
  const n = twoNums(String(raw).replace(/¥|￥|元/g, ''));
  const price = n[0], d = n[1];
  if (price < 0 || d <= 0 || d > 100) throw new Error('请输入原价与折扣（如 299 8）');
  const rate = percent ? d / 100 : (d > 10 ? d / 100 : (d <= 1 ? d : d / 10));
  const finalPrice = price * rate;
  return `折后 ¥${finalPrice.toFixed(2)} · 省 ¥${(price - finalPrice).toFixed(2)}`;
}
function quotePercent(price, percent) {
  const rate = clamp(percent / 100, 0, 1);
  const paid = price * rate;
  return { original: price, paid, saved: price - paid, gap: 0, reached: true };
}
function quoteReduction(price, threshold, off) {
  const reached = price >= threshold && threshold > 0 && off > 0;
  const saved = reached ? (off > price ? price : off) : 0;
  return { original: price, paid: price - saved, saved, gap: reached ? 0 : Math.max(0, threshold - price), reached };
}
function quoteInfo(q) {
  const saveRate = q.original > 0 ? clamp(q.saved / q.original, 0, 1) : 0;
  let foldLabel = '未生效';
  if (q.reached && q.original > 0) {
    const fold = q.paid / q.original * 10;
    const rounded = Math.round(fold);
    foldLabel = `${Math.abs(fold - rounded) < 0.05 ? rounded.toFixed(0) : fold.toFixed(1)} 折`;
  }
  return { saveRate, foldLabel, perHundredSaved: (saveRate * 100).toFixed(2) };
}
function money(v) { return '¥' + v.toFixed(2); }
function bmiValue(raw) {
  const n = twoNums(raw), cm = n[0], kg = n[1];
  if (cm <= 0 || kg <= 0) throw new Error('请输入身高（厘米）与体重（公斤）');
  const m = cm / 100, bmi = kg / (m * m);
  const level = bmi < 18.5 ? '偏瘦' : (bmi < 24 ? '正常' : (bmi < 28 ? '偏重' : '肥胖'));
  return `BMI ${bmi.toFixed(1)} · ${level}`;
}
const CN_DIGITS = ['零', '壹', '贰', '叁', '肆', '伍', '陆', '柒', '捌', '玖'];
const CN_UNITS = ['', '拾', '佰', '仟'];
function cnSection(n) {
  let buf = '', zero = false, div = 1000;
  for (let i = 3; i >= 0; i--, div = Math.floor(div / 10)) {
    const d = Math.floor(n / div) % 10, unit = CN_UNITS[i];
    if (d === 0) { if (buf) zero = true; }
    else { if (zero) { buf += '零'; zero = false; } buf += CN_DIGITS[d] + unit; }
  }
  return buf;
}
function rmbUpper(raw) {
  const s = String(raw).trim().replace(/¥|￥|元|,|，|\s|\u00A0/g, '');
  const m = s.match(/^(\d+)(?:\.(\d{1,2}))?$/);
  if (!m) throw new Error('请输入金额，如 1234.56');
  const intPart = parseInt(m[1], 10);
  if (intPart > 999999999999) throw new Error('金额过大');
  const dec = (m[2] || '').padEnd(2, '0');
  const jiao = +dec[0], fen = +dec[1];
  let buf = '';
  if (intPart === 0) buf += '零元';
  else {
    const groups = []; let n = intPart;
    while (n > 0) { groups.push(n % 10000); n = Math.floor(n / 10000); }
    const bigUnits = ['', '万', '亿', '兆'];
    let needZero = false;
    for (let i = groups.length - 1; i >= 0; i--) {
      const sec = groups[i];
      if (sec === 0) { needZero = true; continue; }
      if (needZero && buf) buf += '零';
      needZero = false;
      buf += cnSection(sec) + bigUnits[i];
    }
    buf += '元';
  }
  if (jiao === 0 && fen === 0) buf += '整';
  else {
    if (jiao > 0) buf += CN_DIGITS[jiao] + '角';
    else buf += '零';
    if (fen > 0) buf += CN_DIGITS[fen] + '分';
  }
  return buf;
}
function countdownText(days, hours, minutes, seconds) {
  if (days <= 0 && hours <= 0 && minutes <= 0 && seconds <= 0) return '时间已到';
  return days > 0 ? `${days} 天 ${p2(hours)}:${p2(minutes)}:${p2(seconds)}` : `${p2(hours)}:${p2(minutes)}:${p2(seconds)}`;
}
function numberLines(s, skipBlank = true) {
  let n = 0;
  return splitLines(s).map(l => {
    if (skipBlank && !l.trim()) return l;
    n++;
    return `${n}. ${l}`;
  }).join('\n');
}
function reverseEachLine(s) { return splitLines(s).map(reverseText).join('\n'); }
function reverseWords(s) { return s.trim().split(/\s+/).filter(Boolean).reverse().join(' '); }
function squeezeSpaces(s) { return splitLines(s).map(l => l.replace(/[\s\u3000]+/g, ' ').trim()).join('\n'); }
function trimLineEnds(s) { return splitLines(s).map(l => l.replace(/[ \t\u3000]+$/, '')).join('\n'); }
function textWords(s) {
  const out = [];
  for (const m of s.matchAll(/[A-Za-z0-9]+|[\u4e00-\u9fff]+/g)) {
    const w = m[0];
    if (/^[A-Za-z0-9]+$/.test(w)) {
      out.push(...w.split(/(?<=[a-z0-9])(?=[A-Z])|(?<=[A-Z])(?=[A-Z][a-z])|(?<=[A-Za-z])(?=[0-9])|(?<=[0-9])(?=[A-Za-z])/));
    } else out.push(w);
  }
  return out.filter(Boolean);
}
function snakeCase(s) { return textWords(s).map(w => w.toLowerCase()).join('_'); }
function camelCase(s) {
  const w = textWords(s).map(v => v.toLowerCase());
  if (!w.length) return '';
  return w[0] + w.slice(1).map(v => v ? v[0].toUpperCase() + v.slice(1) : '').join('');
}
function sentenceCase(s) {
  let capNext = true, out = '';
  for (const ch of Array.from(s)) {
    if (capNext && /[A-Za-z]/.test(ch)) { out += ch.toUpperCase(); capNext = false; }
    else { out += ch.toLowerCase(); if (/[.!?。！？\n]/.test(ch)) capNext = true; }
  }
  return out;
}
function countDetails(raw) {
  const chars = Array.from(raw).length;
  const han = (raw.match(/[\u4e00-\u9fff]/g) || []).length;
  const latin = (raw.match(/[A-Za-z0-9_]+/g) || []).length;
  const lines = raw === '' ? 0 : splitLines(raw).length;
  const nonEmpty = cleanLines(raw) === '' ? 0 : cleanLines(raw).split('\n').length;
  const paragraphs = raw.trim() === '' ? 0 : raw.trim().split(/\n\s*\n/).filter(p => p.trim()).length;
  const bytes = utf8Bytes(raw).length;
  const noSpace = Array.from(raw.replace(/\s/g, '')).length;
  return [
    ['number', '字符总数', String(chars)],
    ['textAlign', '不含空白', String(noSpace)],
    ['textformat', '中文字', String(han)],
    ['textformat', '英文 / 数字词', String(latin)],
    ['textAlign', '总行数', String(lines)],
    ['checkList', '非空行', String(nonEmpty)],
    ['docText', '段落数', String(paragraphs)],
    ['docOnDoc', 'UTF-8 字节', String(bytes)],
  ];
}

/* ============ 工具注册表（与 2.31.12 tool_bundle.dart 29 项一致） ============ */
const GROUPS = ['日常', '文本', '编码', '时间', '计算', '设计', '效率'];
const GROUP_TINTS = {
  '日常': '#C97A2E', '文本': '#4E8CB8', '编码': '#8F66C2', '时间': '#C99A2E',
  '计算': '#3E9B80', '设计': '#C85E4B', '效率': '#B5892A',
};
const GROUP_ICONS = { '日常': 'squares', '文本': 'textAlign', '编码': 'lock', '时间': 'clock', '计算': 'calc', '设计': 'drop', '效率': 'bolt' };
const GROUP_HEAD_ICONS = { '日常': 'squares', '文本': 'textAlign', '编码': 'lock', '时间': 'clock', '计算': 'calc', '设计': 'drop', '效率': 'bolt' };

function groupStyles(group, dark) {
  const tint = GROUP_TINTS[group] || GROUP_TINTS['日常'];
  const fill = dark ? rgba(mixHex('#0E1018', tint, 0.38), 0.82) : rgba(tint, 0.22);
  const icon = dark ? mixHex(tint, '#FFFFFF', 0.18) : mixHex(tint, '#000000', 0.34);
  const badge = dark ? rgba(mixHex('#10121B', tint, 0.52), 0.88) : rgba(tint, 0.34);
  const plate = rgba(tint, dark ? 0.20 : 0.13);
  return { tint, fill, icon, badge, plate, stripe: rgba(tint, 0.82) };
}

const TOOLS = [
  // 日常
  { id: 'note', name: '随手记', group: '日常', hint: '本机保存的笔记列表', icon: 'note', keywords: ['备忘', '笔记', '记录', '记事'], panel: 'note', standalone: true },
  { id: 'hourglass', name: '计时与秒表', group: '日常', hint: '倒计时沙漏与机械秒表', icon: 'hourglass', keywords: ['倒计时', '秒表', '计时', '计次', '沙漏', '时间', '剩余', '天数', '目标'], panel: 'hourglass' },
  { id: 'discount', name: '折扣计算', group: '日常', hint: '原价与折扣，算出折后价', icon: 'percent', keywords: ['折扣', '打折', '原价', '省钱', '价格'], panel: 'discount' },
  { id: 'bmi', name: 'BMI 计算', group: '日常', hint: '身高体重与体型区间', icon: 'calc', keywords: ['bmi', '身高', '体重', '体型', '健康'], panel: 'bmi' },
  { id: 'rmb', name: '金额大写', group: '日常', hint: '数字金额转人民币大写', icon: 'rmb', keywords: ['大写', '金额', '人民币', '财务', '报销'], panel: 'rmb' },
  { id: 'pomodoro', name: '番茄钟', group: '日常', hint: '专注与休息交替，机械定时器', icon: 'tomato', keywords: ['番茄钟', '番茄', '专注', '休息', 'pomodoro', '番茄工作法'], panel: 'pomodoro' },
  // 文本
  {
    id: 'json', name: 'JSON 格式化', group: '文本', hint: '缩进、压缩、校验与结构统计', icon: 'braces', keywords: ['格式化', '缩进', '压缩', '校验', 'json', '统计', '转义'],
    form: {
      fieldIcon: 'docText', fieldLabel: '输入', hint: '粘贴 JSON 内容', live: true,
      actions: [
        { icon: 'textAlign', label: '格式化', solid: true, run: s => unwrap(fmtJSON(s)) },
        { icon: 'compress', label: '压缩', run: s => unwrap(fmtJSON(s, true)) },
        { icon: 'number', label: '统计', run: s => unwrap(jsonStats(s)) },
        { icon: 'docText', label: '转义', run: s => JSON.stringify(s) },
      ],
    },
    instant: s => ((s.startsWith('{') && s.endsWith('}')) || (s.startsWith('[') && s.endsWith(']'))) ? fmtJSON(s) : null,
  },
  { id: 'count', name: '字数统计', group: '文本', hint: '字符、词、段落与字节明细', icon: 'textAlign', keywords: ['字数', '字符', '行数', '字节', '统计', '段落', '中文'], panel: 'count', instant: raw => fmtCount(raw), fallback: true },
  {
    id: 'case', name: '大小写转换', group: '文本', hint: '首字母、大小写、下划线与驼峰', icon: 'textformat', keywords: ['大小写', '大写', '小写', '首字母', '驼峰', '下划线', '句首'],
    form: {
      fieldIcon: 'textformat', fieldLabel: '文本', hint: '粘贴要转换的文字',
      actions: [
        { icon: 'textformat', label: '首字母', solid: true, run: titleCase },
        { icon: 'arrowUpRight', label: '大写', run: s => s.toUpperCase() },
        { icon: 'textAlign', label: '小写', run: s => s.toLowerCase() },
        { icon: 'textformat', label: '句首', run: sentenceCase },
        { icon: 'textformat', label: '下划线', run: snakeCase },
        { icon: 'textformat', label: '驼峰', run: camelCase },
      ],
    },
  },
  {
    id: 'reverse', name: '文本反转', group: '文本', hint: '整段、逐行与按词倒序', icon: 'swap', keywords: ['反转', '倒序', '倒着', '逐行', '词序'],
    form: {
      fieldIcon: 'textformat', fieldLabel: '文本', hint: '输入要反转的文字',
      actions: [
        { icon: 'swap', label: '反转', solid: true, run: reverseText },
        { icon: 'textAlign', label: '逐行反转', run: reverseEachLine },
        { icon: 'shuffle', label: '按词倒序', run: reverseWords },
      ],
    },
  },
  {
    id: 'trim', name: '清理空行', group: '文本', hint: '去空行、压空格与去行尾空白', icon: 'eraser', keywords: ['空行', '清理', '空白', '整理', '空格', '缩进'],
    form: {
      fieldIcon: 'eraser', fieldLabel: '文本', hint: '粘贴含空行或多余空格的文本',
      actions: [
        { icon: 'eraser', label: '清理空行', solid: true, run: cleanLines },
        { icon: 'compress', label: '压缩空格', run: squeezeSpaces },
        { icon: 'textAlign', label: '去行尾空', run: trimLineEnds },
      ],
    },
  },
  {
    id: 'dedupe', name: '文本去重', group: '文本', hint: '按行去重、忽略大小写与查重', icon: 'docOnDoc', keywords: ['去重', '重复', '行', '查重'],
    form: {
      fieldIcon: 'docOnDoc', fieldLabel: '文本', hint: '每行一条，自动去掉重复项',
      actions: [
        { icon: 'docOnDoc', label: '去重', solid: true, run: dedupeLines },
        { icon: 'textformat', label: '忽略大小写', run: dedupeLinesIgnoreCase },
        { icon: 'number', label: '查重', run: duplicateLines },
      ],
    },
  },
  { id: 'replace', name: '文本替换', group: '文本', hint: '查找并批量替换，可区分大小写', icon: 'swap', keywords: ['替换', '查找', '批量', '改字'], panel: 'replace' },
  {
    id: 'numberLines', name: '行号标注', group: '文本', hint: '批量加行号或清除行号', icon: 'listNum', keywords: ['行号', '编号', '序号', '列表'],
    form: {
      fieldIcon: 'listNum', fieldLabel: '文本', hint: '每行一条，自动加上序号',
      actions: [
        { icon: 'listNum', label: '加行号', solid: true, run: s => numberLines(s) },
        { icon: 'eraser', label: '清行号', run: s => s.replace(/^\s*\d+[.)、]\s*/gm, '') },
      ],
    },
  },
  // 编码
  {
    id: 'base64', name: 'Base64', group: '编码', hint: '文本编码与解码', icon: 'lock', keywords: ['base64', '编码', '解码'],
    form: {
      fieldIcon: 'lock', fieldLabel: '文本或 Base64', hint: '粘贴文本或 Base64 字符串',
      actions: [
        { icon: 'lock', label: '编码', solid: true, run: base64EncodeText },
        { icon: 'lockOpen', label: '解码', run: base64DecodeText },
      ],
    },
  },
  {
    id: 'url', name: 'URL 编解码', group: '编码', hint: '链接与参数转义', icon: 'link', keywords: ['url', '链接', '编码', '解码', '参数'],
    form: {
      fieldIcon: 'link', fieldLabel: 'URL 或参数', hint: '粘贴链接或需转义的参数',
      actions: [
        { icon: 'lock', label: '编码', solid: true, run: encodeURIComponentDart },
        { icon: 'lockOpen', label: '解码', run: decodeURIComponentDart },
      ],
    },
    instant: s => {
      if (!/^https?:\/\//i.test(s)) return null;
      try {
        const u = new URL(s);
        return ok(`${u.host}${u.pathname === '/' ? '' : u.pathname}${u.search ? u.search.slice(1) : ''}`);
      } catch (_) { return null; }
    },
  },
  {
    id: 'hex', name: '十六进制', group: '编码', hint: 'UTF-8 文本与 HEX 互转', icon: 'hex', keywords: ['hex', '十六进制', '字节', '编码'],
    form: {
      fieldIcon: 'hex', fieldLabel: '文本或 HEX', hint: '输入文字或类似 48 65 6C 6C 6F',
      actions: [
        { icon: 'lock', label: '转 HEX', solid: true, run: textToHex },
        { icon: 'lockOpen', label: '转文本', run: hexToText },
      ],
    },
  },
  {
    id: 'morse', name: '摩斯电码', group: '编码', hint: '字母数字的点和划互转', icon: 'morse', keywords: ['摩斯', '电码', 'morse'],
    form: {
      fieldIcon: 'morse', fieldLabel: '文本或电码', hint: '输入 SOS 或 ... --- ...',
      actions: [
        { icon: 'lock', label: '转电码', solid: true, run: toMorse },
        { icon: 'lockOpen', label: '转文本', run: fromMorse },
      ],
    },
  },
  // 时间
  { id: 'timestamp', name: '时间戳', group: '时间', hint: '秒 / 毫秒与日期互转', icon: 'clock', keywords: ['时间戳', '时间', '日期', '秒', '毫秒'], panel: 'timestamp', instant: s => /^\d{9,13}$/.test(s) ? fmtStamp(s) : null },
  { id: 'datediff', name: '日期间隔', group: '时间', hint: '距今天数或两个日期相差', icon: 'date', keywords: ['日期', '天数', '间隔', '倒计时', '相差'], panel: 'datediff' },
  // 计算
  { id: 'calc', name: '计算器', group: '计算', hint: '四则、括号与乘方运算', icon: 'calc', keywords: ['计算', '算式', '加减乘除', '计算器'], panel: 'calc' },
  { id: 'percent', name: '百分比', group: '计算', hint: '占比、求百分比与增长率', icon: 'percent', keywords: ['百分比', '占比', '增长率', '%'], panel: 'percent' },
  { id: 'unit', name: '单位换算', group: '计算', hint: '常用长度、重量与温度', icon: 'swap', keywords: ['单位', '换算', '公里', '英里', '斤', '温度', '华氏'], panel: 'unit' },
  // 设计（2.31.12：合并颜色转换与互补色，新增像素转化、拼豆转化）
  { id: 'color', name: '颜色调色台', group: '设计', hint: 'HEX / RGB 调色与互补色', icon: 'drop', keywords: ['颜色', '颜色转换', '互补色', '反相', '灰度', 'hex', 'rgb', '色值', '色号', '调色'], panel: 'color', instant: s => /^#?([0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$/.test(s) ? fmtColor(s) : null },
  { id: 'pixel', name: '像素转化', group: '设计', hint: '图片转无锯齿像素画', icon: 'squares', keywords: ['像素', '像素画', '图片', '马赛克', '像素风', '转化'], panel: 'pixel' },
  { id: 'bead', name: '拼豆转化', group: '设计', hint: '图片转拼豆色号图纸与用量', icon: 'table', keywords: ['拼豆', '豆子', '图纸', '色号', '图片', '手工'], panel: 'bead' },
  // 效率
  { id: 'password', name: '密码生成', group: '效率', hint: '自定义长度的随机密码', icon: 'key', keywords: ['密码', '随机', '生成', '口令'], panel: 'password' },
  { id: 'pick', name: '随机抽选', group: '效率', hint: '从多行选项里随机挑一个', icon: 'shuffle', keywords: ['随机', '抽选', '抽签', '决定', '选择'], form: { fieldIcon: 'shuffle', fieldLabel: '选项', hint: '每行写一个选项', multiLine: true, actions: [{ icon: 'shuffle', label: '抽一个', solid: true, run: randomPick }] } },
  { id: 'split', name: 'AA 分账', group: '效率', hint: '按人数均摊金额', icon: 'split', keywords: ['aa', '分账', '均摊', '转账', '金额'], panel: 'split' },
];

function toolById(id) {
  const aliases = { countdown: 'hourglass', stopwatch: 'hourglass', chrono: 'hourglass' };
  const target = aliases[id] || id;
  return TOOLS.find(t => t.id === target) || TOOLS[0];
}
function searchTools(q) {
  const s = String(q).trim().toLowerCase();
  if (!s) return TOOLS.slice();
  return TOOLS.filter(t => `${t.name} ${t.hint} ${t.group} ${t.keywords.join(' ')}`.toLowerCase().includes(s));
}
function detectInstant(raw) {
  const s = String(raw).trim();
  if (!s) return null;
  for (const t of TOOLS) {
    if (t.fallback || !t.instant) continue;
    const r = t.instant(s);
    if (r) return { tool: t, result: r };
  }
  for (const t of TOOLS) {
    if (!t.fallback || !t.instant) continue;
    const r = t.instant(s);
    if (r) return { tool: t, result: r };
  }
  return null;
}

/* ============ 主题色 ============ */
const ACCENTS = [
  { id: 'auto', name: '自动', light: '#B5622E', dark: '#F0A868' },
  { id: 'orange', name: '橙', light: '#A84607', dark: '#FF9F4A' },
  { id: 'blue', name: '蓝', light: '#0A66C2', dark: '#0A84FF' },
  { id: 'indigo', name: '靛', light: '#5E5CE6', dark: '#8E8CFF' },
  { id: 'purple', name: '紫', light: '#8944AB', dark: '#BF5AF2' },
  { id: 'pink', name: '粉', light: '#C2185B', dark: '#FF6488' },
  { id: 'red', name: '红', light: '#C62828', dark: '#FF6961' },
  { id: 'green', name: '绿', light: '#1E7E43', dark: '#30D158' },
  { id: 'teal', name: '青', light: '#0E7C86', dark: '#40C8E0' },
];
const SCHEMES = [
  { id: 'velvetRed', name: '黑红丝绒', bg: '#1A1A1A', surface: '#330000', button: '#7C0A02', highlight: '#B22222' },
  { id: 'blackGold', name: '黑金贵族', bg: '#111111', surface: '#222222', button: '#B8860B', highlight: '#8B6914' },
  { id: 'chocolate', name: '黑棕巧克力', bg: '#1A120B', surface: '#2C1810', button: '#5D4037', highlight: '#3E2723' },
  { id: 'purpleNight', name: '黑紫暗夜', bg: '#1A1A2E', surface: '#2D2D4A', button: '#4B0082', highlight: '#800080' },
  { id: 'grayLace', name: '黑灰蕾丝', bg: '#1C1C1C', surface: '#2E2E2E', button: '#808080', highlight: '#A9A949' },
];

/* ============ 2.31.12 设计工具数据（与 visual_tools.dart / pickers.dart 同口径） ============ */
const Q_COLOR_SWATCHES = [
  '#F97316', '#EF4444', '#EC4899', '#A855F7',
  '#3B82F6', '#06B6D4', '#10B981', '#EAB308',
  '#111827', '#64748B', '#E5E7EB', '#FFFFFF',
];

const BEAD_PALETTE = [
  ['A1', '纯白', '#FFFFFF'], ['A2', '米白', '#F5F0E1'], ['A3', '浅灰', '#D9D9D9'],
  ['A4', '中灰', '#A6A6A6'], ['A5', '深灰', '#666666'], ['A6', '炭黑', '#222222'],
  ['B1', '浅粉', '#FFD6E0'], ['B2', '樱粉', '#FFA6C1'], ['B3', '玫红', '#E84A7F'],
  ['B4', '桃红', '#D6336C'], ['B5', '珊瑚', '#FF7F6B'],
  ['C1', '浅黄', '#FFF3B0'], ['C2', '奶黄', '#FFE066'], ['C3', '明黄', '#FFD400'],
  ['C4', '橙黄', '#FFAA00'], ['C5', '亮橙', '#FF7A00'], ['C6', '橘红', '#F2542D'],
  ['D1', '浅绿', '#D8F3DC'], ['D2', '嫩绿', '#95D5B2'], ['D3', '草绿', '#52B788'],
  ['D4', '深绿', '#2D6A4F'], ['D5', '墨绿', '#1B4332'],
  ['E1', '浅蓝', '#D6EFFF'], ['E2', '天蓝', '#8ECAE6'], ['E3', '亮蓝', '#3A86FF'],
  ['E4', '宝蓝', '#1D4ED8'], ['E5', '藏蓝', '#1E3A8A'],
  ['F1', '浅紫', '#E9D8FD'], ['F2', '丁香紫', '#B57EDC'], ['F3', '深紫', '#7B2CBF'],
  ['G1', '浅肤', '#FFE0C2'], ['G2', '肤色', '#F1C27D'], ['G3', '浅棕', '#B07D4F'],
  ['G4', '深棕', '#6F4518'], ['G5', '咖啡', '#4A2C16'],
  ['H1', '浅青', '#CFFAFE'], ['H2', '湖青', '#22D3EE'], ['H3', '深青', '#0E7490'],
].map(([code, name, hex]) => ({ code, name, hex, rgb: hexToRgb(hex) }));

function beadNearestIndex(r, g, b) {
  let best = 0, bestD = Infinity;
  for (let i = 0; i < BEAD_PALETTE.length; i++) {
    const [br, bg, bb] = BEAD_PALETTE[i].rgb;
    const dr = r - br, dg = g - bg, db = b - bb;
    const d = 2 * dr * dr + 4 * dg * dg + 3 * db * db;
    if (d < bestD) { bestD = d; best = i; }
  }
  return best;
}
function beadTally(indices) {
  const counts = new Map();
  for (const row of indices) for (const idx of row) counts.set(idx, (counts.get(idx) || 0) + 1);
  return Array.from(counts.entries())
    .map(([idx, count]) => ({ bead: BEAD_PALETTE[idx], count }))
    .sort((a, b) => b.count - a.count);
}
function samplePixelGrid(data, width, height, cols, rows) {
  if (width <= 0 || height <= 0 || cols <= 0 || rows <= 0) return [];
  const out = [];
  for (let y = 0; y < rows; y++) {
    const y0 = Math.floor(y * height / rows);
    const y1 = Math.max(y0 + 1, Math.floor((y + 1) * height / rows));
    const stepY = Math.max(1, Math.floor((y1 - y0) / 8));
    const row = [];
    for (let x = 0; x < cols; x++) {
      const x0 = Math.floor(x * width / cols);
      const x1 = Math.max(x0 + 1, Math.floor((x + 1) * width / cols));
      const stepX = Math.max(1, Math.floor((x1 - x0) / 8));
      let r = 0, g = 0, b = 0, n = 0;
      for (let py = y0; py < y1; py += stepY) {
        for (let px = x0; px < x1; px += stepX) {
          const i = (py * width + px) * 4;
          if (i + 2 >= data.length) continue;
          r += data[i]; g += data[i + 1]; b += data[i + 2]; n++;
        }
      }
      row.push(n === 0 ? [0, 0, 0] : [Math.round(r / n), Math.round(g / n), Math.round(b / n)]);
    }
    out.push(row);
  }
  return out;
}
function gridDims(width, height, gridSize) {
  const longSide = Math.max(width, height);
  return {
    cols: width >= height ? gridSize : Math.max(1, Math.round(gridSize * width / longSide)),
    rows: height > width ? gridSize : Math.max(1, Math.round(gridSize * height / longSide)),
  };
}

const STATE = {
  page: 'tools',
  darkMode: Store.get('darkMode', 2),
  reduce: Store.get('reduce', false),
  layout: Store.get('layout', 'grid'),
  gridAlign: Store.get('gridAlign', 'center'),
  accent: Store.get('accent', 'auto'),
  buttonColor: Store.get('buttonColor', 0xFFFF9F4A),
  bgColor: Store.get('bgColor', null),
  log: Store.get('log', []),
  notes: Store.get('notes', []),
  accounts: Store.get('accounts', []),
  session: Store.get('session', ''),
  surfHistory: Store.get('surfHistory', []),
  instantText: '',
  sampleIndex: 0,
  searchText: '',
  seed: '',
  sheet: null,
  aboutOpen: false,
  layoutPicker: false,
  accentPicker: false,
  quickCatalog: false,
  groupSheet: null,
  navSubmenu: false,
  pomodoroCompleted: Store.get('pomodoroCompleted', 0),
};

function isDark() {
  if (STATE.darkMode === 2) return true;
  if (STATE.darkMode === 1) return false;
  return window.matchMedia && window.matchMedia('(prefers-color-scheme: dark)').matches;
}
function applyTheme() {
  const dark = isDark();
  const root = document.documentElement;
  root.dataset.theme = dark ? 'dark' : 'light';
  root.dataset.reduce = STATE.reduce ? 'true' : 'false';
  if (SCHEMES.some(s => s.id === STATE.accent)) root.dataset.scheme = STATE.accent;
  else root.removeAttribute('data-scheme');

  let accent;
  if (STATE.accent === 'custom' || SCHEMES.some(s => s.id === STATE.accent)) {
    const raw = rgbFromInt(STATE.buttonColor);
    const hsl = hslOf(raw);
    const l = clamp(hsl.l, dark ? 0.48 : 0.30, dark ? 0.74 : 0.50);
    accent = hslToHex(hsl.h, hsl.s, l);
    if (STATE.bgColor !== null) {
      const bg = rgbFromInt(STATE.bgColor);
      root.style.setProperty('--veil', `${rgba(bg, dark ? 0.78 : 0.60)}`);
    }
  } else {
    const a = ACCENTS.find(x => x.id === STATE.accent) || ACCENTS[0];
    accent = dark ? a.dark : a.light;
    root.style.removeProperty('--veil');
  }
  const hsl = hslOf(accent);
  const line = hslToHex(hsl.h, hsl.s, clamp(hsl.l + 0.06, 0, 1));
  root.style.setProperty('--accent', accent);
  root.style.setProperty('--accent-line', line);
  root.style.setProperty('--accent-fill', accent);
  root.style.setProperty('--accent-on-fill', luminance(accent) > 0.42 ? '#000000' : '#FFFFFF');
  root.style.setProperty('--accent-wash', rgba(accent, dark ? 0.20 : 0.12));
  root.style.setProperty('--accent-trail', rgba(accent, dark ? 0.42 : 0.34));
  root.style.setProperty('--accent-trail-mid', rgba(accent, dark ? 0.12 : 0.10));
}
function rgbFromInt(n) { return rgbToHex((n >> 16) & 255, (n >> 8) & 255, n & 255); }
function layoutLabel(m) { return m === 'capsule' ? '胶囊' : (m === 'twocol' ? '双列' : '网格'); }
function gridAlignLabel(a) { return a === 'left' ? '左对齐' : (a === 'right' ? '右对齐' : '居中'); }
function layoutSummary() { return STATE.layout === 'grid' ? `${layoutLabel(STATE.layout)} · ${gridAlignLabel(STATE.gridAlign)}` : layoutLabel(STATE.layout); }

/* ============ 剪贴板与提示 ============ */
let toastTimer = null;
function toast(msg, actionText, onAction) {
  const root = document.getElementById('toastRoot');
  if (!root) return;
  root.innerHTML = `<div class="toast"><span>${esc(msg)}</span>${actionText ? `<button type="button" id="toastAction">${esc(actionText)}</button>` : ''}</div>`;
  clearTimeout(toastTimer);
  if (actionText) document.getElementById('toastAction').onclick = () => { onAction && onAction(); root.innerHTML = ''; };
  toastTimer = setTimeout(() => { root.innerHTML = ''; }, actionText ? 4200 : 2100);
}
async function copyText(text, okMsg = '已复制到剪贴板') {
  if (!text) { toast('还没有可复制的结果'); return false; }
  try {
    if (navigator.clipboard && navigator.clipboard.writeText) await navigator.clipboard.writeText(text);
    else throw new Error('no clipboard');
  } catch (_) {
    const ta = document.createElement('textarea');
    ta.value = text; ta.style.position = 'fixed'; ta.style.opacity = '0';
    document.body.appendChild(ta); ta.select();
    let done = false;
    try { done = document.execCommand('copy'); } catch (_) {}
    ta.remove();
    if (!done) { toast('浏览器限制了自动复制，请手动选中复制'); return false; }
  }
  toast(okMsg);
  return true;
}
async function readClipboard() {
  try {
    if (navigator.clipboard && navigator.clipboard.readText) {
      const t = await navigator.clipboard.readText();
      if (t && t.trim()) return t.trim();
    }
  } catch (_) {}
  return null;
}

/* ============ 轻量 SHA-256（与账号本地存储一致） ============ */
function sha256(ascii) {
  function rightRotate(value, amount) { return (value >>> amount) | (value << (32 - amount)); }
  const mathPow = Math.pow, maxWord = mathPow(2, 32);
  let result = '';
  const words = [];
  const asciiBitLength = ascii.length * 8;
  const hash = sha256.h = sha256.h || [];
  const k = sha256.k = sha256.k || [];
  let primeCounter = k.length;
  const isComposite = {};
  for (let candidate = 2; primeCounter < 64; candidate++) {
    if (!isComposite[candidate]) {
      for (let i = 0; i < 313; i += candidate) isComposite[i] = candidate;
      hash[primeCounter] = (mathPow(candidate, .5) * maxWord) | 0;
      k[primeCounter++] = (mathPow(candidate, 1 / 3) * maxWord) | 0;
    }
  }
  ascii += '\x80';
  while ((ascii.length % 64) - 56) ascii += '\x00';
  for (let i = 0; i < ascii.length; i++) {
    const j = ascii.charCodeAt(i);
    if (j >> 8) return '';
    words[i >> 2] |= j << (((3 - i) % 4) * 8);
  }
  words[words.length] = (asciiBitLength / maxWord) | 0;
  words[words.length] = asciiBitLength;
  for (let j = 0; j < words.length;) {
    const w = words.slice(j, j += 16);
    const oldHash = hash.slice(0);
    for (let i = 0; i < 64; i++) {
      const w15 = w[i - 15], w2 = w[i - 2];
      const a = hash[0], e = hash[4];
      const temp1 = hash[7] + (rightRotate(e, 6) ^ rightRotate(e, 11) ^ rightRotate(e, 25)) + ((e & hash[5]) ^ ((~e) & hash[6])) + k[i] + (w[i] = w[i] || (rightRotate(w15, 7) ^ rightRotate(w15, 18) ^ (w15 >>> 3)) + w[i - 7] + (rightRotate(w2, 17) ^ rightRotate(w2, 19) ^ (w2 >>> 10)));
      const temp2 = (rightRotate(a, 2) ^ rightRotate(a, 13) ^ rightRotate(a, 22)) + ((a & hash[1]) ^ (a & hash[2]) ^ (hash[1] & hash[2]));
      hash = [(temp1 + temp2) | 0].concat(hash);
      hash[4] = (hash[4] + temp1) | 0;
      hash.pop();
    }
    for (let i = 0; i < 8; i++) hash[i] = (hash[i] + oldHash[i]) | 0;
  }
  for (let i = 0; i < 8; i++) {
    for (let j = 3; j + 1; j--) {
      const b = (hash[i] >> (j * 8)) & 255;
      result += ((b < 16) ? '0' : '') + b.toString(16);
    }
  }
  return result;
}

/* ============ 使用记录 / 账号 ============ */
function recordTool(id) {
  STATE.log = [{ id, at: Date.now() }, ...STATE.log.filter(x => x.id !== id)].slice(0, 40);
  Store.set('log', STATE.log);
}
function currentAccount() { return STATE.accounts.find(a => a.id === STATE.session) || null; }
function accountSave() { Store.set('accounts', STATE.accounts); Store.set('session', STATE.session); }
function accountHash(salt, username, password) { return sha256(`qinglight|${salt}|${username.toLowerCase()}|${password}`); }
function normalizeSurf(raw) {
  let s = String(raw).trim();
  if (!s) return '';
  if (!/^https?:\/\//i.test(s)) {
    if (/^[\w-]+(\.[\w-]+)+(\/\S*)?$/.test(s)) s = 'https://' + s;
    else s = 'https://www.bing.com/search?q=' + encodeURIComponent(s);
  }
  return s;
}

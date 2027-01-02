import 'dart:math' as math;
import 'package:flutter/material.dart';

/// 单色线描图标库（与 qinglight-focus.html 的 P 表 1:1 对应）
/// 自带极简 SVG path 解析器，无需任何第三方包或 WebView。
const Map<String, String> P = {
  'search': 'M20 20l-3.6-3.6',
  'xmark': 'M6 6l12 12M18 6L6 18',
  'xmarkCircle': 'M9 9l6 6M15 9l-6 6',
  'checkmark': 'M5 12.5l4.5 4.5L19 7',
  'checkCircle': 'M8 12.3l2.6 2.6L16.5 9',
  'chevRight': 'M9 5l7 7-7 7',
  'docText': 'M8 8h8M8 12h8M8 16h5',
  'docOnDoc': 'M16 18v2a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V9a2 2 0 0 1 2-2h2',
  'braces': 'M9 3H7a2 2 0 0 0-2 2v4a2 2 0 0 1-2 2 2 2 0 0 1 2 2v4a2 2 0 0 0 2 2h2M15 3h2a2 2 0 0 1 2 2v4a2 2 0 0 0 2 2 2 2 0 0 0-2 2v4a2 2 0 0 1-2 2h-2',
  'clock': 'M12 7v5l3.5 2',
  'drop': 'M12 3s6.5 7 6.5 11.5a6.5 6.5 0 0 1-13 0C5.5 10 12 3 12 3z',
  'textformat': 'M4 7V5h16v2M12 5v14M9 19h6',
  'textAlign': 'M4 6h16M4 11h11M4 16h14M4 21h8',
  'compress': 'M4 9h6V4M20 15h-6v5M20 4l-6 6M4 20l6-6',
  'lock': 'M8 10V7a4 4 0 0 1 8 0v3',
  'lockOpen': 'M8 10V7a4 4 0 0 1 7.6-1.7',
  'link': 'M10 13a5 5 0 0 0 7.5.5l2-2a5 5 0 0 0-7-7l-1.2 1.2M14 11a5 5 0 0 0-7.5-.5l-2 2a5 5 0 0 0 7 7l1.2-1.2',
  'key': 'M11 12l9-9M17 3l4 4M14 6l4 4',
  'arrowClockwise': 'M20 12a8 8 0 1 1-2.3-5.7M20 4v5h-5',
  'arrowUpRight': 'M7 17L17 7M8 7h9v9',
  'trash': 'M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13M10 11v5M14 11v5',
  'moon': 'M20 14.5A8.5 8.5 0 0 1 9.5 4a8.5 8.5 0 1 0 10.5 10.5z',
  'bolt': 'M13 2L5 13h6l-1 9 9-12h-6l1-8z',
  'number': 'M6 8h3V4M5 16h4M15 4l-3 16M14 12h5',
  'paintbrush': 'M14 4l6 6-8 8-6-6 8-8zM6 12c-2 0-3 1.5-3 3.5S3 20 4 20c2 0 3-1.5 3-3.5',
  'calendar': 'M3.5 10h17M8 3v4M16 3v4',
  'squares': 'M3.5 3.5h7v7h-7zM13.5 3.5h7v7h-7zM3.5 13.5h7v7h-7zM13.5 13.5h7v7h-7z',
  'infoCircle': 'M12 11v5M12 8h.01',
  'sparkText': 'M4 6h16M4 12h10M4 18h7M17 15l1 2 2 1-2 1-1 2-1-2-2-1 2-1 1-2z',
  'sparkle': 'M12 3l1.8 5.2L19 10l-5.2 1.8L12 17l-1.8-5.2L5 10l5.2-1.8z',
  'sun': 'M12 2.5v2.2M12 19.3v2.2M4.9 4.9l1.6 1.6M17.5 17.5l1.6 1.6M2.5 12h2.2M19.3 12h2.2M4.9 19.1l1.6-1.6M17.5 6.5l1.6-1.6',
  'recent': 'M4 12a8 8 0 1 0 2.4-5.7M4 4v4h4M12 8v4l3 2',
  'compass': 'M15.5 8.5l-2 5-5 2 2-5 5-2z',
  'calc': 'M5 3h14v18H5zM8 7h8M8 11h2M14 11h2M8 15h2M14 15h2M8 19h8',
  'percent': 'M6 18L18 6M7 7a2 2 0 1 1 0 4 2 2 0 0 1 0-4zM17 13a2 2 0 1 1 0 4 2 2 0 0 1 0-4z',
  'swap': 'M4 8h14l-3-3M20 16H6l3 3',
  'morse': 'M3 12h2M8 12h1M13 12h3M20 12h1',
  'shuffle': 'M4 6h4l8 12h4M4 18h4l3-4.5M14 9.5L16 6h4M18 4l2 2-2 2M18 16l2 2-2 2',
  'split': 'M12 3v18M4 8h6M4 16h6M14 8h6M14 16h6',
  'date': 'M8 12h3v3H8zM8 3v4M16 3v4',
  'eraser': 'M4 15l8-8 6 6-5 5H7zM14 20h6',
  'hex': 'M8 4l8 4v8l-8 4-8-4V8zM8 4v8l8 4M8 12L16 8',
  'invert': 'M12 3a9 9 0 1 0 0 18V3z',
  'note': 'M5 4h14v16H5zM8 9h8M8 13h8M8 17h5',
  'hourglass': 'M7 3h10M7 21h10M8 3v4l4 5-4 5v4M16 3v4l-4 5 4 5v4',
  'stopwatch': 'M9 3h6M12 3v3M12 7a7 7 0 1 0 0 14 7 7 0 0 0 0-14zM12 11v4l2.5 1.5',
  'rmb': 'M7 4l5 6 5-6M12 10v10M7 13h10M7 17h10',
  'plus': 'M12 5v14M5 12h14',
  'minus': 'M5 12h14',
  // 笔记编辑 / 浏览器 / Telegram 风格设置所需图标
  'undo': 'M8 7L4 11l4 4M4 11h10a5 5 0 0 1 0 10h-2',
  'redo': 'M16 7l4 4-4 4M20 11H10a5 5 0 0 0 0 10h2',
  'share': 'M12 3v12M8 7l4-4 4 4M5 13v7h14v-7',
  'dots': 'M12 5v.01M12 12v.01M12 19v.01',
  'chevDown': 'M5 9l7 7 7-7',
  'chevUp': 'M5 15l7-7 7 7',
  'chevLeft': 'M15 5l-7 7 7 7',
  'bullet': 'M9 6h11M9 12h11M9 18h11M4 6v.01M4 12v.01M4 18v.01',
  'listNum': 'M9 6h11M9 12h11M9 18h11M4 5v3M3.5 16h1.5V15H4v-2h2M4 20h2l-2-3h2',
  'checkList': 'M4 7l2 2 3-3M11 8h9M4 16l2 2 3-3M11 17h9',
  'mic': 'M12 3a3 3 0 0 0-3 3v5a3 3 0 0 0 6 0V6a3 3 0 0 0-3-3zM6 11a6 6 0 0 0 12 0M12 17v4M9 21h6',
  'lens': 'M4 8V6a2 2 0 0 1 2-2h2M16 4h2a2 2 0 0 1 2 2v2M20 16v2a2 2 0 0 1-2 2h-2M8 20H6a2 2 0 0 1-2-2v-2',
  'book': 'M6 4h12a2 2 0 0 1 2 2v14H8a2 2 0 0 1-2-2V4zM6 18a2 2 0 0 1 2-2h12',
  'user': 'M12 12a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM5 20a7 7 0 0 1 14 0',
  'camera': 'M4 8h3l1.5-2h7L17 8h3v11H4zM12 16.5a3.5 3.5 0 1 0 0-7 3.5 3.5 0 0 0 0 7z',
  'pencil': 'M4 20l4-1 11-11-3-3L5 16zM14 7l3 3',
  'gear': 'M12 9a3 3 0 1 0 0 6 3 3 0 0 0 0-6zM12 3v2M12 19v2M3 12h2M19 12h2M5.6 5.6l1.4 1.4M17 17l1.4 1.4M18.4 5.6L17 7M7 17l-1.4 1.4',
  'chat': 'M20 11.5a7.5 7.5 0 0 1-7.5 7.5c-1.2 0-2.3-.3-3.3-.8L4 20l1.3-4.2a7.5 7.5 0 1 1 14.7-4.3z',
  'archive': 'M4 5h16v4H4zM6 9v10h12V9M10 13h4',
  'bell': 'M6 16V11a6 6 0 0 1 12 0v5l2 2H4zM10 21h4',
  'home': 'M4 11l8-7 8 7M6 10v10h12V10M10 20v-6h4v6',
  // 原子 / 移动浏览器 / 账号所需图标
  'atom': 'M21.2 12C21.2 10.18 17.08 8.7 12 8.7C6.92 8.7 2.8 10.18 2.8 12C2.8 13.82 6.92 15.3 12 15.3C17.08 15.3 21.2 13.82 21.2 12M16.6 19.97C18.18 19.06 17.4 14.75 14.86 10.35C12.32 5.95 8.98 3.12 7.4 4.03C5.82 4.94 6.6 9.25 9.14 13.65C11.68 18.05 15.02 20.88 16.6 19.97M7.4 19.97C8.98 20.88 12.32 18.05 14.86 13.65C17.4 9.25 18.18 4.94 16.6 4.03C15.02 3.12 11.68 5.95 9.14 10.35C6.6 14.75 5.82 19.06 7.4 19.97',
  'shield': 'M12 3l7 3v5c0 4.6-3 8.3-7 10-4-1.7-7-5.4-7-10V6z',
  'scan': 'M4 8V6a2 2 0 0 1 2-2h2M16 4h2a2 2 0 0 1 2 2v2M20 16v2a2 2 0 0 1-2 2h-2M8 20H6a2 2 0 0 1-2-2v-2M4 12h16',
  'menu': 'M4 7h16M4 12h16M4 17h16',
  'tabs': 'M7 7h12v12H7zM5 17H4a1 1 0 0 1-1-1V5a1 1 0 0 1 1-1h11a1 1 0 0 1 1 1v1',
  'incognito': 'M4 13h16M7 13l1.5-4h7L17 13M9 16a2 2 0 1 0 0 4 2 2 0 0 0 0-4zM15 16a2 2 0 1 0 0 4 2 2 0 0 0 0-4z',
  'logout': 'M10 4H5a2 2 0 0 0-2 2v12a2 2 0 0 0 2 2h5M14 8l4 4-4 4M8 12h10',
  'heart': 'M12 20s-7-4.6-7-10a4 4 0 0 1 7-2.6A4 4 0 0 1 19 10c0 5.4-7 10-7 10z',
  // 随手记块编辑器所需图标
  'bold': 'M6 4h7a4 4 0 0 1 0 8H6zM6 12h8a4 4 0 0 1 0 8H6z',
  'italic': 'M10 4h9M5 20h9M14 4l-4 16',
  'table': 'M4 5h16v14H4zM4 10h16M4 15h16M10 5v14',
  'math': 'M5 6h4l3 6 3-6h4M8 18h8M12 12l-4 6M12 12l4 6',
  'image': 'M4 6h16v12H4zM4 16l4-4 3 3 4-5 5 6M8.5 9a1 1 0 1 0 0-2 1 1 0 0 0 0 2z',
  'attach': 'M8 12l6-6a3 3 0 0 1 4 4l-8 8a5 5 0 0 1-7-7l8-8',
  'star': 'M12 4l2.4 5 5.6.8-4 4 .9 5.6-4.9-2.6-4.9 2.6.9-5.6-4-4 5.6-.8z',
  'graph': 'M6 6a2 2 0 1 0 0-4 2 2 0 0 0 0 4zM18 8a2 2 0 1 0 0-4 2 2 0 0 0 0 4zM12 20a2 2 0 1 0 0-4 2 2 0 0 0 0 4zM7.7 5.2l8.6 1.6M7.5 7.5l3.5 10M16.5 9.5l-3.5 8',
  // 番茄钟：番茄轮廓 + 蒂与叶
  'tomato': 'M12 7c4.2 0 7.5 2.9 7.5 7.2 0 4.2-3.3 7.3-7.5 7.3S4.5 18.4 4.5 14.2C4.5 9.9 7.8 7 12 7zM12 7V4M12 5c1.6-1.8 3.6-1.8 4.5-1M12 5c-1.6-1.8-3.6-1.8-4.5-1',
  'play': 'M8 5l11 7-11 7z',
};

// 与 HTML P 表合并的封闭图形（搜索、圆形、矩形、锁体、日历框）
const Map<String, String> P_EXTRA = {
  'search': 'M18 11a7 7 0 1 1-14 0 7 7 0 0 1 14 0z',
  'xmarkCircle': 'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18z',
  'checkCircle': 'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18z',
  'docText': 'M7 3h10a3 3 0 0 1 3 3v12a3 3 0 0 1-3 3H7a3 3 0 0 1-3-3V6a3 3 0 0 1 3-3z',
  'docOnDoc': 'M10 3h6a2.5 2.5 0 0 1 2.5 2.5v10',
  'braces': '',
  'clock': 'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18z',
  'lock': 'M5 10h14v11a2.5 2.5 0 0 1-2.5 2.5h-9A2.5 2.5 0 0 1 5 21z',
  'lockOpen': 'M5 10h14v11a2.5 2.5 0 0 1-2.5 2.5h-9A2.5 2.5 0 0 1 5 21z',
  'key': 'M12 15a4 4 0 1 1-8 0 4 4 0 0 1 8 0z',
  'calendar': 'M6 5h12a2.5 2.5 0 0 1 2.5 2.5v10A2.5 2.5 0 0 1 18 20H6a2.5 2.5 0 0 1-2.5-2.5v-10A2.5 2.5 0 0 1 6 5z',
  'infoCircle': 'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18z',
  'sun': 'M12 9a3 3 0 1 0 0 6 3 3 0 0 0 0-6z',
  'compass': 'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18z',
  'calc': 'M5 3h14v18H5z',
  'date': 'M6 5h12a2.5 2.5 0 0 1 2.5 2.5v10A2.5 2.5 0 0 1 18 20H6a2.5 2.5 0 0 1-2.5-2.5v-10A2.5 2.5 0 0 1 6 5z',
  'hex': 'M8 4l8 4v8l-8 4-8-4V8z',
  'invert': 'M12 3a9 9 0 1 0 0 18 9 9 0 0 0 0-18z',
  'atom': 'M14 12a2 2 0 1 1-4 0 2 2 0 0 1 4 0z',
  'shield': 'M12 4l6 2.5v4.2c0 3.8-2.4 6.8-6 8.3-3.6-1.5-6-4.5-6-8.3V6.5z',
};

final Map<String, Path> _cache = {};

class _ParsedPath {
  final Path path;
  final Rect bounds;
  const _ParsedPath(this.path, this.bounds);
}

_ParsedPath _buildPath(String input) {
  final tokens = RegExp(r'[MmLlHhVvCcSsQqTtAaZz]|-?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?')
      .allMatches(input)
      .map((m) => m.group(0)!)
      .toList();
  final path = Path();
  var minX = double.infinity, maxX = -double.infinity;
  var minY = double.infinity, maxY = -double.infinity;
  void mark(double px, double py) {
    if (px < minX) minX = px;
    if (px > maxX) maxX = px;
    if (py < minY) minY = py;
    if (py > maxY) maxY = py;
  }
  int i = 0;
  String cmd = '';
  double x = 0, y = 0, sx = 0, sy = 0;
  double lastCx = 0, lastCy = 0, lastQx = 0, lastQy = 0;
  String lastCmd = '';

  double num() => double.parse(tokens[i++]);
  bool moreNumbers() => i < tokens.length && !RegExp(r'[MmLlHhVvCcSsQqTtAaZz]').hasMatch(tokens[i]);

  while (i < tokens.length) {
    if (RegExp(r'[MmLlHhVvCcSsQqTtAaZz]').hasMatch(tokens[i])) {
      cmd = tokens[i++];
    } else if (cmd.isEmpty) {
      break;
    }
    final rel = cmd == cmd.toLowerCase();
    final c = cmd.toUpperCase();
    switch (c) {
      case 'M':
        final nx = num(), ny = num();
        x = rel ? x + nx : nx;
        y = rel ? y + ny : ny;
        path.moveTo(x, y);
        sx = x; sy = y;
        cmd = rel ? 'l' : 'L';
        break;
      case 'L':
        final nx = num(), ny = num();
        x = rel ? x + nx : nx;
        y = rel ? y + ny : ny;
        path.lineTo(x, y);
        break;
      case 'H':
        final nx = num();
        x = rel ? x + nx : nx;
        path.lineTo(x, y);
        break;
      case 'V':
        final ny = num();
        y = rel ? y + ny : ny;
        path.lineTo(x, y);
        break;
      case 'C':
        final x1 = num(), y1 = num(), x2 = num(), y2 = num(), nx = num(), ny = num();
        final ax = rel ? x + x1 : x1, ay = rel ? y + y1 : y1;
        final bx = rel ? x + x2 : x2, by = rel ? y + y2 : y2;
        final ex = rel ? x + nx : nx, ey = rel ? y + ny : ny;
        path.cubicTo(ax, ay, bx, by, ex, ey);
        lastCx = bx; lastCy = by;
        x = ex; y = ey;
        break;
      case 'S':
        final x2 = num(), y2 = num(), nx = num(), ny = num();
        final ax = lastCmd == 'C' || lastCmd == 'S' ? 2 * x - lastCx : x;
        final ay = lastCmd == 'C' || lastCmd == 'S' ? 2 * y - lastCy : y;
        final bx = rel ? x + x2 : x2, by = rel ? y + y2 : y2;
        final ex = rel ? x + nx : nx, ey = rel ? y + ny : ny;
        path.cubicTo(ax, ay, bx, by, ex, ey);
        lastCx = bx; lastCy = by;
        x = ex; y = ey;
        break;
      case 'Q':
        final qx = num(), qy = num(), nx = num(), ny = num();
        final ax = rel ? x + qx : qx, ay = rel ? y + qy : qy;
        final ex = rel ? x + nx : nx, ey = rel ? y + ny : ny;
        path.quadraticBezierTo(ax, ay, ex, ey);
        lastQx = ax; lastQy = ay;
        x = ex; y = ey;
        break;
      case 'T':
        final nx = num(), ny = num();
        final ax = lastCmd == 'Q' || lastCmd == 'T' ? 2 * x - lastQx : x;
        final ay = lastCmd == 'Q' || lastCmd == 'T' ? 2 * y - lastQy : y;
        final ex = rel ? x + nx : nx, ey = rel ? y + ny : ny;
        path.quadraticBezierTo(ax, ay, ex, ey);
        lastQx = ax; lastQy = ay;
        x = ex; y = ey;
        break;
      case 'A':
        final rx = num(), ry = num(); /* rotation = */ num();
        final largeArc = num() != 0;
        final sweep = num() != 0;
        final nx = num(), ny = num();
        final ex = rel ? x + nx : nx, ey = rel ? y + ny : ny;
        _arcTo(path, x, y, ex, ey, rx, ry, largeArc, sweep);
        x = ex; y = ey;
        break;
      case 'Z':
        path.close();
        x = sx; y = sy;
        break;
    }
    mark(x, y);
    lastCmd = c;
    if (!moreNumbers()) cmd = '';
  }
  final pb = path.getBounds();
  if (!pb.isEmpty) {
    if (pb.left < minX) minX = pb.left;
    if (pb.right > maxX) maxX = pb.right;
    if (pb.top < minY) minY = pb.top;
    if (pb.bottom > maxY) maxY = pb.bottom;
  }
  // 给纯水平 / 垂直线描边图标留出极小厚度，避免 Rect.isEmpty 把有效包围盒误判为空
  final bounds = minX <= maxX
      ? Rect.fromLTRB(minX, minY, maxX + 0.0001, maxY + 0.0001)
      : Rect.zero;
  return _ParsedPath(path, bounds);
}

/// SVG 端点参数圆弧（图标库内 rx == ry 且无旋转）
void _arcTo(Path path, double x0, double y0, double x1, double y1,
    double rx, double ry, bool largeArc, bool sweep) {
  if (rx == 0 || ry == 0 || (x0 == x1 && y0 == y1)) {
    path.lineTo(x1, y1);
    return;
  }
  final r = rx.abs();
  final dx = (x0 - x1) / 2, dy = (y0 - y1) / 2;
  final distSq = dx * dx + dy * dy;
  final rr = r * r;
  // SVG 1.1 Appendix F.6.5：半径过小时先按比例放大到刚好容纳弦
  final r2 = distSq > rr ? math.sqrt(distSq) : r;
  final h = math.sqrt(math.max(0.0, r2 * r2 - distSq));
  final sqrtDist = math.sqrt(distSq);
  final sign = (largeArc == sweep) ? -1.0 : 1.0;
  // 注意 dx/dy 的符号：cx' = +h*dy/d，cy' = -h*dx/d（此前写反导致圆弧残缺）
  final cx = (x0 + x1) / 2 + sign * h * (dy / sqrtDist);
  final cy = (y0 + y1) / 2 + sign * h * (-dx / sqrtDist);
  final start = math.atan2(y0 - cy, x0 - cx);
  final end = math.atan2(y1 - cy, x1 - cx);
  var delta = end - start;
  if (sweep && delta < 0) delta += 2 * math.pi;
  if (!sweep && delta > 0) delta -= 2 * math.pi;
  path.arcTo(
    Rect.fromCircle(center: Offset(cx, cy), radius: r2),
    start, delta, false,
  );
}

final Map<String, Rect> _boundsCache = {};

Rect _mergeBounds(Rect a, Rect b) {
  if (a.isEmpty) return b;
  if (b.isEmpty) return a;
  return Rect.fromLTRB(
    math.min(a.left, b.left), math.min(a.top, b.top),
    math.max(a.right, b.right), math.max(a.bottom, b.bottom),
  );
}

class _CenteredIcon {
  final Path path;
  final Rect bounds;
  const _CenteredIcon(this.path, this.bounds);
}

_CenteredIcon _parseIcon(String name) {
  if (name == 'search') {
    final parsed = _buildPath('M18 11a7 7 0 1 1-14 0 7 7 0 0 1 14 0zM20 20l-3.6-3.6');
    return _CenteredIcon(parsed.path, parsed.bounds);
  }
  final base = P[name] ?? '';
  final extra = P_EXTRA[name] ?? '';
  final p = Path();
  var bounds = Rect.zero;
  if (extra.isNotEmpty) {
    final ep = _buildPath(extra);
    p.addPath(ep.path, Offset.zero);
    bounds = _mergeBounds(bounds, ep.bounds);
  }
  if (base.isNotEmpty) {
    final bp = _buildPath(base);
    p.addPath(bp.path, Offset.zero);
    bounds = _mergeBounds(bounds, bp.bounds);
  }
  return _CenteredIcon(p, bounds);
}

/// 全局自动居中：把图标几何包围盒中心平移到 24×24 画布中心。
/// hex 等图标原始坐标只占 x=0..16（中心 8），会肉眼可见地偏左；
/// 统一在这里归一化，任何新增图标也自动居中，无需逐处手调坐标。
_CenteredIcon _centeredIcon(String name) {
  final parsed = _parseIcon(name);
  final raw = parsed.bounds;
  if (raw.isEmpty) return parsed;
  final dx = 12.0 - (raw.left + raw.right) / 2.0;
  final dy = 12.0 - (raw.top + raw.bottom) / 2.0;
  if (dx.abs() < 0.01 && dy.abs() < 0.01) return parsed;
  return _CenteredIcon(
    Path()..addPath(parsed.path, Offset(dx, dy)),
    raw.shift(Offset(dx, dy)),
  );
}

/// 归一化后的图标几何包围盒，供居中测试使用。
Rect iconBounds(String name) => _boundsCache.putIfAbsent(name, () => _centeredIcon(name).bounds);

Path iconPath(String name) {
  final key = name == 'search' ? 'search' : '$name|${P[name] ?? ''}|${P_EXTRA[name] ?? ''}';
  return _cache.putIfAbsent(key, () => _centeredIcon(name).path);
}

class QIcon extends StatelessWidget {
  final String name;
  final double size;
  final Color color;
  final double strokeWidth;
  const QIcon(this.name, {Key? key, this.size = 18, required this.color, this.strokeWidth = 2.0})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    // 小图标不低于 2px 实际描边，避免细如发丝的「AI 味」线宽
    final w = strokeWidth.clamp(2.0, 4.0);
    return CustomPaint(
      size: Size(size, size),
      painter: _IconPainter(iconPath(name), color, w, size / 24.0),
    );
  }
}

class _IconPainter extends CustomPainter {
  final Path path;
  final Color color;
  final double strokeWidth;
  final double scale;
  _IconPainter(this.path, this.color, this.strokeWidth, this.scale);

  @override
  void paint(Canvas canvas, Size size) {
    // canvas.scale(scale) 已经缩放了路径与线宽，这里用 strokeWidth / scale 抵消，
    // 让屏幕上的实际线宽恒等于 strokeWidth，避免小按钮图标被二次缩放成细丝。
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = scale > 0 ? strokeWidth / scale : strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.save();
    canvas.scale(scale);
    canvas.drawPath(path, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _IconPainter old) =>
      old.path != path || old.color != color || old.strokeWidth != strokeWidth || old.scale != scale;
}

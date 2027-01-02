import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'chrono_service.dart';
import 'glass.dart';
import 'icons.dart';
import 'pickers.dart';
import 'registry.dart';
import 'theme.dart';
import 'widgets.dart';

export 'chrono_service.dart' show formatCountdownClock, formatStopwatchClock;

/// ============================================================
/// 计时与秒表：倒计时 + 秒表，一页两用
///
/// 倒计时用沙漏（剩余时间漏尽），秒表用机械表盘（经过时间顺时针扫秒），
/// 两种计时各有符合语义的表盘，不再让秒表套沙漏。
/// 倒计时用「时 / 分 / 秒」三列滚轮滚动设定，不再让用户手打时长；
/// 快捷时长、常用时长与口语解析（兼容旧收藏）继续保留。
/// 计时由 ChronoService 托管，退出工具 / 重启应用都不会丢。
/// ============================================================

const Map<String, int> _unitSec = {
  '秒钟': 1, '秒': 1, 'seconds': 1, 'second': 1, 'secs': 1, 'sec': 1, 's': 1,
  '分钟': 60, '分': 60, 'minutes': 60, 'minute': 60, 'mins': 60, 'min': 60, 'm': 60,
  '小时': 3600, '时': 3600, 'hours': 3600, 'hour': 3600, 'hrs': 3600, 'hr': 3600, 'h': 3600,
  '天': 86400, '日': 86400, 'days': 86400, 'day': 86400, 'd': 86400,
  '周': 604800, '星期': 604800, '礼拜': 604800, 'weeks': 604800, 'week': 604800, 'w': 604800,
};

int? _cnNumber(String s) {
  const digits = {
    '零': 0, '一': 1, '二': 2, '两': 2, '三': 3, '四': 4,
    '五': 5, '六': 6, '七': 7, '八': 8, '九': 9,
  };
  if (s == '十') return 10;
  if (s.contains('十')) {
    final parts = s.split('十');
    if (parts.length != 2) return null;
    final a = parts[0].isEmpty ? 1 : digits[parts[0]];
    final b = parts[1].isEmpty ? 0 : digits[parts[1]];
    if (a == null || b == null) return null;
    return a * 10 + b;
  }
  if (s.length == 1) return digits[s];
  return null;
}

double? _quantity(String raw) {
  final s = raw.toLowerCase().trim();
  final n = double.tryParse(s);
  if (n != null) return n;
  if (s == '半') return 0.5;
  return _cnNumber(s)?.toDouble();
}

/// 把用户口语化的时长解析为 Duration。
/// 支持：25 / 25分 / 25分钟 / 1小时30分 / 半小时 / 一个半小时 /
/// 一刻钟 / 90秒 / 1天 / 1周 / 1.5小时 / 25:00 / 01:30:00。
/// 为了兼容老用户，也支持直接写「2027-01-01」目标日期。
/// 无法解析时返回 null。
Duration? parseFriendlyDuration(String raw) {
  final s = raw.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '');
  if (s.isEmpty) return null;

  // 兼容旧版日期写法：不是主推方式，但写了仍能算出剩余时长
  final dateM = RegExp(r'^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})(?:[t]?(\d{1,2}):(\d{1,2}))?$')
      .firstMatch(s);
  if (dateM != null) {
    final target = DateTime(
      int.parse(dateM.group(1)!), int.parse(dateM.group(2)!), int.parse(dateM.group(3)!),
      int.parse(dateM.group(4) ?? '0'), int.parse(dateM.group(5) ?? '0'),
    );
    final diff = target.difference(DateTime.now());
    return diff <= Duration.zero ? null : diff;
  }

  // 纯数字默认按分钟：25 → 25 分钟（番茄钟、泡面、午睡都是分钟级）
  if (RegExp(r'^\d+(?:\.\d+)?$').hasMatch(s)) {
    final v = double.parse(s);
    return v > 0 ? Duration(milliseconds: (v * 60000).round()) : null;
  }
  // 25:00 → 25 分，01:30:00 → 1 小时 30 分
  final colon = RegExp(r'^(\d{1,2}):(\d{2})(?::(\d{2}))?$').firstMatch(s);
  if (colon != null) {
    final a = int.parse(colon.group(1)!);
    final b = int.parse(colon.group(2)!);
    final c = int.parse(colon.group(3) ?? '0');
    if (b >= 60 || c >= 60) return null;
    return colon.group(3) == null
        ? Duration(minutes: a, seconds: b)
        : Duration(hours: a, minutes: b, seconds: c);
  }

  if (s == '一刻钟' || s == '一刻') return const Duration(minutes: 15);
  final halfM = RegExp(r'^半(小时|时|分钟|分)$').firstMatch(s);
  if (halfM != null) {
    return Duration(seconds: (_unitSec[halfM.group(1)!]! * 0.5).round());
  }
  final oneHalfM = RegExp(r'^([一二两三四五六七八九十\d]+)个半(小时|时|分钟|分)$').firstMatch(s);
  if (oneHalfM != null) {
    final q = _quantity(oneHalfM.group(1)!);
    if (q == null) return null;
    return Duration(seconds: ((q + 0.5) * _unitSec[oneHalfM.group(2)!]!).round());
  }

  final unitAlt = (_unitSec.keys.toList()..sort((a, b) => b.length.compareTo(a.length))).join('|');
  final re = RegExp(r'(\d+(?:\.\d+)?|[一二两三四五六七八九十半]+)(' + unitAlt + r')');
  final matches = re.allMatches(s).toList();
  var totalSec = 0.0;
  var covered = 0;
  for (final m in matches) {
    final q = _quantity(m.group(1)!);
    final u = _unitSec[m.group(2)!]!;
    if (q == null) return null;
    totalSec += q * u;
    covered += m.end - m.start;
  }
  if (matches.isEmpty || covered != s.length || totalSec <= 0) return null;
  if (totalSec > 365 * 86400) return null;
  return Duration(seconds: totalSec.round());
}

class _Preset {
  final String label;
  final Duration duration;
  const _Preset(this.label, this.duration);
}

const List<_Preset> _presets = [
  _Preset('1 分', Duration(minutes: 1)),
  _Preset('5 分', Duration(minutes: 5)),
  _Preset('15 分', Duration(minutes: 15)),
  _Preset('25 分', Duration(minutes: 25)),
  _Preset('45 分', Duration(minutes: 45)),
  _Preset('1 小时', Duration(hours: 1)),
  _Preset('1 天', Duration(days: 1)),
];

/// 写实沙漏：吹制玻璃曲线、漏斗形沙面、安息角沙丘与细腰落沙。
/// [fill] 表示下腔积沙比例 0..1：0 = 上满下空，1 = 上空下满。
/// 倒计时上腔随时间见底，秒表下腔随时间堆积，方向与「沙漏」语义一致。
class _HourglassPainter extends CustomPainter {
  final double fill;
  final Color outline;
  final Color sand;
  final bool flowing;
  final bool dark;
  /// 落沙相位 0..1，由计时刷新驱动，让沙粒沿细腰连续下落
  final double phase;

  const _HourglassPainter({
    required this.fill,
    required this.outline,
    required this.sand,
    required this.flowing,
    required this.dark,
    required this.phase,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final v = fill.clamp(0.0, 1.0);
    final cx = size.width / 2;
    const capH = 6.5;
    const capInset = 3.0;
    const neck = 3.8;
    const neckGap = 8.5;
    final topY = capH + 2.5;
    final botY = size.height - capH - 2.5;
    final mid = size.height / 2;
    final halfW = cx - capInset - 2.0;
    final upperBottom = mid - neckGap;
    final lowerTop = mid + neckGap;
    final upperH = upperBottom - topY;
    final lowerH = botY - lowerTop;

    // 上腔玻璃泡：宽口先直下，再以贝塞尔曲线柔和收向细腰
    final upper = Path()
      ..moveTo(cx - halfW, topY)
      ..cubicTo(
        cx - halfW, topY + upperH * 0.44,
        cx - neck - 4.5, upperBottom - upperH * 0.28,
        cx - neck, upperBottom,
      )
      ..lineTo(cx + neck, upperBottom)
      ..cubicTo(
        cx + neck + 4.5, upperBottom - upperH * 0.28,
        cx + halfW, topY + upperH * 0.44,
        cx + halfW, topY,
      )
      ..close();

    // 下腔玻璃泡：细腰镜像展开到宽底
    final lower = Path()
      ..moveTo(cx - neck, lowerTop)
      ..cubicTo(
        cx - neck - 4.5, lowerTop + lowerH * 0.28,
        cx - halfW, botY - lowerH * 0.44,
        cx - halfW, botY,
      )
      ..lineTo(cx + halfW, botY)
      ..cubicTo(
        cx + halfW, botY - lowerH * 0.44,
        cx + neck + 4.5, lowerTop + lowerH * 0.28,
        cx + neck, lowerTop,
      )
      ..close();

    // 1. 玻璃腔体：单层哑光底色，不用高光渐变，避免塑料折射感
    final glass = Path()
      ..addPath(upper, Offset.zero)
      ..addPath(lower, Offset.zero)
      ..addRect(Rect.fromLTRB(cx - neck, upperBottom, cx + neck, lowerTop));
    canvas.drawPath(glass, Paint()
      ..color = dark ? Colors.white.withOpacity(0.045) : const Color(0xFFF6EFE2).withOpacity(0.42));

    // 2. 上腔剩沙：沙从细腰漏走，沙面中心自然下凹成漏斗
    final upperRatio = 1.0 - v;
    final surfaceYUpper = upperBottom - upperH * upperRatio;
    final dipUpper = (2.2 + 8.0 * (1 - upperRatio))
        .clamp(0.0, upperH * upperRatio * 0.7);
    if (upperRatio > 0.001) {
      final surfaceY = surfaceYUpper;
      final dip = dipUpper;
      final sandBody = Path()
        ..moveTo(0, surfaceY)
        ..quadraticBezierTo(cx, surfaceY + dip * 2, size.width, surfaceY)
        ..lineTo(size.width, upperBottom + 1)
        ..lineTo(0, upperBottom + 1)
        ..close();
      canvas.save();
      canvas.clipPath(upper);
      canvas.drawPath(sandBody, Paint()..color = sand.withOpacity(0.88));
      canvas.drawPath(
        Path()
          ..moveTo(0, surfaceY)
          ..quadraticBezierTo(cx, surfaceY + dip * 2, size.width, surfaceY),
        Paint()
          ..color = dark ? sand.withOpacity(0.95) : sand.withOpacity(0.72)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2,
      );
      // 沙面上几粒确定的粗砂，给细腻颗粒感而非平滑色块
      final grain = Paint()..color = dark ? Colors.white.withOpacity(0.18) : Colors.black.withOpacity(0.12);
      for (var i = 0; i < 6; i++) {
        final gx = cx - halfW * 0.62 + halfW * 1.24 * i / 5;
        final gy = surfaceY + dip * (1 - (gx - cx).abs() / halfW) + 3.5 + (i % 3) * 2.2;
        if (gy < upperBottom - 2) canvas.drawCircle(Offset(gx, gy), 0.7, grain);
      }
      canvas.restore();
    }

    // 3. 下腔积沙：按安息角堆成中心微隆的锥形沙丘，堆满时渐平
    final peak = (2.8 + 10.0 * (1 - v)).clamp(0.0, lowerH * v * 0.8);
    final moundBaseY = botY - lowerH * v;
    if (v > 0.001) {
      final dune = Path()
        ..moveTo(0, moundBaseY)
        ..quadraticBezierTo(cx, moundBaseY - peak * 2, size.width, moundBaseY)
        ..lineTo(size.width, botY + 1)
        ..lineTo(0, botY + 1)
        ..close();
      canvas.save();
      canvas.clipPath(lower);
      canvas.drawPath(dune, Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [sand.withOpacity(0.92), sand.withOpacity(0.78)],
        ).createShader(Rect.fromLTRB(0, moundBaseY - peak, size.width, botY)));
      canvas.drawPath(
        Path()
          ..moveTo(0, moundBaseY)
          ..quadraticBezierTo(cx, moundBaseY - peak * 2, size.width, moundBaseY),
        Paint()
          ..color = sand
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
      canvas.restore();
    }

    // 4. 清晰轮廓 + 一侧细刻线（不画粗白反光），两侧三道仪器刻度
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..color = outline
      ..strokeWidth = 1.55
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(upper, edge);
    canvas.drawPath(lower, edge);
    canvas.drawLine(Offset(cx - neck, upperBottom), Offset(cx - neck, lowerTop), edge);
    canvas.drawLine(Offset(cx + neck, upperBottom), Offset(cx + neck, lowerTop), edge);

    final ticks = Paint()
      ..style = PaintingStyle.stroke
      ..color = outline.withOpacity(0.55)
      ..strokeWidth = 0.8
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 3; i++) {
      final ty = topY + upperH * (0.25 + i * 0.2);
      final x = cx + halfW + 0.5;
      canvas.drawLine(Offset(x, ty), Offset(x + (i == 1 ? 3.5 : 2.5), ty), ticks);
      final by = lowerTop + lowerH * (0.25 + i * 0.2);
      canvas.drawLine(Offset(x, by), Offset(x + (i == 1 ? 3.5 : 2.5), by), ticks);
    }
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..color = outline.withOpacity(0.9)
      ..strokeWidth = 1.0;
    canvas.drawLine(
      Offset(cx - neck - 1, upperBottom), Offset(cx + neck + 1, upperBottom), ring);
    canvas.drawLine(
      Offset(cx - neck - 1, lowerTop), Offset(cx + neck + 1, lowerTop), ring);

    // 5. 落沙：重力加速的自然沙柱——细腰处细密、近沙丘处拉长变疏，
    // 不用等距匀速的机械粒子阵列，落点也避免左右对称弹跳。
    if (flowing && v < 0.995) {
      final targetY = (moundBaseY - peak * 0.92).clamp(lowerTop + 3, botY - 2);
      final streamTop = upperBottom + 1.0;
      if (targetY > streamTop) {
        final streamLen = targetY - streamTop;
        final ph = ((phase % 1.0) + 1.0) % 1.0;
        // 上浓下淡的沙线底：让沙柱连续，不出现断层
        canvas.drawLine(
          Offset(cx, streamTop), Offset(cx, targetY),
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [sand.withOpacity(0.46), sand.withOpacity(0.10)],
            ).createShader(Rect.fromLTRB(cx - 1, streamTop, cx + 1, targetY))
            ..strokeWidth = 1.05
            ..strokeCap = StrokeCap.round,
        );
        // 9 粒沙按 t² 加速下落，尺寸、透明度与横向抖动随下落距离自然变化
        const count = 9;
        for (int i = 0; i < count; i++) {
          final u = (ph + i / count) % 1.0;
          final t = u * u;
          final gy = streamTop + streamLen * t;
          final drift = math.sin((i * 2.7 + ph * 6.283) * 1.3) * (0.35 + 0.55 * t);
          final len = 0.9 + 1.7 * t;
          canvas.drawLine(
            Offset(cx + drift, gy - len / 2),
            Offset(cx + drift + drift * 0.15, gy + len / 2),
            Paint()
              ..color = sand.withOpacity(0.52 + 0.42 * t)
              ..strokeWidth = 0.7 + 0.55 * t
              ..strokeCap = StrokeCap.round,
          );
        }
        // 落点微散：随相位轻微起伏的不对称细粒，像落到沙丘上被轻轻弹开
        final ripple = math.sin(ph * 6.283);
        canvas.drawCircle(
          Offset(cx - 1.8 - 0.5 * ripple, targetY + 0.4 - 0.5 * ripple.abs()),
          0.72, Paint()..color = sand.withOpacity(0.72));
        canvas.drawCircle(
          Offset(cx + 1.6 + 0.4 * ripple, targetY + 0.9 - 0.3 * ripple.abs()),
          0.58, Paint()..color = sand.withOpacity(0.55));
        canvas.drawCircle(
          Offset(cx - 3.1, targetY + 1.4),
          0.45, Paint()..color = sand.withOpacity(0.38));
        // 上腔漏斗面上，两粒沙从不同坡线滑向细腰
        for (var k = 0; k < 2; k++) {
          final slide = (ph + k * 0.5) % 1.0;
          final side = k == 0 ? -1.0 : 1.0;
          canvas.drawCircle(
            Offset(cx + side * 8.5 * (1 - slide),
                surfaceYUpper + dipUpper * (1 - slide) * 1.35),
            0.62, Paint()..color = sand.withOpacity(0.62 + 0.2 * slide));
        }
      }
    }

    // 6. 上下托：哑光铜托实色 + 一道车削刻线，替代透明塑料端盖
    final brass = Color.lerp(
      dark ? const Color(0xFFA9743B) : const Color(0xFF8C5C2B),
      sand, 0.32,
    )!;
    for (final y in [0.0, size.height - capH]) {
      final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(capInset, y, size.width - capInset * 2, capH),
        const Radius.circular(2.5),
      );
      canvas.drawRRect(r, Paint()..color = brass);
      canvas.drawRRect(r, Paint()
        ..style = PaintingStyle.stroke
        ..color = dark ? Colors.white.withOpacity(0.18) : Colors.black.withOpacity(0.22)
        ..strokeWidth = 0.9);
      canvas.drawLine(
        Offset(capInset + 5, y + capH / 2),
        Offset(size.width - capInset - 5, y + capH / 2),
        Paint()
          ..color = dark ? Colors.white.withOpacity(0.16) : Colors.black.withOpacity(0.16)
          ..strokeWidth = 0.6,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HourglassPainter old) =>
      old.fill != fill || old.outline != outline || old.sand != sand ||
      old.flowing != flowing || old.dark != dark || old.phase != phase;
}

/// 机械秒表表盘：顶部表冠、60 格刻度、扫秒指针与分钟副盘。
/// 秒表是「顺时针计量经过时间」，与沙漏的「剩余时间漏尽」语义完全不同，
/// 因此秒表模式使用本表盘而不是沙漏。
class _StopwatchPainter extends CustomPainter {
  final int elapsedMs;
  final Color accent;
  final Color outline;
  final bool running;
  final bool dark;

  const _StopwatchPainter({
    required this.elapsedMs,
    required this.accent,
    required this.outline,
    required this.running,
    required this.dark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height * 0.55;
    final r = math.min(cx - 5.0, size.height * 0.36);
    if (r <= 8) return;

    // 顶部表冠与侧键：机械秒表的识别特征，加粗以贴合纸感仪表
    final metal = Paint()
      ..color = outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(cx - 6, cy - r - 9, 12, 8), const Radius.circular(2.5)),
      metal,
    );
    for (var i = -1; i <= 1; i++) {
      canvas.drawLine(
        Offset(cx + i * 3, cy - r - 7.5),
        Offset(cx + i * 3, cy - r - 3),
        Paint()..color = outline.withOpacity(0.55)..strokeWidth = 0.75,
      );
    }
    canvas.drawLine(
      Offset(cx, cy - r - 9), Offset(cx, cy - r - 12), metal);
    canvas.drawLine(
      Offset(cx + r * 0.68, cy - r * 0.70),
      Offset(cx + r * 0.86, cy - r * 0.88),
      metal,
    );

    // 表壳：暖纸实底 + 厚实外圈 + 内侧车削细圈，不用玻璃高光
    canvas.drawCircle(Offset(cx, cy), r, Paint()
      ..color = dark ? const Color(0xFF25262C) : const Color(0xFFFAF6EC));
    canvas.drawCircle(Offset(cx, cy), r, Paint()
      ..style = PaintingStyle.stroke
      ..color = outline
      ..strokeWidth = 2.1);
    canvas.drawCircle(Offset(cx, cy), r - 3.8, Paint()
      ..style = PaintingStyle.stroke
      ..color = outline.withOpacity(0.55)
      ..strokeWidth = 0.85);

    // 扫秒角度：12 点起顺时针，60 秒一圈
    final secFrac = (elapsedMs % 60000) / 60000.0;
    final sweep = -math.pi / 2 + secFrac * (2 * math.pi);

    // 已走过的秒弧：实色轻透明扇带，直观看出本圈进度
    if (secFrac > 0.002) {
      canvas.drawArc(
        Rect.fromCircle(center: Offset(cx, cy), radius: r - 6.5),
        -math.pi / 2, secFrac * (2 * math.pi), false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.6
          ..strokeCap = StrokeCap.round
          ..color = accent.withOpacity(dark ? 0.38 : 0.48),
      );
    }

    // 60 格刻度：每 5 格加长加粗，整刻着主题色，并配 12 枚方位圆点
    for (int i = 0; i < 60; i++) {
      final a = -math.pi / 2 + i * (2 * math.pi) / 60;
      final major = i % 5 == 0;
      final quarter = i % 15 == 0;
      final r0 = r - (quarter ? 12.0 : (major ? 9.5 : 6.0));
      final r1 = r - 4.6;
      canvas.drawLine(
        Offset(cx + math.cos(a) * r0, cy + math.sin(a) * r0),
        Offset(cx + math.cos(a) * r1, cy + math.sin(a) * r1),
        Paint()
          ..color = quarter ? accent : outline.withOpacity(major ? 0.9 : 0.52)
          ..strokeWidth = quarter ? 2.4 : (major ? 1.6 : 0.85)
          ..strokeCap = StrokeCap.round,
      );
      if (major) {
        final dotR = r - 14.5;
        canvas.drawCircle(
          Offset(cx + math.cos(a) * dotR, cy + math.sin(a) * dotR),
          quarter ? 1.7 : 1.15,
          Paint()..color = quarter ? accent : outline.withOpacity(0.65),
        );
      }
    }

    // 扫秒指针 + 尾部配重 + 双层轴心，适当加粗提升可读性
    final hand = Paint()
      ..color = accent
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(cx - math.cos(sweep) * 8, cy - math.sin(sweep) * 8),
      Offset(cx + math.cos(sweep) * (r - 16), cy + math.sin(sweep) * (r - 16)),
      hand,
    );
    canvas.drawCircle(
      Offset(cx - math.cos(sweep) * 8, cy - math.sin(sweep) * 8),
      2.0, Paint()..color = accent.withOpacity(0.72));
    canvas.drawCircle(Offset(cx, cy), 3.6, Paint()..color = outline.withOpacity(0.75));
    canvas.drawCircle(Offset(cx, cy), 2.5, Paint()..color = accent);

    // 分钟副盘：显示累计分钟数（60 分钟一圈），加粗描边与四格刻度
    final subY = cy + r * 0.42;
    final subR = math.max(5.0, r * 0.21);
    canvas.drawCircle(Offset(cx, subY), subR, Paint()
      ..color = dark ? const Color(0xFF202127) : const Color(0xFFF3EEE2));
    canvas.drawCircle(Offset(cx, subY), subR, Paint()
      ..color = outline.withOpacity(0.72)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25);
    for (var k = 0; k < 4; k++) {
      final a = -math.pi / 2 + k * math.pi / 2;
      canvas.drawLine(
        Offset(cx + math.cos(a) * (subR - 3), subY + math.sin(a) * (subR - 3)),
        Offset(cx + math.cos(a) * (subR - 0.8), subY + math.sin(a) * (subR - 0.8)),
        Paint()..color = outline.withOpacity(0.65)..strokeWidth = 0.9,
      );
    }
    final minFrac = (elapsedMs % 3600000) / 3600000.0;
    final ma = -math.pi / 2 + minFrac * (2 * math.pi);
    canvas.drawLine(
      Offset(cx, subY),
      Offset(cx + math.cos(ma) * (subR - 2.0), subY + math.sin(ma) * (subR - 2.0)),
      Paint()
        ..color = running ? accent : outline
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _StopwatchPainter old) =>
      old.elapsedMs != elapsedMs || old.accent != accent ||
      old.outline != outline || old.running != running || old.dark != dark;
}

class ChronoPanel extends StatefulWidget {
  final ToolContext ctx;
  const ChronoPanel({Key? key, required this.ctx}) : super(key: key);
  @override
  State<ChronoPanel> createState() => _ChronoPanelState();
}

class _ChronoPanelState extends State<ChronoPanel> {
  /// 时长设置区是否展开：只由用户主动控制，不随开始 / 暂停上下跳动
  bool _setupExpanded = true;

  ChronoService get svc => ChronoService.instance;
  QPalette get p => widget.ctx.p;

  @override
  void initState() {
    super.initState();
    svc.init();
    svc.revision.addListener(_onChanged);
    // 若从后台恢复时正有倒计时在跑，默认收起设置区，让沙漏表盘成为主角
    _setupExpanded = !svc.countdownRunning;
  }

  @override
  void dispose() {
    // 只解绑视图，不停止计时：退出工具后计时仍在后台继续
    svc.revision.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  /// 当前表盘设定的时 / 分 / 秒，滚轮与表盘共用同一数据源
  Duration _wheelDuration() => Duration(milliseconds: svc.durationMs);

  /// 把滚轮选出的口语标签用于提醒和常用时长（如「20分」「1小时30分」）
  static String durationLabel(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes % 60;
    final s = d.inSeconds % 60;
    final parts = <String>[];
    if (h > 0) parts.add('$h小时');
    if (m > 0) parts.add('$m分');
    if (s > 0) parts.add('$s秒');
    return parts.isEmpty ? '1秒' : parts.join('');
  }

  void _applyWheel(Duration d) {
    // 滚动即生效，表盘实时预览；0 秒不作为有效倒计时，相同值不重复写盘
    if (d.inSeconds <= 0 || d.inMilliseconds == svc.durationMs) return;
    svc.setDuration(d.inMilliseconds, durationLabel(d));
  }

  void _confirmWheel() {
    final d = _wheelDuration();
    if (d.inSeconds <= 0) {
      widget.ctx.onToast('时长至少 1 秒，请滚动选择');
      return;
    }
    _haptic();
    widget.ctx.onToast('已设为 ${formatCountdownClock(d)}，点「开始」计时');
  }

  void _saveFavorite() {
    final d = _wheelDuration();
    if (d.inSeconds <= 0) {
      widget.ctx.onToast('请先滚动选择一个时长');
      return;
    }
    if (svc.favorites.length >= 8) {
      widget.ctx.onToast('常用时长最多 8 个');
      return;
    }
    final label = durationLabel(d);
    if (svc.favorites.contains(label)) {
      widget.ctx.onToast('已在常用时长里');
      return;
    }
    svc.addFavorite(label);
    _haptic();
    widget.ctx.onToast('已存为常用：$label');
  }

  void _useFavorite(String name) {
    final d = parseFriendlyDuration(name);
    if (d == null) {
      widget.ctx.onToast('这个常用时长无法识别');
      return;
    }
    _haptic();
    svc.setDuration(d.inMilliseconds, name);
  }

  /// 轻量触感反馈，让开始 / 暂停 / 设定 / 计次有明确的物理确认感
  void _haptic() {
    try {
      HapticFeedback.selectionClick();
    } catch (_) {}
  }

  void _toggleCountdown() {
    _haptic();
    svc.toggleCountdown();
  }

  void _toggleStopwatch() {
    _haptic();
    svc.toggleStopwatch();
  }

  void _lap() {
    if (!svc.stopwatchRunning && svc.swElapsedMs == 0) {
      widget.ctx.onToast('请先开始计时');
      return;
    }
    _haptic();
    svc.lap();
  }

  @override
  Widget build(BuildContext context) {
    final cd = svc.mode == 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _modeBar(),
      const SizedBox(height: 16),
      // 表盘 → 主操作 → 提醒/设置 → 选项，主按钮位置不再随计时状态乱跳
      _dial(),
      _primaryActions(),
      if (cd && !svc.finishHandled) ...[
        const SizedBox(height: 4),
        _finishCard(),
      ],
      if (cd && !svc.countdownRunning) ...[
        const SizedBox(height: 14),
        if (!_setupExpanded)
          Align(
            alignment: Alignment.centerRight,
            child: QPressable(
              p: p,
              borderRadius: BorderRadius.circular(999),
              onTap: () => setState(() => _setupExpanded = true),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  QIcon('pencil', size: 14, color: p.accent, strokeWidth: 2),
                  const SizedBox(width: 5),
                  Text('更换时长', style: QType.sub.copyWith(color: p.accent)),
                ]),
              ),
            ),
          ),
        if (_setupExpanded) _countdownSetup(),
      ],
      const SizedBox(height: 16),
      _optionsCard(),
      if (!cd && svc.laps.isNotEmpty) ...[
        const SizedBox(height: 18),
        _lapList(),
      ],
    ]);
  }

  Widget _modeBar() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        _modeTab(0, 'hourglass', '倒计时', const ValueKey('chrono-mode-countdown'),
          badge: svc.mode == 0 && svc.countdownRunning),
        const SizedBox(width: 24),
        _modeTab(1, 'stopwatch', '秒表', const ValueKey('chrono-mode-stopwatch'),
          badge: svc.mode == 1 && svc.stopwatchRunning),
      ]),
      const SizedBox(height: 8),
      QInkDivider(p),
    ]);
  }

  Widget _modeTab(int mode, String icon, String text, Key key, {required bool badge}) {
    final active = svc.mode == mode;
    return QPressable(
      key: key,
      p: p,
      onTap: () {
        _haptic();
        svc.switchMode(mode);
      },
      borderRadius: BorderRadius.circular(6),
      child: Semantics(
        selected: active,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(2, 4, 2, 4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(mainAxisSize: MainAxisSize.min, children: [
              QIcon(icon, size: 15,
                color: active ? p.accent : p.label3, strokeWidth: active ? 2.2 : 1.8),
              const SizedBox(width: 6),
              Text(text, style: QType.headline.copyWith(
                color: active ? p.accent : p.label2,
                fontSize: 16, fontWeight: active ? FontWeight.w700 : FontWeight.w500)),
              if (badge) ...[
                const SizedBox(width: 6),
                Container(width: 6, height: 6, decoration: BoxDecoration(
                  color: active ? p.accent : p.accentLine, shape: BoxShape.circle)),
              ],
            ]),
            const SizedBox(height: 5),
            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: active ? 30 : 0, height: 2, color: p.accent,
            ),
          ]),
        ),
      ),
    );
  }

  Widget _dial() {
    final cd = svc.mode == 0;
    final remainingRatio = cd && svc.durationMs > 0
        ? (svc.remainingMs / svc.durationMs).clamp(0.0, 1.0)
        : 0.0;
    // 倒计时：上腔剩沙 = remainingRatio，下腔积沙 = 1 - remainingRatio；
    // 秒表：下腔积沙按 1 小时一轮平缓增长，不会每 60 秒猛地归零。
    final fill = cd ? 1.0 - remainingRatio : ((svc.swElapsedMs % 3600000) / 3600000.0);
    // 紧急阈值按绝对剩余时间，长时倒计时不会提前几小时变红
    final urgent = cd && !svc.finished && svc.countdownRunning && svc.remainingMs <= 60000;
    final sandColor = cd && svc.finished ? p.destructive : (urgent ? p.destructive : p.accent);
    final flowing = cd ? svc.countdownRunning : svc.stopwatchRunning;
    final main = cd
        ? formatCountdownClock(Duration(milliseconds: svc.remainingMs))
        : formatStopwatchClock(Duration(milliseconds: svc.swElapsedMs));
    final status = cd
        ? (svc.finished ? '时间到' : (svc.countdownRunning ? '倒计时中' : (svc.remainingMs < svc.durationMs ? '已暂停' : '待开始')))
        : (svc.stopwatchRunning ? '计时中' : (svc.swElapsedMs > 0 ? '已暂停' : '待开始'));
    final caption = cd
        ? (svc.finished
            ? '${svc.label} · 请在下方处理提醒'
            : (svc.countdownRunning ? '已设定 ${svc.label}' : '已设定 ${svc.label} · 点「开始」启动'))
        : (svc.laps.isEmpty
            ? (svc.stopwatchRunning ? '正在记录用时' : '点「开始」开始计时')
            : '已记录 ${svc.laps.length} 次计次');
    final clockSize = main.length > 9 ? 23.0 : (main.length > 7 ? 28.0 : (main.length > 5 ? 32.0 : 38.0));
    final pct = (fill.clamp(0.0, 1.0) * 100).round();
    String? lapInfo;
    if (!cd && svc.laps.isNotEmpty) {
      final gaps = <int>[
        for (var i = 0; i < svc.laps.length; i++)
          svc.laps[i] - (i + 1 < svc.laps.length ? svc.laps[i + 1] : 0),
      ];
      final fastest = gaps.reduce((a, b) => a < b ? a : b);
      final avg = gaps.reduce((a, b) => a + b) ~/ gaps.length;
      lapInfo = '最快 +${formatStopwatchClock(Duration(milliseconds: fastest))}'
          ' · 平均 +${formatStopwatchClock(Duration(milliseconds: avg))} · 按「计次」记圈';
    }
    final info = cd
        ? (svc.finished
            ? '已漏 100% · 请在下方处理提醒'
            : (svc.countdownRunning
                ? '预计 ${_clockEndLabel()} 结束 · 已漏 $pct%'
                : '设定 ${svc.label} · 已漏 $pct%'))
        : (lapInfo ?? '累计已过 ${formatStopwatchClock(Duration(milliseconds: svc.swElapsedMs))} · 按「计次」记圈');

    return QPaperCard(
      key: const ValueKey('chrono-dial'),
      p: p,
      stripe: sandColor.withOpacity(0.85),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          SizedBox(
            width: 88,
            height: 106,
            child: RepaintBoundary(
              child: CustomPaint(
                painter: cd
                    ? _HourglassPainter(
                        fill: fill,
                        outline: p.hairlineStrong,
                        sand: sandColor,
                        flowing: flowing,
                        dark: p.dark,
                        // 计时刷新约每 33ms 一次，相位随时间推进即形成连续落沙
                        phase: (DateTime.now().millisecondsSinceEpoch % 900) / 900.0,
                      )
                    : _StopwatchPainter(
                        elapsedMs: svc.swElapsedMs,
                        accent: p.accent,
                        outline: p.hairlineStrong,
                        running: svc.stopwatchRunning,
                        dark: p.dark,
                      ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(cd ? '01 / 沙漏' : '02 / 秒表',
                style: QType.tab.copyWith(
                  color: p.label3, fontSize: 10,
                  fontWeight: FontWeight.w700, letterSpacing: 1.1)),
              const SizedBox(height: 7),
              Text(main, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: QType.mono.copyWith(
                  color: cd && svc.finished ? p.destructive : p.label,
                  fontSize: clockSize, height: 1.04, fontWeight: FontWeight.w700)),
              const SizedBox(height: 4),
              Row(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 6, height: 6,
                  decoration: BoxDecoration(
                    color: flowing ? sandColor : p.label3, shape: BoxShape.circle),
                ),
                const SizedBox(width: 6),
                Text(status, style: QType.subBold.copyWith(
                  color: cd && svc.finished ? p.destructive : (flowing ? sandColor : p.label2),
                  fontSize: 12, fontWeight: FontWeight.w700)),
              ]),
              const SizedBox(height: 7),
              Text(info, maxLines: 2,
                style: QType.sub.copyWith(color: p.label2, fontSize: 11.5, height: 1.35)),
              const SizedBox(height: 3),
              Text(caption, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: QType.sub.copyWith(color: p.label3, fontSize: 11)),
              const SizedBox(height: 8),
              _progressTicks(fill, sandColor),
            ],
          )),
        ]),
      ),
    );
  }

  String _clockEndLabel() {
    final now = DateTime.now();
    final end = now.add(Duration(milliseconds: svc.remainingMs));
    final day = end.day != now.day ? '明日 ' : '';
    return '$day${end.hour.toString().padLeft(2, '0')}:${end.minute.toString().padLeft(2, '0')}';
  }

  /// 纸页底部的短刻尺：随沙量点亮，作为沙漏的签名装饰，不额外加一层卡片。
  Widget _progressTicks(double fill, Color active) {
    final lit = fill <= 0 ? 0 : (fill.clamp(0.0, 1.0) * 7).ceil().clamp(1, 7);
    return Row(children: [
      for (var i = 0; i < 7; i++) ...[
        Container(
          width: i == lit - 1 ? 14 : 4,
          height: 2,
          color: i < lit
              ? active
              : (p.dark ? Colors.white.withOpacity(0.14) : Colors.black.withOpacity(0.12)),
        ),
        if (i < 6) const SizedBox(width: 4),
      ],
    ]);
  }

  /// 稳定的主操作区：无论设置区展开或收起，开始 / 暂停始终就在表盘正下方
  Widget _primaryActions() {
    final cd = svc.mode == 0;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(0, 12, 0, 4),
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 8,
          children: cd
              ? [
                  QButton(svc.countdownRunning ? 'bolt' : 'hourglass',
                    svc.countdownRunning ? '暂停' : (svc.finished ? '重新开始' : '开始'),
                    p: p, solid: true, minWidth: 112, onTap: _toggleCountdown),
                  QButton('arrowClockwise', '复位', p: p, minWidth: 88, onTap: () {
                    svc.resetCurrent();
                    setState(() => _setupExpanded = true);
                  }),
                ]
              : [
                  QButton(svc.stopwatchRunning ? 'bolt' : 'stopwatch',
                    svc.stopwatchRunning ? '暂停' : '开始',
                    p: p, solid: true, minWidth: 112, onTap: _toggleStopwatch),
                  QButton('clock', '计次', p: p, minWidth: 88, onTap: _lap),
                  QButton('arrowClockwise', '复位', p: p, minWidth: 88, onTap: svc.resetCurrent),
                ],
        ),
      ),
      if (cd && (svc.countdownRunning || svc.finished) && svc.finishHandled) ...[
        const SizedBox(height: 6),
        _adjustRow(),
      ],
    ]);
  }

  /// 时间到之后的持续提醒卡片：不处理就一直在，不会一闪而过
  Widget _finishCard() {
    return QPaperCard(p: p, stripe: p.destructive, child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          QIcon('bell', size: 15, color: p.destructive, strokeWidth: 2.1),
          const SizedBox(width: 7),
          Text('时间到了 · ${svc.label}',
            style: QType.headline.copyWith(color: p.destructive, fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          QChipButton('plus', '+5 分', p: p, onTap: () => svc.snooze(5)),
          QChipButton('arrowClockwise', '再来一次', p: p, onTap: () {
            _haptic();
            svc.restartCountdown();
          }),
          QChipButton('checkmark', '知道了', p: p, onTap: svc.acknowledgeFinish),
        ]),
      ]),
    ));
  }

  /// 运行中快捷加减，不用停表重设
  Widget _adjustRow() {
    return Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
      QButton('minus', '-1 分', p: p, minWidth: 0, onTap: () => svc.adjustCountdown(-60000)),
      QButton('plus', '+1 分', p: p, minWidth: 0, onTap: () => svc.adjustCountdown(60000)),
      QButton('plus', '+5 分', p: p, minWidth: 0, onTap: () => svc.adjustCountdown(300000)),
    ]);
  }

  Widget _countdownSetup() {
    final d = _wheelDuration();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      FieldLabel('hourglass', '滚动选择时长', p: p, first: true),
      QPaperCard(p: p, child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
        child: QDurationWheel(
          hours: d.inHours.clamp(0, QDurationWheel.maxHours),
          minutes: d.inMinutes % 60,
          seconds: d.inSeconds % 60,
          p: p,
          onChanged: _applyWheel,
        ),
      )),
      const SizedBox(height: 10),
      Row(children: [
        QButton('checkmark', '设定', p: p, solid: true, minWidth: 88, onTap: _confirmWheel),
        const Spacer(),
        QPressable(
          p: p, borderRadius: BorderRadius.circular(999),
          onTap: _saveFavorite,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              QIcon('star', size: 13, color: p.accent, strokeWidth: 2),
              const SizedBox(width: 4),
              Text('存为常用', style: QType.sub.copyWith(color: p.accent, fontSize: 12)),
            ]),
          ),
        ),
      ]),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final preset in _presets)
          _durationChip(preset.label,
            svc.durationMs == preset.duration.inMilliseconds && svc.label == preset.label,
            () {
              _haptic();
              svc.setDuration(preset.duration.inMilliseconds, preset.label);
            }),
        for (final fav in svc.favorites) ...[
          _durationChip(fav,
            svc.durationMs == parseFriendlyDuration(fav)?.inMilliseconds && svc.label == fav,
            () => _useFavorite(fav)),
          Tooltip(message: '移除常用：$fav',
            child: QPressable(
              p: p, borderRadius: BorderRadius.circular(999),
              onTap: () {
                svc.removeFavorite(fav);
                widget.ctx.onToast('已移除常用：$fav');
              },
              child: SizedBox(width: 36, height: 40,
                child: Center(child: QIcon('xmark', size: 13, color: p.label3, strokeWidth: 2))),
            ),
          ),
        ],
      ]),
    ]);
  }

  /// 预设 / 常用时长的纸感选项：当前生效项用强调色填充，点选即切换
  Widget _durationChip(String label, bool selected, VoidCallback onTap) {
    return QPressable(
      p: p, borderRadius: BorderRadius.circular(999), onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? p.accentFill : p.field,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: selected ? p.accentFill : p.hairline, width: selected ? 0 : 0.6),
        ),
        // 不在 Wrap 子项里用 Container.alignment：有界约束下会撑满整行宽度
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(label, style: QType.sub.copyWith(
            color: selected ? p.accentOnFill : p.label,
            fontSize: 12.5, fontWeight: selected ? FontWeight.w700 : FontWeight.w500)),
        ]),
      ),
    );
  }

  Widget _optionsCard() {
    return QPaperCard(p: p, child: Column(children: [
      SettingSwitchRow('sun', '计时期间屏幕常亮',
        value: svc.keepScreenOn, p: p, onChanged: svc.setKeepScreenOn),
      if (svc.mode == 0) ...[
        RowDivider(p),
        SettingSwitchRow('bell', '结束提醒通知',
          value: svc.notifyOnFinish, p: p, onChanged: (on) {
            svc.setNotifyOnFinish(on);
            if (on) ChronoBridge.requestNotificationPermission();
          }),
      ],
    ]));
  }

  Future<void> _copyLaps(List<int> gaps) async {
    final lines = <String>['计时与秒表 · 秒表计次（共 ${svc.laps.length} 次）'];
    for (var i = 0; i < svc.laps.length; i++) {
      lines.add('第 ${svc.laps.length - i} 次：+${formatStopwatchClock(Duration(milliseconds: gaps[i]))}'
          ' / 累计 ${formatStopwatchClock(Duration(milliseconds: svc.laps[i]))}');
    }
    await Clipboard.setData(ClipboardData(text: lines.join('\n')));
    _haptic();
    widget.ctx.onToast('已复制 ${svc.laps.length} 次计次成绩');
  }

  Widget _lapList() {
    final gaps = <int>[];
    for (var i = 0; i < svc.laps.length; i++) {
      gaps.add(svc.laps[i] - (i + 1 < svc.laps.length ? svc.laps[i + 1] : 0));
    }
    final fastest = gaps.isEmpty ? 0 : gaps.reduce((a, b) => a < b ? a : b);
    final slowest = gaps.isEmpty ? 0 : gaps.reduce((a, b) => a > b ? a : b);
    final avg = gaps.isEmpty ? 0 : gaps.reduce((a, b) => a + b) ~/ gaps.length;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (gaps.length > 1) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
          child: Text('共 ${svc.laps.length} 次 · 最快 +${formatStopwatchClock(Duration(milliseconds: fastest))}'
              ' · 平均 +${formatStopwatchClock(Duration(milliseconds: avg))}'
              ' · 最慢 +${formatStopwatchClock(Duration(milliseconds: slowest))}',
            style: QType.sub.copyWith(color: p.label3, fontSize: 11.5)),
        ),
      ],
      Row(children: [
        Expanded(child: FieldLabel('clock', '计次记录（含每圈间隔）', p: p)),
        QPressable(
          p: p, borderRadius: BorderRadius.circular(999),
          onTap: () => _copyLaps(gaps),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              QIcon('share', size: 13, color: p.accent, strokeWidth: 2),
              const SizedBox(width: 4),
              Text('复制成绩', style: QType.sub.copyWith(color: p.accent, fontSize: 12)),
            ]),
          ),
        ),
      ]),
      QPaperCard(p: p, child: Column(children: [
        for (var i = 0; i < svc.laps.length; i++) ...[
          if (i > 0) RowDivider(p),
          Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(children: [
              Text('第 ${svc.laps.length - i} 次',
                style: QType.body.copyWith(color: p.label2, fontSize: 13.5, fontWeight: FontWeight.w600)),
              if (gaps.length > 1 && gaps[i] == fastest) ...[
                const SizedBox(width: 5),
                Text('最快', style: QType.subBold.copyWith(color: p.accent, fontSize: 10.5)),
              ],
              const Spacer(),
              Text('+${formatStopwatchClock(Duration(milliseconds: gaps[i]))}',
                style: QType.body.copyWith(color: p.accent, fontFamily: 'monospace', fontSize: 12.5, fontWeight: FontWeight.w600)),
              const SizedBox(width: 8),
              Text(formatStopwatchClock(Duration(milliseconds: svc.laps[i])),
                style: QType.body.copyWith(color: p.label, fontFamily: 'monospace', fontSize: 14, fontWeight: FontWeight.w700)),
            ]),
          ),
        ],
      ])),
    ]);
  }
}

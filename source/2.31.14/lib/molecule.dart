import 'dart:math' as math;
import 'dart:ui' show PathMetric;
import 'package:flutter/material.dart';
import 'motion.dart';
import 'theme.dart';

/// 冲浪主徽标：从左到右一笔画成的水分子（H₂O）。
///
/// 一条连续 Path 依次描出：左氢外侧半圆 → 左化学键 → 氧原子下侧大弧 →
/// 右化学键 → 右氢外侧半圆。键角 104.5°，线与圆严格相切衔接，无自交、不叠加底稿，
/// 细线描边，绝不会糊成实心团。
/// 遵循全局「减少动态效果」：开启后显示完整静态水分子。
class QWaterMolecule extends StatefulWidget {
  final double size;
  final QPalette p;
  /// 离开冲浪页时停止动画，避免常驻挂载空转耗电与掉帧。
  final bool active;
  const QWaterMolecule({
    Key? key,
    this.size = 84,
    required this.p,
    this.active = true,
  }) : super(key: key);

  @override
  State<QWaterMolecule> createState() => _QWaterMoleculeState();
}

class _QWaterMoleculeState extends State<QWaterMolecule>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  final ValueNotifier<double> _tick = ValueNotifier<double>(0);
  int _step = 0;
  static const int _fps = 24;
  static const int _durationMs = 2000;
  static const int _steps = _durationMs ~/ 1000 * _fps; // 48 帧，约 24fps

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: _durationMs));
    _c.addListener(() {
      final next = (_c.value * _steps).floor() % _steps;
      if (next != _step) {
        _step = next;
        _tick.value = next / _steps;
      }
    });
    if (widget.active && !QMotion.reduce.value) _c.repeat();
  }

  @override
  void didUpdateWidget(covariant QWaterMolecule old) {
    super.didUpdateWidget(old);
    final shouldRun = widget.active && !QMotion.reduce.value;
    if (shouldRun && !_c.isAnimating) {
      _c.repeat();
    } else if (!shouldRun && _c.isAnimating) {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    _tick.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = QMotion.reduce.value;
    final active = widget.active;
    return ValueListenableBuilder<double>(
      valueListenable: _tick,
      builder: (context, tick, _) {
        final t = (active && !reduced) ? tick : 0.0;
        final dx = math.sin(2 * math.pi * t) * 1.4;
        final dy = math.cos(2 * math.pi * t) * 1.0;
        final rot = math.sin(2 * math.pi * t) * 0.035;
        // 0~0.5 从左到右一笔描出（约 1 秒），之后保持完整并轻浮动，不淡出、不拆段
        final draw = (active && !reduced) ? (t / 0.5).clamp(0.0, 1.0) : 1.0;
        return Transform.translate(
          offset: Offset(dx, dy),
          child: Transform.rotate(
            angle: rot,
            child: CustomPaint(
              size: Size.square(widget.size),
              painter: QWaterMoleculePainter(p: widget.p, draw: draw),
            ),
          ),
        );
      },
    );
  }
}

class QWaterMoleculePainter extends CustomPainter {
  final QPalette p;
  final double draw;
  const QWaterMoleculePainter({required this.p, required this.draw});

  static final Path _cachedPath = _buildMoleculePath();
  static final Map<Path, List<PathMetric>> _metricsCache = <Path, List<PathMetric>>{};
  static final Map<Path, double> _lengthCache = <Path, double>{};

  /// 48×48 坐标系中的单条连续水分子路径（只构造一次，动画帧直接复用）。
  static Path moleculePath() => _cachedPath;

  static Path _buildMoleculePath() {
    const o = Offset(24, 29);
    const rO = 8.0;
    const rH = 4.5;
    const bond = 17.0;
    final half = 104.5 * math.pi / 360.0;
    final dirL = -math.pi / 2 - half;
    final dirR = -math.pi / 2 + half;
    final h1 = o + Offset(math.cos(dirL), math.sin(dirL)) * bond;
    final h2 = o + Offset(math.cos(dirR), math.sin(dirR)) * bond;

    // 从两个氢指向氧的角度
    final a1 = math.atan2(o.dy - h1.dy, o.dx - h1.dx);
    final a2 = math.atan2(o.dy - h2.dy, o.dx - h2.dx);
    // 氧原子上两个化学键接点（从氧指向氢）
    final q1 = a1 + math.pi;
    final q2 = a2 + math.pi;

    final path = Path();
    // 显式采样圆弧：避开 Flutter arcTo 在起止角度跨象限时的方向歧义。
    // 三个圆各自完整、两条化学键从圆的接点直连，绝不穿线或自交。
    void arc(Offset center, double radius, double from, double to) {
      const segments = 48;
      for (int i = 1; i <= segments; i++) {
        final a = from + (to - from) * i / segments;
        path.lineTo(center.dx + radius * math.cos(a), center.dy + radius * math.sin(a));
      }
    }

    // 起点：左氢朝向氧的接点
    path.moveTo(h1.dx + rH * math.cos(a1), h1.dy + rH * math.sin(a1));
    // 1. 完整画出左氢圆，回到接点
    arc(h1, rH, a1, a1 + 2 * math.pi);
    // 2. 左化学键：左氢接点 → 氧的左上接点
    path.lineTo(o.dx + rO * math.cos(q1), o.dy + rO * math.sin(q1));
    // 3. 完整画出氧原子圆，并继续走到右上接点（不穿线）
    arc(o, rO, q1, q2 + 2 * math.pi);
    // 4. 右化学键：氧的右上接点 → 右氢接点
    path.lineTo(h2.dx + rH * math.cos(a2), h2.dy + rH * math.sin(a2));
    // 5. 完整画出右氢圆，收笔
    arc(h2, rH, a2, a2 + 2 * math.pi);
    return path;
  }

  static double drawPartial(Canvas canvas, Path path, double progress, Paint paint) {
    final metrics = _metricsCache.putIfAbsent(path, () => path.computeMetrics().toList());
    final total = _lengthCache.putIfAbsent(
      path, () => metrics.fold<double>(0.0, (s, m) => s + m.length),
    );
    final target = total * progress.clamp(0.0, 1.0);
    var drawn = 0.0;
    for (final m in metrics) {
      if (drawn >= target) break;
      final take = (target - drawn).clamp(0.0, m.length);
      if (take > 0.01) canvas.drawPath(m.extractPath(0, take), paint);
      drawn += m.length;
    }
    return drawn;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 48.0;
    final path = moleculePath();
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0 * scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = p.accent;
    canvas.save();
    canvas.scale(scale);
    drawPartial(canvas, path, draw, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant QWaterMoleculePainter old) =>
      old.p != p || old.draw != draw;
}

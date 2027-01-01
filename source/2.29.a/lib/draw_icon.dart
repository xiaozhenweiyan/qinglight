import 'package:flutter/material.dart';
import 'icons.dart';

/// 从 0 开始沿 SVG 路径逐段描边绘制的图标，用于导航栏选中态。
class QDrawIcon extends StatelessWidget {
  final String name;
  final double size;
  final Color color;
  final double strokeWidth;
  final double progress;
  const QDrawIcon(this.name, {
    Key? key, required this.size, required this.color,
    this.strokeWidth = 2.1, required this.progress,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size(size, size),
      painter: _DrawIconPainter(iconPath(name), color, strokeWidth, size / 24.0, progress),
    );
  }
}

class _DrawIconPainter extends CustomPainter {
  final Path path;
  final Color color;
  final double strokeWidth;
  final double scale;
  final double progress;
  _DrawIconPainter(this.path, this.color, this.strokeWidth, this.scale, this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth * scale
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.save();
    canvas.scale(scale);
    final total = path.computeMetrics().fold<double>(0.0, (s, m) => s + m.length);
    var drawn = 0.0;
    final target = total * progress.clamp(0.0, 1.0);
    for (final m in path.computeMetrics()) {
      if (drawn >= target) break;
      final take = (target - drawn).clamp(0.0, m.length);
      if (take > 0.01) canvas.drawPath(m.extractPath(0, take), paint);
      drawn += m.length;
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DrawIconPainter old) =>
      old.path != path || old.color != color || old.strokeWidth != strokeWidth ||
      old.scale != scale || old.progress != progress;
}

import 'package:flutter/material.dart';
import 'icons.dart';
import 'theme.dart';

/// 静态夜空山景背景（设计稿氛围层）。
///
/// 与已删除的「3D 网格波浪」完全不同：这是一张纯静态的风景绘制，
/// 不订阅流光时钟、不逐帧重绘、没有网格线也没有按钮高光。
/// 仅在深色外观下叠在纯色背景之上；浅色外观保持纯净纯色，保证文字对比度。
class QNightscapePainter extends CustomPainter {
  final Color accent;

  const QNightscapePainter({this.accent = const Color(0xFFFF9F4A)});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    if (w <= 0 || h <= 0) return;
    final rect = Offset.zero & size;

    // 1. 夜空底色：顶部深蓝黑 → 山脊暖棕 → 中段深炭 → 底部再回暖
    canvas.drawRect(rect, Paint()..shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: const [
        Color(0xFF070912),
        Color(0xFF0C0F19),
        Color(0xFF171620),
        Color(0xFF2A1F1D),
        Color(0xFF141216),
        Color(0xFF101013),
        Color(0xFF221A18),
        Color(0xFF0D0D10),
      ],
      stops: const [0.0, 0.14, 0.22, 0.28, 0.40, 0.68, 0.84, 1.0],
    ).createShader(rect));

    // 2. 晚霞：山脊背后柔和的暖橙晕光
    final glow = Paint()..shader = RadialGradient(
      center: const Alignment(0.72, 0.26),
      radius: 0.62,
      colors: [
        accent.withOpacity(0.24),
        accent.withOpacity(0.10),
        Colors.transparent,
      ],
      stops: const [0.0, 0.42, 1.0],
    ).createShader(rect);
    canvas.drawRect(rect, glow);

    // 3. 细星点（固定坐标，不闪烁）
    final starPaint = Paint()..style = PaintingStyle.fill;
    for (int i = 0; i < _stars.length; i++) {
      final s = _stars[i];
      final alpha = (i % 4 == 0) ? 0.60 : (i % 3 == 0 ? 0.36 : 0.22);
      starPaint.color = Colors.white.withOpacity(alpha);
      canvas.drawCircle(
        Offset(s.dx * w, s.dy * h),
        (i % 7 == 0) ? 1.05 : 0.65,
        starPaint,
      );
    }

    // 4. 流星：右上斜向左下的细长渐隐尾迹
    final meteorStart = Offset(w * 0.94, h * 0.045);
    final meteorEnd = Offset(w * 0.62, h * 0.135);
    final meteorPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.35
      ..shader = LinearGradient(
        begin: Alignment(1, 0), end: Alignment(0, 0),
        colors: [
          Colors.white.withOpacity(0.82),
          accent.withOpacity(0.45),
          Colors.transparent,
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(Rect.fromPoints(meteorStart, meteorEnd));
    canvas.drawLine(meteorStart, meteorEnd, meteorPaint);

    // 5. 云霞条带：细而柔的暖色薄云
    _cloudBand(canvas, w, h, 0.215, 0.62, 1.00, 0.12);
    _cloudBand(canvas, w, h, 0.245, 0.05, 0.42, 0.09);
    _cloudBand(canvas, w, h, 0.805, 0.55, 1.00, 0.14);
    _cloudBand(canvas, w, h, 0.830, 0.02, 0.40, 0.10);

    // 6. 上部远山三层剪影 + 山脊暖光
    _ridge(canvas, w, h, _farRidge, 0.205, 0.315, const Color(0xFF2E272B), accent.withOpacity(0.20), 0.8);
    _ridge(canvas, w, h, _midRidge, 0.235, 0.345, const Color(0xFF1B191D), accent.withOpacity(0.12), 0.7);
    _ridge(canvas, w, h, _nearRidge, 0.268, 0.370, const Color(0xFF0F1013), Colors.transparent, 0);

    // 7. 底部山景与树影：页面向下滚动时从底部透出山峦层次
    _ridge(canvas, w, h, _bottomFar, 0.785, 0.910, const Color(0xFF342724), accent.withOpacity(0.16), 0.7);
    _ridge(canvas, w, h, _bottomNear, 0.835, 0.945, const Color(0xFF141416), Colors.transparent, 0);
    _pine(canvas, w * 0.92, h * 0.895, h * 0.085, const Color(0xFF0A0B0D));
    _pine(canvas, w * 0.86, h * 0.900, h * 0.058, const Color(0xFF0D0E10));
    _pine(canvas, w * 0.04, h * 0.890, h * 0.055, const Color(0xFF0C0D0F));
  }

  void _cloudBand(Canvas canvas, double w, double h, double yRatio,
      double x0, double x1, double alpha) {
    final x = w * x0, end = w * x1, y = h * yRatio;
    final r = Rect.fromLTRB(x, y - h * 0.012, end, y + h * 0.012);
    canvas.drawRect(r, Paint()..shader = LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: [
        Colors.transparent,
        accent.withOpacity(alpha * 0.55),
        accent.withOpacity(alpha),
        Colors.transparent,
      ],
      stops: const [0.0, 0.28, 0.68, 1.0],
    ).createShader(r));
  }

  void _ridge(Canvas canvas, double w, double h, List<double> profile,
      double topY, double bottomY, Color fill, Color rim, double rimWidth) {
    final path = Path();
    final n = profile.length - 1;
    path.moveTo(0, h * (topY + profile[0] * (bottomY - topY)));
    for (int i = 1; i <= n; i++) {
      final x = w * i / n;
      final y = h * (topY + profile[i] * (bottomY - topY));
      path.lineTo(x, y);
    }
    final base = h * (bottomY + 0.18);
    path.lineTo(w, base);
    path.lineTo(0, base);
    path.close();
    canvas.drawPath(path, Paint()..color = fill);
    if (rimWidth > 0) {
      final top = Path();
      top.moveTo(0, h * (topY + profile[0] * (bottomY - topY)));
      for (int i = 1; i <= n; i++) {
        top.lineTo(w * i / n, h * (topY + profile[i] * (bottomY - topY)));
      }
      canvas.drawPath(top, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = rimWidth
        ..color = rim);
    }
  }

  void _pine(Canvas canvas, double x, double baseY, double height, Color color) {
    final paint = Paint()..color = color..style = PaintingStyle.fill;
    canvas.drawRect(Rect.fromLTWH(x - height * 0.025, baseY - height * 0.22, height * 0.05, height * 0.22), paint);
    for (int i = 0; i < 4; i++) {
      final top = baseY - height * (1.0 - i * 0.19);
      final bottom = baseY - height * (0.55 - i * 0.14);
      final half = height * (0.16 + i * 0.055);
      final p = Path()
        ..moveTo(x, top)
        ..lineTo(x - half, bottom)
        ..lineTo(x + half, bottom)
        ..close();
      canvas.drawPath(p, paint);
    }
  }

  @override
  bool shouldRepaint(covariant QNightscapePainter old) => old.accent != accent;

  static const List<Offset> _stars = [
    Offset(0.08, 0.05), Offset(0.17, 0.11), Offset(0.24, 0.04), Offset(0.31, 0.14),
    Offset(0.38, 0.07), Offset(0.44, 0.17), Offset(0.51, 0.05), Offset(0.56, 0.12),
    Offset(0.63, 0.03), Offset(0.71, 0.10), Offset(0.76, 0.06), Offset(0.83, 0.16),
    Offset(0.90, 0.09), Offset(0.96, 0.14), Offset(0.12, 0.18), Offset(0.29, 0.20),
    Offset(0.47, 0.21), Offset(0.67, 0.19), Offset(0.87, 0.21), Offset(0.05, 0.13),
    Offset(0.34, 0.10), Offset(0.59, 0.16), Offset(0.79, 0.04), Offset(0.93, 0.22),
  ];

  static const List<double> _farRidge = [
    0.34, 0.30, 0.36, 0.26, 0.42, 0.56, 0.48, 0.62, 0.52, 0.66,
    0.58, 0.72, 0.60, 0.48, 0.54, 0.40, 0.50, 0.36, 0.46, 0.32, 0.38,
  ];
  static const List<double> _midRidge = [
    0.42, 0.50, 0.44, 0.56, 0.48, 0.62, 0.54, 0.70, 0.58, 0.74,
    0.64, 0.76, 0.68, 0.56, 0.62, 0.50, 0.58, 0.46, 0.52, 0.40, 0.44,
  ];
  static const List<double> _nearRidge = [
    0.58, 0.62, 0.56, 0.66, 0.60, 0.72, 0.66, 0.78, 0.70, 0.82,
    0.74, 0.84, 0.78, 0.68, 0.72, 0.62, 0.68, 0.58, 0.64, 0.54, 0.58,
  ];
  static const List<double> _bottomFar = [
    0.76, 0.70, 0.74, 0.62, 0.68, 0.54, 0.44, 0.32, 0.26, 0.38,
    0.44, 0.36, 0.50, 0.46, 0.58, 0.50, 0.60, 0.54, 0.66, 0.58, 0.64,
  ];
  static const List<double> _bottomNear = [
    0.82, 0.78, 0.84, 0.76, 0.80, 0.70, 0.66, 0.60, 0.56, 0.62,
    0.66, 0.60, 0.68, 0.64, 0.72, 0.68, 0.74, 0.70, 0.76, 0.74, 0.80,
  ];
}

/// 设计稿品牌字：「轻」+ 斜体 light + 下方金色弧线笔触。
/// 保持单个 Text('轻light') 以便文本查找与语义一致。
class QBrandWordmark extends StatelessWidget {
  final QPalette p;
  const QBrandWordmark({Key? key, required this.p}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const ValueKey('brand-wordmark'),
      width: 178,
      height: 44,
      child: Stack(alignment: Alignment.centerLeft, children: [
        Positioned(
          left: 0,
          top: 0,
          child: Text(
            '轻light',
            textAlign: TextAlign.left,
            style: QType.headline.copyWith(
              color: p.dark ? const Color(0xFFF8F8FA) : p.label,
              fontSize: 30,
              height: 38 / 30,
              fontStyle: FontStyle.italic,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.8,
            ),
          ),
        ),
        Positioned(
          left: 0,
          top: 28,
          child: CustomPaint(
            key: const ValueKey('brand-gold-stroke'),
            size: const Size(142, 16),
            painter: _GoldStrokePainter(p.accent),
          ),
        ),
      ]),
    );
  }
}

class _GoldStrokePainter extends CustomPainter {
  final Color color;
  const _GoldStrokePainter(this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final p = Path()
      ..moveTo(2, 12)
      ..cubicTo(34, 19, 86, 18, size.width - 2, 5);
    canvas.drawPath(p, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..color = color);
    canvas.drawPath(p, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5.5
      ..strokeCap = StrokeCap.round
      ..color = color.withOpacity(0.18));
  }
  @override
  bool shouldRepaint(covariant _GoldStrokePainter old) => old.color != color;
}

/// 设计稿金色竖条（小节标题左侧）
class QAccentBar extends StatelessWidget {
  final QPalette p;
  final double height;
  const QAccentBar(this.p, {Key? key, this.height = 18}) : super(key: key);

  @override
  Widget build(BuildContext context) => Container(
    width: 3,
    height: height,
    decoration: BoxDecoration(
      color: p.accent,
      borderRadius: BorderRadius.circular(2),
    ),
  );
}

/// 设计稿「✦」星芒 + 圆形刷新图标的标题行组件
class QSampleHead extends StatelessWidget {
  final QPalette p;
  final VoidCallback onShuffle;
  const QSampleHead({Key? key, required this.p, required this.onShuffle}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      QIcon('sparkle', size: 18, color: p.accent, strokeWidth: 2),
      const SizedBox(width: 7),
      Expanded(child: Text('试试这些', style: QType.subBold.copyWith(
        color: p.dark ? const Color(0xFFF2F2F5) : p.label,
        fontSize: 14.5, fontWeight: FontWeight.w600))),
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onShuffle,
        child: SizedBox(width: 30, height: 30,
          child: Center(child: QIcon('arrowClockwise', size: 17, color: p.label2, strokeWidth: 1.8))),
      ),
    ]);
  }
}

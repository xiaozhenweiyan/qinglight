import 'package:flutter/material.dart';
import 'icons.dart';
import 'theme.dart';

/// 设计稿品牌字：「轻」+ 斜体 light + 下方金色弧线笔触。
/// 保持单个 Text('轻light') 以便文本查找与语义一致。
class QBrandWordmark extends StatelessWidget {
  final QPalette p;
  const QBrandWordmark({Key? key, required this.p}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      key: const ValueKey('brand-wordmark'),
      width: 148,
      height: 36,
      child: Stack(alignment: Alignment.centerLeft, children: [
        Positioned(
          left: 0,
          top: 0,
          child: Text(
            '轻light',
            textAlign: TextAlign.left,
            style: QType.headline.copyWith(
              color: p.dark ? const Color(0xFFF8F8FA) : p.label,
              fontSize: 26,
              height: 32 / 26,
              fontStyle: FontStyle.italic,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.7,
            ),
          ),
        ),
        Positioned(
          left: 0,
          top: 23,
          child: CustomPaint(
            key: const ValueKey('brand-gold-stroke'),
            size: const Size(120, 12),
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
      ..moveTo(2, 9)
      ..cubicTo(28, 14, 72, 13, size.width - 2, 3);
    canvas.drawPath(p, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..color = color);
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
    width: 2.5,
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
      QIcon('sparkle', size: 15, color: p.accent, strokeWidth: 2),
      const SizedBox(width: 6),
      Expanded(child: Text('试试这些', style: QType.subBold.copyWith(
        color: p.dark ? const Color(0xFFF2F2F5) : p.label,
        fontSize: 13, fontWeight: FontWeight.w500))),
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onShuffle,
        child: SizedBox(width: 26, height: 26,
          child: Center(child: QIcon('arrowClockwise', size: 15, color: p.label2, strokeWidth: 1.8))),
      ),
    ]);
  }
}

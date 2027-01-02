import 'dart:math' as math;
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'theme.dart';

/// 全局背景层：首页、工具页、随手记页共用同一张夜空山景原图。
/// 已按要求移除网格波浪特效；纯色仅作为图片加载前的兜底底色。
const String qBackdropAsset = 'assets/bg_nightscape.png';

class QGridBackground extends StatefulWidget {
  final QPalette p;
  final bool paused;
  /// 仅对夜景山水背景图自身做虚化（随手记编辑态使用），绝不模糊上方的 UI/工具区域
  final double blur;
  const QGridBackground({Key? key, required this.p, this.paused = false, this.blur = 0})
      : super(key: key);

  @override
  State<QGridBackground> createState() => _QGridBackgroundState();
}

class _QGridBackgroundState extends State<QGridBackground> {
  /// 供测试检查网格是否处于流动状态；特效已删除，恒为 false。
  bool get isFlowing => false;

  @override
  Widget build(BuildContext context) {
    final backdrop = DecoratedBox(
      decoration: BoxDecoration(
        image: DecorationImage(
          image: const AssetImage(qBackdropAsset),
          fit: BoxFit.cover,
          alignment: Alignment.center,
        ),
      ),
    );
    return Stack(children: [
      Positioned.fill(child: ColoredBox(color: widget.p.bg)),
      Positioned.fill(child: widget.blur > 0
          ? ClipRect(child: ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: widget.blur, sigmaY: widget.blur),
              child: backdrop,
            ))
          : backdrop),
      // 浅色外观下加柔和浅色遮罩，保留风景轮廓同时保证深色文字可读
      if (!widget.p.dark)
        Positioned.fill(child: DecoratedBox(
          decoration: BoxDecoration(color: Colors.white.withOpacity(0.74)),
        )),
    ]);
  }
}

class QGridPainter extends CustomPainter {
  final QPalette p;
  final double phase;
  const QGridPainter({required this.p, required this.phase});

  /// 细密网格单元（占屏宽 / 屏高比例）。
  static const double step = 0.040;
  static const double dz = 0.013;
  static const int cycleRows = 12;

  /// 从顶部到底部覆盖全屏的行数与列数（含上下缓冲）。
  static const double spanRows = 64.0;
  static const int cols = 14;
  static const double minRow = -6.0;
  static const double maxRow = 74.0;

  // 高度场查表：gx 以 0.5 为步长覆盖 -24..24，rowPos 以 0.1 为步长覆盖一个周期 12
  static const int _gxCount = 97;
  static const int _posCount = 120;
  static final List<double> _elevTable = List<double>.generate(
    _gxCount * _posCount,
    (i) {
      final gx = (i ~/ _posCount - 48) * 0.5;
      final rp = (i % _posCount) * (cycleRows / _posCount);
      return _rawElevation(gx, rp);
    },
  );

  static double _rawElevation(double gx, double rowPos) {
    final a = 2 * math.pi * rowPos / cycleRows;
    return 0.22 * math.sin(gx * 0.42 + a) +
        0.12 * math.sin(gx * 0.84 - 2 * a) +
        0.07 * math.cos(gx * 0.21 + 3 * a);
  }

  /// 地形高度场：沿 rowPos 以 [cycleRows] 为周期，
  /// 保证地形推进一个循环后与起始帧逐点重合。
  static double elevation(double gx, double rowPos) {
    final g = ((gx * 2 + 48)).clamp(0.0, _gxCount - 1.001);
    final g0 = g.floor();
    final gf = g - g0;
    final r = (((rowPos % cycleRows) + cycleRows) % cycleRows) *
        (_posCount / cycleRows);
    final r0 = r.floor() % _posCount;
    final r1 = (r0 + 1) % _posCount;
    final rf = r - r.floor();
    final a = _elevTable[g0 * _posCount + r0] +
        (_elevTable[(g0 + 1) * _posCount + r0] -
                _elevTable[g0 * _posCount + r0]) *
            gf;
    final b = _elevTable[g0 * _posCount + r1] +
        (_elevTable[(g0 + 1) * _posCount + r1] -
                _elevTable[g0 * _posCount + r1]) *
            gf;
    return a + (b - a) * rf;
  }

  /// 行坐标到屏幕纵坐标：近端略疏、远端略密，全程铺满 [0, h]。
  static double rowToY(double rowPos, double h) {
    final t = (1 - rowPos / spanRows).clamp(-0.2, 1.2);
    return h * (t * 0.72 + t * t * 0.28);
  }

  /// 纵深透视横向收束系数（远端 0.64，近端 1.0）。
  static double perspective(double rowPos) {
    final t = (1 - rowPos / spanRows).clamp(0.0, 1.0);
    return 0.64 + 0.36 * t;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final dark = p.dark;
    canvas.drawRect(Offset.zero & size, Paint()..color = p.bg);

    // 静态顶部柔光：去掉每帧全屏 RadialGradient shader，减少一次 saveLayer 级绘制
    canvas.drawRect(Offset.zero & size, Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter, end: Alignment.bottomCenter,
        colors: [
          p.accent.withOpacity(dark ? 0.055 : 0.035),
          p.accent.withOpacity(0),
        ],
        stops: const [0, 0.62],
      ).createShader(Offset.zero & size));

    final lineBase = dark ? Colors.white : Colors.black;
    final shift = -phase * cycleRows;
    final ampY = h * 0.045;
    final ampX = w * 0.014;

    Offset project(double gx, double rowPos, double elev) {
      final persp = perspective(rowPos);
      final t = (1 - rowPos / spanRows).clamp(0.0, 1.0);
      return Offset(
        w / 2 + gx * step * w * persp - elev * ampX * persp,
        rowToY(rowPos, h) - elev * ampY * (0.45 + 0.55 * t),
      );
    }

    const buckets = 3;
    final cross = List.generate(buckets, (_) => Path());
    final ridge = List.generate(buckets, (_) => Path());
    final depth = List.generate(buckets, (_) => Path());
    final used = List<bool>.filled(buckets, false);

    _Row? prev;
    for (int i = 74; i >= -4; i--) {
      final rowPos = i + shift;
      if (rowPos < minRow || rowPos > maxRow) {
        prev = null;
        continue;
      }
      final fade = math.pow(
        (1 - ((rowPos - 48) / 26).clamp(0.0, 1.0)),
        1.4,
      ).toDouble();
      if (fade <= 0.002) {
        prev = null;
        continue;
      }
      final b = ((fade * (buckets - 1)).round()).clamp(0, buckets - 1);
      used[b] = true;
      final cp = cross[b];
      final rp = ridge[b];

      final row = <Offset>[];
      final elevs = <double>[];
      for (int j = -cols; j <= cols; j++) {
        final gx = j * 1.0;
        final ev = elevation(gx, rowPos);
        row.add(project(gx, rowPos, ev));
        elevs.add(ev);
      }

      for (int k = 0; k < row.length - 1; k++) {
        cp..moveTo(row[k].dx, row[k].dy)..lineTo(row[k + 1].dx, row[k + 1].dy);
        if (dark) {
          final r = ((elevs[k] + elevs[k + 1]) * 0.5 - 0.04).clamp(0.0, 1.0);
          if (r > 0.01) {
            rp..moveTo(row[k].dx, row[k].dy)..lineTo(row[k + 1].dx, row[k + 1].dy);
          }
        }
      }

      if (prev != null && prev.rowPos - rowPos <= 1.001 && prev.rowPos - rowPos >= 0.999) {
        final dp = depth[b];
        for (int k = 0; k < row.length; k++) {
          dp..moveTo(prev.row[k].dx, prev.row[k].dy)..lineTo(row[k].dx, row[k].dy);
        }
      }
      prev = _Row(rowPos, row);
    }

    for (int b = 0; b < buckets; b++) {
      if (!used[b]) continue;
      final fade = (b + 0.5) / buckets;
      canvas.drawPath(cross[b], Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.42 + 0.34 * fade
        ..color = lineBase.withOpacity((dark ? 0.13 : 0.115) * fade));
      if (dark) {
        canvas.drawPath(ridge[b], Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.42 + 0.24 * fade
          ..color = p.accent.withOpacity(0.15 * fade));
      }
      canvas.drawPath(depth[b], Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.40 + 0.30 * fade
        ..color = lineBase.withOpacity((dark ? 0.10 : 0.09) * fade));
    }
  }

  @override
  bool shouldRepaint(covariant QGridPainter old) =>
      old.p != p || old.phase != phase;
}

class _Row {
  final double rowPos;
  final List<Offset> row;
  const _Row(this.rowPos, this.row);
}

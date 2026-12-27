import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'motion.dart';
import 'theme.dart';

/// 深浅背景共同的「细密三维流动地形」底层：
/// 整片地形从屏幕顶端一直铺到底端，横向与纵深都保持细密格距，
/// 没有地平线硬线、没有大格稀疏区、也没有可见边界。
/// 浅色为黑色细线、深色为白色细线，持续无缝流动。
/// 性能优化：高度场预计算查表、按透明度分档合并 Path、
/// 量化到 10 帧且只重绘背景 RepaintBoundary，不触发任何整树 setState。
class QGridBackground extends StatefulWidget {
  final QPalette p;
  final bool paused;
  const QGridBackground({Key? key, required this.p, this.paused = false}) : super(key: key);

  @override
  State<QGridBackground> createState() => _QGridBackgroundState();
}

class _QGridBackgroundState extends State<QGridBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flow;
  final ValueNotifier<double> _phase = ValueNotifier<double>(0);
  int _step = 0;
  static const int steps = 48;
  final Map<int, ui.Picture> _pictureCache = <int, ui.Picture>{};
  QPalette? _cachePalette;
  Size? _cacheSize;

  /// 供测试检查网格是否处于流动状态。
  bool get isFlowing => !QMotion.reduce.value && !widget.paused && _flow.isAnimating;

  /// 命中缓存直接复用已录制的地形显示列表，省掉每帧数千条线段的 Dart 计算。
  void _clearCache() {
    for (final pic in _pictureCache.values) {
      pic.dispose();
    }
    _pictureCache.clear();
    _cachePalette = null;
    _cacheSize = null;
  }

  @override
  void initState() {
    super.initState();
    // 约 3 帧推动一次全屏地形；每个相位只录制一次显示列表并缓存复用
    _flow = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 16000),
    );
    _flow.addListener(() {
      final next = (_flow.value * steps).floor() % steps;
      if (next != _step) {
        _step = next;
        // 只通知背景这一个 RepaintBoundary，不触发页面 setState / rebuild
        _phase.value = next / steps;
      }
    });
    if (!QMotion.reduce.value && !widget.paused) _flow.repeat();
  }

  @override
  void didUpdateWidget(covariant QGridBackground old) {
    super.didUpdateWidget(old);
    final shouldFlow = !QMotion.reduce.value && !widget.paused;
    if (shouldFlow && !_flow.isAnimating) {
      _flow.repeat();
    } else if (!shouldFlow && _flow.isAnimating) {
      _flow.stop();
    }
  }

  @override
  void dispose() {
    _flow.dispose();
    _phase.dispose();
    _clearCache();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: ValueListenableBuilder<double>(
        valueListenable: _phase,
        builder: (context, phase, _) => IgnorePointer(
          child: LayoutBuilder(builder: (context, con) {
            final size = Size(con.maxWidth, con.maxHeight);
            if (size.isEmpty) return const SizedBox.expand();
            if (_cachePalette != widget.p || _cacheSize != size) {
              _clearCache();
              _cachePalette = widget.p;
              _cacheSize = size;
            }
            final key = (QMotion.reduce.value || widget.paused)
                ? 0
                : (phase * steps).round().clamp(0, steps - 1);
            return CustomPaint(
              painter: _CachedGridPainter(
                p: widget.p,
                phase: key / steps,
                picture: _pictureCache.putIfAbsent(key, () {
                  final recorder = ui.PictureRecorder();
                  QGridPainter(p: widget.p, phase: key / steps)
                      .paint(ui.Canvas(recorder), size);
                  return recorder.endRecording();
                }),
              ),
              child: const SizedBox.expand(),
            );
          }),
        ),
      ),
    );
  }
}

class _CachedGridPainter extends CustomPainter {
  final QPalette p;
  final double phase;
  final ui.Picture picture;
  const _CachedGridPainter({required this.p, required this.phase, required this.picture});

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPicture(picture);

  @override
  bool shouldRepaint(covariant _CachedGridPainter old) =>
      old.p != p || old.phase != phase || old.picture != picture;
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

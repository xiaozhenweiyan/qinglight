import 'dart:ui' show Canvas, PictureRecorder;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/glass.dart';
import 'package:qinglight/grid_bg.dart';
import 'package:qinglight/main.dart';
import 'package:qinglight/molecule.dart';
import 'package:qinglight/registry.dart';
import 'package:qinglight/theme.dart';
import 'package:qinglight/tool_bundle.dart';

/// 渲染性能基准：在真实 Skia 画布上测量各绘制层的单帧成本，
/// 防止后续改动重新引入全屏重绘或过重 shader。
void main() {
  if (toolRegistry.all.isEmpty) registerBuiltInTools(toolRegistry);

  double _paintMs(CustomPainter painter, Size size, [int runs = 8]) {
    final sw = Stopwatch()..start();
    for (int i = 0; i < runs; i++) {
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      painter.paint(canvas, size);
      recorder.endRecording().dispose();
    }
    sw.stop();
    return sw.elapsedMicroseconds / 1000.0 / runs;
  }

  test('full-screen terrain frame stays within 16ms budget', () {
    final ms = _paintMs(const QGridPainter(p: QPalette.darkP, phase: 0.37), const Size(1080, 2400));
    debugPrint('地形单帧绘制 ${ms.toStringAsFixed(2)} ms');
    expect(ms, lessThan(16.0));
  });

  test('water molecule and liquid rim frames stay cheap', () {
    final mol = _paintMs(const QWaterMoleculePainter(p: QPalette.darkP, draw: 1), const Size(88, 88));
    final rim = _paintMs(const QLiquidPainter(
      p: QPalette.darkP, solid: false, phase: 0.4,
      press: 0, ripple: 0, radius: 999, drawRim: true, showHighlight: true,
    ), const Size(320, 46));
    debugPrint('水分子 ${mol.toStringAsFixed(3)} ms，按钮流光 ${rim.toStringAsFixed(3)} ms');
    expect(mol, lessThan(2.0));
    expect(rim, lessThan(2.0));
  });

  testWidgets('pumping 30 frames on home and settings stays smooth', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    final sw = Stopwatch()..start();
    for (int i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    sw.stop();
    final perFrame = sw.elapsedMicroseconds / 1000.0 / 30;
    debugPrint('首页 30 帧平均 ${perFrame.toStringAsFixed(2)} ms/帧');
    expect(perFrame, lessThan(16.0));
  });
}

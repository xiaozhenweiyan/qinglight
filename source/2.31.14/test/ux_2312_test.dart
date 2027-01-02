import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/align.dart';
import 'package:qinglight/layout.dart';
import 'package:qinglight/main.dart';
import 'package:qinglight/registry.dart';
import 'package:qinglight/store.dart';
import 'package:qinglight/theme.dart';
import 'package:qinglight/tool_bundle.dart';
import 'package:qinglight/version.dart';
import 'package:qinglight/visual_tools.dart';

void main() {
  if (toolRegistry.all.isEmpty) registerBuiltInTools(toolRegistry);

  setUp(() {
    Store.set('log', []);
    Store.set('darkMode', 1);
    Store.set('bgColor', null);
    Store.set('accent', 'orange');
    Store.set('buttonColor', 0xFFFF9F4A);
    Store.set('gridAlign', gridAlignCenter);
    Store.set('toolOrder', null);
    Store.set('chrono_state', null);
  });

  test('版本号递增到 2.31.14 / 72，工具合并与新增就绪', () {
    expect(appVersion, '2.31.14');
    expect(appBuild, 72);

    final color = toolRegistry.byId('color');
    expect(color.name, '颜色调色台');
    expect(color.group, '设计');
    // 旧 id 兼容，历史「最近使用」不会失效
    expect(toolRegistry.byId('complement').id, 'color');

    expect(toolRegistry.byId('pixel').name, '像素转化');
    expect(toolRegistry.byId('bead').name, '拼豆转化');
    expect(toolRegistry.inGroup('设计').map((t) => t.id).toList(),
        ['color', 'pixel', 'bead']);
  });

  test('拼豆色板与像素格化纯函数正确', () {
    expect(BeadPalette.nearest(const Color(0xFFFFFFFF)).code, 'A1');
    expect(BeadPalette.nearest(const Color(0xFFF5F0E1)).code, 'A2');
    final indices = [
      [0, 0, 0],
      [0, 1, 1],
    ];
    final tally = BeadPalette.tally(indices);
    expect(tally.first.key.code, 'A1');
    expect(tally.first.value, 4);
    expect(tally.last.key.code, 'A2');
    expect(tally.last.value, 2);

    // 2×2 纯红 RGBA 采样成 1×1，平均色仍是纯红
    final rgba = Uint8List.fromList([
      255, 0, 0, 255, 255, 0, 0, 255,
      255, 0, 0, 255, 255, 0, 0, 255,
    ]);
    final sampled = PixelGrid.sample(rgba, 2, 2, 1, 1);
    expect(sampled.length, 1);
    expect(sampled[0][0].red, 255);
    expect(sampled[0][0].green, 0);
    expect(sampled[0][0].blue, 0);
  });

  testWidgets('不满一行的分类也严格遵循居中 / 左对齐 / 右对齐，且无左侧竖线', (tester) async {
    tester.binding.window.physicalSizeTestValue = const Size(390, 844);
    tester.binding.window.devicePixelRatioTestValue = 1.0;
    addTearDown(() {
      tester.binding.window.clearPhysicalSizeTestValue();
      tester.binding.window.clearDevicePixelRatioTestValue();
    });

    Widget catalogWith(String align) => MaterialApp(
      home: Scaffold(body: SingleChildScrollView(
        child: ToolCatalog(
          registry: toolRegistry, mode: layoutGrid, align: align,
          p: QPalette.darkP, edgeInset: 20, onTap: (_) {},
        ),
      )),
    );

    await tester.pumpWidget(catalogWith(gridAlignLeft));
    await tester.pump();
    final catalog = find.byType(ToolCatalog);
    expect(catalog, findsOneWidget);
    final centerX = tester.getCenter(catalog).dx;

    // 分类左侧 3px 竖线已彻底移除
    expect(find.byWidgetPredicate((w) => w is Container && w.constraints?.maxWidth == 3),
        findsNothing);

    double firstDx() => tester.getCenter(find.text('颜色调色台').first).dx;

    // 设计组只有 3 个工具（不满一行 4 格）：
    // 左对齐时首项贴左，末项在第三格；右对齐时整组向右平移一格，末项贴右。
    final leftX = firstDx();
    expect(leftX, lessThan(centerX - 100), reason: '左对齐时不满行首项必须贴左，first=$leftX');
    expect(tester.getCenter(find.text('拼豆转化').first).dx,
        lessThan(centerX + 100), reason: '左对齐时不满行末项不应贴右');

    await tester.pumpWidget(catalogWith(gridAlignRight));
    await tester.pump();
    final rightX = firstDx();
    expect(rightX, greaterThan(leftX + 60), reason: '右对齐时不满行整组必须右移，first=$rightX');
    expect(tester.getCenter(find.text('拼豆转化').first).dx,
        greaterThan(centerX + 100), reason: '右对齐时不满行末项必须贴右');

    // 居中时整组位于左右对齐之间
    await tester.pumpWidget(catalogWith(gridAlignCenter));
    await tester.pump();
    final centerAlignX = firstDx();
    expect(centerAlignX, greaterThan(leftX + 20));
    expect(centerAlignX, lessThan(rightX - 20));
  });

  test('吸顶栏用渐变蒙版、导航矩形尾迹移除、扫码固定竖屏（源码守护）', () {
    final mainSrc = File('lib/main.dart').readAsStringSync();
    expect(mainSrc, contains('SliverPersistentHeader'));
    expect(mainSrc, contains('LinearGradient'));
    expect(mainSrc, isNot(contains('color: p.bg.withOpacity(0.92)')));

    final navSrc = File('lib/nav_bar.dart').readAsStringSync();
    expect(navSrc, contains('flowVelocity'));
    expect(navSrc, contains('RadialGradient'));
    expect(navSrc, isNot(contains('canvas.drawRect')));
    expect(navSrc, isNot(contains('final tailRect')));

    final layoutSrc = File('lib/layout.dart').readAsStringSync();
    expect(layoutSrc, isNot(contains('left: -widget.edgeInset')));

    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, contains('.QScannerActivity'));
    expect(manifest, contains('android:screenOrientation="portrait"'));

    final scanner = File('android/app/src/main/kotlin/com/qinglight/qinglight/QScannerActivity.kt')
        .readAsStringSync();
    expect(scanner, contains('SCREEN_ORIENTATION_PORTRAIT'));
    expect(scanner, contains('QLightScannerTheme'));
  });
}

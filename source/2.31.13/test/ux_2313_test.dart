import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/layout.dart';
import 'package:qinglight/main.dart';
import 'package:qinglight/registry.dart';
import 'package:qinglight/settings_page.dart';
import 'package:qinglight/store.dart';
import 'package:qinglight/theme.dart';
import 'package:qinglight/tool_bundle.dart';
import 'package:qinglight/version.dart';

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

  test('版本号递增到 2.31.13 / 71', () {
    expect(appVersion, '2.31.13');
    expect(appBuild, 71);
    expect(appDisplayVersion, 'alpha 2.31.13');
  });

  testWidgets('左右对齐只改变整行位置，工具卡片内部图标与文字始终居中', (tester) async {
    tester.binding.window.physicalSizeTestValue = const Size(390, 844);
    tester.binding.window.devicePixelRatioTestValue = 1.0;
    addTearDown(() {
      tester.binding.window.clearPhysicalSizeTestValue();
      tester.binding.window.clearDevicePixelRatioTestValue();
    });

    Widget catalogWith(String a) => MaterialApp(
      home: Scaffold(body: SingleChildScrollView(
        child: ToolCatalog(
          registry: toolRegistry, mode: layoutGrid, align: a,
          p: QPalette.darkP, edgeInset: 20, onTap: (_) {},
        ),
      )),
    );

    for (final a in [gridAlignCenter, gridAlignLeft, gridAlignRight]) {
      await tester.pumpWidget(catalogWith(a));
      await tester.pump();

      final tiles = find.byWidgetPredicate(
        (w) => w.runtimeType.toString() == '_GridTile');
      expect(tiles, findsNWidgets(toolRegistry.all.length));
      final centeredColumns = tiles.evaluate().where((e) {
        final dyn = (e.widget as StatelessWidget) as dynamic;
        return dyn.align == a;
      }).length;
      expect(centeredColumns, toolRegistry.all.length,
          reason: '外层对齐设置应仍传给卡片');

      final innerColumns = find.descendant(
        of: tiles,
        matching: find.byWidgetPredicate((w) =>
            w is Column && w.crossAxisAlignment == CrossAxisAlignment.center),
      );
      expect(innerColumns.evaluate().length, greaterThanOrEqualTo(tiles.evaluate().length),
          reason: '卡片内部图标与文字必须始终居中');

      final innerTexts = find.descendant(
        of: tiles,
        matching: find.byWidgetPredicate((w) => w is Text && w.textAlign == TextAlign.center),
      );
      expect(innerTexts.evaluate().length, greaterThanOrEqualTo(tiles.evaluate().length),
          reason: '卡片内文字必须始终居中，不能随左右对齐改变');
    }
  });

  testWidgets('设置页只有一个标题、一套背景加蒙版，且蒙版不虚化界面', (tester) async {
    tester.binding.window.physicalSizeTestValue = const Size(390, 844);
    tester.binding.window.devicePixelRatioTestValue = 1.0;
    addTearDown(() {
      tester.binding.window.clearPhysicalSizeTestValue();
      tester.binding.window.clearDevicePixelRatioTestValue();
    });

    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('nav-parent-settings')).first);
    await tester.pumpAndSettle();

    expect(find.byType(SettingsPage), findsOneWidget);
    expect(find.text('设置'), findsOneWidget, reason: '设置页不应出现两个标题');
    expect(find.byKey(const ValueKey('settings-backdrop-image')), findsOneWidget);
    expect(find.byKey(const ValueKey('settings-backdrop-veil')), findsOneWidget);
    expect(find.descendant(
      of: find.byType(SettingsPage),
      matching: find.byType(BackdropFilter),
    ), findsNothing);
    // 蒙版在设置页之外覆盖整屏（含顶栏），不再在页面内部叠第二套背景
    final veil = tester.getRect(find.byKey(const ValueKey('settings-backdrop-veil')));
    expect(veil.top, lessThan(1));
    expect(veil.height, 844);
  });

  test('源码守护：更新小窗上下对称、设置页不再重复铺背景', () {
    final main = File('lib/main.dart').readAsStringSync();
    final settings = File('lib/settings_page.dart').readAsStringSync();

    expect(main, contains('EdgeInsets.symmetric(horizontal: 20, vertical: 64)'),
        reason: '更新下载小窗上下边距应对称居中');
    expect(main, isNot(contains('EdgeInsets.fromLTRB(20, 64, 20, 168)')),
        reason: '不应再让更新小窗偏上');
    expect(main, contains("if (_page == 'settings')"));
    expect(main, contains("_page != 'settings'"));
    expect(settings, isNot(contains("ValueKey('settings-backdrop-image')")));
    expect(settings, isNot(contains("ValueKey('settings-backdrop-veil')")));
    expect(settings, isNot(contains('AssetImage(qBackdropAsset)')));
  });
}

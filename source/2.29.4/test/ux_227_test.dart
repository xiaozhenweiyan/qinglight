import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/layout.dart';
import 'package:qinglight/main.dart';
import 'package:qinglight/registry.dart';
import 'package:qinglight/store.dart';
import 'package:qinglight/theme.dart';
import 'package:qinglight/update.dart';

Finder byType(String name) =>
    find.byWidgetPredicate((w) => w.runtimeType.toString() == name);

/// 2.27：网格模式分类色条贴屏幕左缘；工具按钮去全周细线描边与柔边圆角。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final w = TestWidgetsFlutterBinding.instance;

  setUp(() async {
    await Store.init();
    Store.set('notes', []);
    Store.set('accent', 'auto');
    Store.set('layout', layoutGrid);
    w.window.physicalSizeTestValue = const Size(390, 844);
    w.window.devicePixelRatioTestValue = 1.0;
    UpdateChecker.debugCheck = () async => const UpdateCheckResult(info: null);
  });

  tearDown(() {
    UpdateChecker.debugCheck = null;
    w.window.clearPhysicalSizeTestValue();
    w.window.clearDevicePixelRatioTestValue();
  });

  test('柔边圆角轻微不对称，色块与底托均有分类色', () {
    final r = qSoftRadius(14);
    expect(r.topLeft.x, greaterThan(r.topRight.x));
    expect(r.bottomRight.x, greaterThan(r.bottomLeft.x));
    for (final g in ['日常', '文本', '编码', '时间', '计算', '设计', '效率']) {
      expect(qGroupBadge(QPalette.light, g).opacity, greaterThan(0.3));
      expect(qGroupBadge(QPalette.darkP, g).opacity, greaterThan(0.3));
      expect(qGroupPlate(QPalette.light, g).opacity, greaterThan(0));
      expect(qGroupPlate(QPalette.darkP, g).opacity, greaterThan(0));
    }
  });

  testWidgets('网格模式分类竖线贴屏幕最左缘，而非贴着按钮', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();

    final catalog = tester.widget<ToolCatalog>(find.byType(ToolCatalog));
    expect(catalog.edgeInset, 20); // ListView 16 + 组内 4

    // 竖线 Positioned 的外推距离正好抵消外层左边距，最终落在 x = 0
    final bars = find.byWidgetPredicate((element) {
      if (element is! Positioned || element.left == null) return false;
      if (element.top != 0 || element.bottom != 0) return false;
      if ((element.left! + catalog.edgeInset).abs() > 0.01) return false;
      final child = element.child;
      return child is Container && child.constraints?.maxWidth == 3;
    });
    expect(bars, findsNWidgets(toolRegistry.groups.length));
    var visibleBars = 0;
    for (final bar in bars.evaluate()) {
      final c = (bar.widget as Positioned).child as Container;
      final dec = c.decoration as BoxDecoration?;
      if (c.color == null && dec?.color == null) continue;
      final rect = tester.getRect(find.byWidget(c));
      // 视口外的列表项未完全布局，只校验当前屏幕内可见的色条
      if (rect.top > 844) continue;
      visibleBars++;
      expect(rect.left, lessThan(1.0), reason: '分类色条应贴屏幕最左缘');
    }
    expect(visibleBars, greaterThan(0));
  });

  testWidgets('三种排列模式工具按钮均无全周细线与双层套框，边缘为柔边', (tester) async {
    for (final mode in [layoutGrid, layoutCapsule, layoutTwoCol]) {
      Store.set('layout', mode);
      await tester.pumpWidget(QingLightApp(key: ValueKey('anti_ai_$mode')));
      await tester.pump();

      final tiles = mode == layoutGrid
          ? byType('_GridTile')
          : (mode == layoutCapsule
              ? find.byType(CapsuleButton)
              : byType('_TwoColTile'));
      expect(tiles, findsWidgets, reason: '$mode 应有工具按钮');

      final containers = tester.widgetList<Container>(find.descendant(
        of: tiles.first, matching: find.byType(Container), matchRoot: true,
      ));
      expect(containers.length, greaterThanOrEqualTo(2));
      for (final c in containers) {
        final d = c.decoration as BoxDecoration?;
        if (d == null) continue;
        expect(d.border, isNull,
            reason: '$mode 工具按钮不应再有一圈均匀细线描边');
        if (d.borderRadius is BorderRadius) {
          final r = d.borderRadius as BorderRadius;
          expect(r.topLeft.x, greaterThan(r.topRight.x),
              reason: '$mode 工具按钮应为非对称柔边');
        }
      }
      expect(tester.takeException(), isNull, reason: '$mode 不应溢出');
    }
  });

  testWidgets('排列弹层卡片也去掉全周描边，选中态改用左侧色条', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tester.tap(find.text('网格').first);
    await tester.pumpAndSettle();

    expect(find.text('工具排列'), findsOneWidget);
    final cards = byType('_OptionCard');
    expect(cards, findsNWidgets(3));
    for (int i = 0; i < 3; i++) {
      final containers = tester.widgetList<Container>(find.descendant(
        of: cards.at(i), matching: find.byType(Container), matchRoot: true,
      ));
      for (final c in containers) {
        final d = c.decoration as BoxDecoration?;
        expect(d?.border, isNull,
            reason: '排列卡片不应再有全周细描边');
      }
    }
    // 选中的网格卡有左侧 3px 色条
    final bars = find.descendant(of: cards.at(0), matching: find.byWidgetPredicate(
      (w) => w is Container && w.constraints?.maxWidth == 3,
    ));
    expect(bars, findsOneWidget);
    await tester.tap(find.text('完成'));
    await tester.pumpAndSettle();
  });
}

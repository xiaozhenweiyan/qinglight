import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/layout.dart';
import 'package:qinglight/main.dart';
import 'package:qinglight/store.dart';
import 'package:qinglight/update.dart';

Finder byType(String name) =>
    find.byWidgetPredicate((w) => w.runtimeType.toString() == name);

/// 2.28：网格模式上下两排工具色块之间必须有明确间隔，三种排列模式统一行距。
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

  testWidgets('三种排列模式的上下相邻工具按钮都有不小于 8px 的可见间隔', (tester) async {
    for (final mode in [layoutGrid, layoutCapsule, layoutTwoCol]) {
      Store.set('layout', mode);
      await tester.pumpWidget(QingLightApp(key: ValueKey('gap_$mode')));
      await tester.pump();

      final tiles = mode == layoutGrid
          ? byType('_GridTile')
          : (mode == layoutCapsule
              ? find.byType(CapsuleButton)
              : byType('_TwoColTile'));
      expect(tiles, findsWidgets, reason: '$mode 应渲染工具按钮');

      final rects = List<Rect>.generate(
        tiles.evaluate().length,
        (i) => tester.getRect(tiles.at(i)),
      );
      final firstTop = rects.first.top;
      final firstRowHeight = rects
          .firstWhere((r) => (r.top - firstTop).abs() < 1)
          .height;
      final secondTop = rects
          .firstWhere((r) => r.top > firstTop + 1)
          .top;
      final gap = secondTop - (firstTop + firstRowHeight);
      expect(gap, greaterThanOrEqualTo(8.0),
          reason: '$mode 上下两排工具按钮之间应有可见间隔，实际 $gap');
    }
  });

  testWidgets('网格模式色块高度不再被外层紧约束撑满，且色块之间有留白', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    final tiles = byType('_GridTile');
    final first = tester.getRect(tiles.first);
    // 第一组标签下第一行与第二行色块之间有 10px 留白，且按钮本身高度紧凑
    expect(first.height, lessThan(90.0));
    expect(first.height, greaterThanOrEqualTo(60.0));
    final second = tester.getRect(tiles.at(4));
    expect(second.top - first.bottom, greaterThanOrEqualTo(8.0));
  });
}

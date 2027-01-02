import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/glass.dart';
import 'package:qinglight/icons.dart';
import 'package:qinglight/layout.dart';
import 'package:qinglight/main.dart';
import 'package:qinglight/registry.dart';
import 'package:qinglight/store.dart';
import 'package:qinglight/theme.dart';
import 'package:qinglight/update.dart';

Finder byType(String name) =>
    find.byWidgetPredicate((w) => w.runtimeType.toString() == name);

/// 2.26：工具排列三种模式去 AI 化重做。
/// 弹层用真实微缩预览替代空心线框，三种实际界面统一分类色填充与分组层级。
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

  test('三种模式的代表色各不相同，取自工具分类色系', () {
    final colors = {
      qGroupTint('日常'),
      qGroupTint('文本'),
      qGroupTint('计算'),
    };
    expect(colors.length, 3);
  });

  testWidgets('排列弹层三张卡都是带分类色填充的真实微缩预览', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tester.tap(find.text('网格').first);
    await tester.pumpAndSettle();

    expect(find.text('工具排列'), findsOneWidget);
    expect(find.text('换一种排法，工具还是那些'), findsOneWidget);
    expect(find.text('当前'), findsOneWidget);
    expect(find.text('推荐'), findsNothing);
    expect(find.text('经典'), findsNothing);

    final previews = byType('_ModePreview');
    expect(previews, findsNWidgets(3));
    // 每个预览里都有实心分类色块和真实图标，不再是空心几何线框
    for (int i = 0; i < 3; i++) {
      final colored = tester.widgetList<Container>(find.descendant(
        of: previews.at(i),
        matching: find.byType(Container),
      )).where((c) {
        final d = c.decoration as BoxDecoration?;
        return d?.color != null && d!.color!.opacity > 0.3;
      }).length;
      expect(colored, greaterThanOrEqualTo(4));
      expect(find.descendant(of: previews.at(i), matching: find.byType(QIcon)),
          findsWidgets);
    }
    // 三种模式可切换且当前标记会跟着走
    await tester.tap(find.text('胶囊').first);
    await tester.pump();
    expect(find.text('当前'), findsOneWidget);
    await tester.tap(find.text('双列').first);
    await tester.pump();
    await tester.tap(find.text('完成'));
    await tester.pumpAndSettle();
    expect(byType('_ModePreview'), findsNothing);
  });

  testWidgets('三种排列界面都有分类色填充与一致的分组层级', (tester) async {
    for (final mode in [layoutGrid, layoutCapsule, layoutTwoCol]) {
      Store.set('layout', mode);
      // 不同 key 强制重建 State，确保重新读取 Store 中的 layout
      await tester.pumpWidget(QingLightApp(key: ValueKey(mode)));
      await tester.pump();
      for (final g in toolRegistry.groups) {
        expect(find.text(g), findsWidgets, reason: '$mode 应显示分组「$g」');
      }
      expect(find.byType(QPressable), findsWidgets);

      if (mode == layoutGrid) {
        expect(byType('_GridTile'), findsNWidgets(toolRegistry.all.length));
        final tiles = tester.widgetList<Container>(find.descendant(
          of: byType('_GridTile').first,
          matching: find.byType(Container),
        ));
        expect(tiles.any((c) => (c.decoration as BoxDecoration?)?.color != null), true);
      } else if (mode == layoutCapsule) {
        expect(find.byType(CapsuleButton), findsNWidgets(toolRegistry.all.length));
        expect(find.descendant(
          of: find.byType(CapsuleButton).first,
          matching: find.byType(QGlassButton),
        ), findsNothing, reason: '胶囊行不应再是空心玻璃长条');
        // 每条胶囊都带说明与右侧箭头
        expect(find.descendant(
          of: find.byType(CapsuleButton).first,
          matching: find.byType(QIcon),
        ), findsWidgets);
      } else {
        expect(byType('_TwoColTile'), findsNWidgets(toolRegistry.all.length));
        final tiles = tester.widgetList<Container>(find.descendant(
          of: byType('_TwoColTile').first,
          matching: find.byType(Container),
        ));
        expect(tiles.any((c) => (c.decoration as BoxDecoration?)?.color != null), true);
      }
      expect(tester.takeException(), isNull, reason: '$mode 在 390px 窄屏不应溢出');
    }
  });
}

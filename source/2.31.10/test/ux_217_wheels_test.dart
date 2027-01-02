import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/chrono.dart';
import 'package:qinglight/chrono_service.dart';
import 'package:qinglight/pomodoro.dart';
import 'package:qinglight/registry.dart';
import 'package:qinglight/store.dart';
import 'package:qinglight/theme.dart';
import 'package:qinglight/tool_bundle.dart';

/// 2.17 UI/UE 专项：
/// 1. 倒计时时长改为「时 / 分 / 秒」滚动选择，彻底移除手填输入框；
/// 2. 审计并改造所有「一框拼多个结构化参数」的工具：
///    折扣、BMI、AA 分账、百分比、单位换算、日期间隔；
/// 3. 滚轮与字段联动，快捷选择同步滚轮位置，深色 / 浅色 390px 窄屏无溢出。
void main() {
  if (toolRegistry.all.isEmpty) registerBuiltInTools(toolRegistry);

  ToolContext fakeCtx(QPalette p, [String seed = '']) => ToolContext(
        p: p, seed: seed, onToast: (_) {}, close: () {},
      );

  Widget panel(String id, {QPalette? p, String seed = '', Widget? child}) {
    final content = child ?? ToolPanel(tool: toolRegistry.byId(id), ctx: fakeCtx(p ?? QPalette.light, seed));
    return MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: content)),
    );
  }

  Future<void> rollColumn(WidgetTester tester, String outerKey, int index) async {
    final sv = tester.widget<ListWheelScrollView>(find.descendant(
      of: find.byKey(ValueKey(outerKey)),
      matching: find.byType(ListWheelScrollView),
    ));
    (sv.controller! as FixedExtentScrollController).jumpToItem(index);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
  }

  setUp(() async {
    final w = TestWidgetsFlutterBinding.ensureInitialized();
    await Store.init();
    Store.set('chrono_state', null);
    ChronoService.instance.resetForTest(notify: false);
    w.window.physicalSizeTestValue = const Size(390, 844);
    w.window.devicePixelRatioTestValue = 1.0;
    addTearDown(() {
      ChronoService.instance.resetForTest(notify: false);
      w.window.clearPhysicalSizeTestValue();
      w.window.clearDevicePixelRatioTestValue();
    });
  });

  testWidgets('倒计时用滚轮设定，滚动即生效且快捷时长同步滚轮', (tester) async {
    await tester.pumpWidget(panel('hourglass',
      child: ChronoPanel(ctx: fakeCtx(QPalette.light))));
    await tester.pumpAndSettle();

    expect(find.text('滚动选择时长'), findsOneWidget);
    expect(find.byKey(const ValueKey('chrono-wheel-hours')), findsOneWidget);
    expect(find.byKey(const ValueKey('chrono-wheel-minutes')), findsOneWidget);
    expect(find.byKey(const ValueKey('chrono-wheel-seconds')), findsOneWidget);
    expect(find.descendant(of: find.byType(ChronoPanel),
      matching: find.byType(TextField)), findsNothing);

    // 滚动小时=1、分钟=30，表盘实时变成 01:30:00
    await rollColumn(tester, 'chrono-wheel-hours', 1);
    await rollColumn(tester, 'chrono-wheel-minutes', 30);
    expect(find.descendant(of: find.byKey(const ValueKey('chrono-dial')),
      matching: find.text('01:30:00')), findsOneWidget);
    expect(ChronoService.instance.durationMs, 5400000);

    // 存为常用基于当前滚轮值，不需要手打文字
    await tester.tap(find.text('存为常用'));
    await tester.pump();
    expect(ChronoService.instance.favorites, contains('1小时30分'));

    // 点快捷「5 分」后，滚轮与表盘同步回到 00:05:00
    await tester.tap(find.text('5 分'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.descendant(of: find.byKey(const ValueKey('chrono-dial')),
      matching: find.text('05:00')), findsOneWidget);
    final minutes = tester.widget<ListWheelScrollView>(find.descendant(
      of: find.byKey(const ValueKey('chrono-wheel-minutes')),
      matching: find.byType(ListWheelScrollView),
    ));
    expect((minutes.controller! as FixedExtentScrollController).selectedItem, 5);
  });

  testWidgets('折扣计算：原价单独输入，折扣滑动 / 快捷档位实时出结果', (tester) async {
    await tester.pumpWidget(panel('discount'));
    await tester.pump();

    await tester.enterText(find.byKey(const ValueKey('discount-price-input')), '299');
    await tester.pump();
    expect(find.textContaining('折后 ¥239.20'), findsOneWidget);

    await tester.tap(find.text('8.5折'));
    await tester.pump();
    expect(find.textContaining('折后 ¥254.15'), findsOneWidget);
    expect(find.textContaining('省 ¥44.85'), findsOneWidget);
  });

  testWidgets('BMI：身高与体重双滚轮，无需拼「170 65」', (tester) async {
    await tester.pumpWidget(panel('bmi'));
    await tester.pump();
    expect(find.textContaining('BMI 22.5 · 正常'), findsOneWidget);

    await rollColumn(tester, 'bmi-height-wheel', 80); // 180 cm
    await rollColumn(tester, 'bmi-weight-wheel', 40); // 70 kg
    expect(find.textContaining('BMI 21.6 · 正常'), findsOneWidget);
  });

  testWidgets('AA 分账：金额独立输入，人数滚动实时均摊', (tester) async {
    await tester.pumpWidget(panel('split'));
    await tester.pump();
    await tester.enterText(find.byKey(const ValueKey('split-amount-input')), '235.5');
    await tester.pump();
    expect(find.textContaining('每人 ¥78.50'), findsOneWidget);

    await rollColumn(tester, 'split-people-wheel', 3); // 4 人
    expect(find.textContaining('每人 ¥58.88'), findsOneWidget);
  });

  testWidgets('百分比：基数与比较值分字段输入，三种结果同时展示', (tester) async {
    await tester.pumpWidget(panel('percent'));
    await tester.pump();
    await tester.enterText(find.byKey(const ValueKey('percent-a-input')), '200');
    await tester.enterText(find.byKey(const ValueKey('percent-b-input')), '50');
    await tester.pump();
    expect(find.text('25%'), findsOneWidget);
    expect(find.text('100'), findsOneWidget);
    expect(find.text('-75%'), findsOneWidget);
  });

  testWidgets('单位换算：选择换算对并可一键反向', (tester) async {
    await tester.pumpWidget(panel('unit'));
    await tester.pump();
    await tester.enterText(find.byKey(const ValueKey('unit-value-input')), '10');
    await tester.pump();
    expect(find.textContaining('6.21371 英里'), findsOneWidget);

    await tester.tap(find.text('反向'));
    await tester.pump();
    expect(find.textContaining('16.09'), findsOneWidget);

    await tester.tap(find.text('反向')); // 切回正向
    await tester.pump();
    await tester.tap(find.text('℃⇄℉'));
    await tester.pump();
    expect(find.textContaining('50 ℉'), findsOneWidget);
  });

  testWidgets('日期间隔：滚轮选日期，距今天数与两日期相隔可切换', (tester) async {
    await tester.pumpWidget(panel('datediff'));
    await tester.pump();
    expect(find.byKey(const ValueKey('datediff-wheel-a')), findsOneWidget);
    expect(find.text('就是今天'), findsOneWidget);

    await tester.tap(find.text('两日期相隔'));
    await tester.pump();
    expect(find.byKey(const ValueKey('datediff-wheel-b')), findsOneWidget);
    expect(find.textContaining('相隔 7 天'), findsOneWidget);
  });

  testWidgets('所有工具面板在 390px 深浅色下无布局溢出', (tester) async {
    final overflows = <String>[];
    final prev = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.exceptionAsString().contains('overflowed by')) {
        overflows.add(d.exceptionAsString().split('\n').first);
      }
    };
    addTearDown(() {
      FlutterError.onError = prev;
      PomodoroService.instance.resetForTest(notify: false);
    });

    for (final dark in [false, true]) {
      final p = dark ? QPalette.darkP : QPalette.light;
      for (final tool in toolRegistry.all) {
        await tester.pumpWidget(panel(tool.id, p: p,
          child: tool.build != null ? tool.build!(fakeCtx(p)) : ToolPanel(tool: tool, ctx: fakeCtx(p))));
        await tester.pump(const Duration(milliseconds: 40));
      }
    }
    expect(overflows, isEmpty);
  });
}

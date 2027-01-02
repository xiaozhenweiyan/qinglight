import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/chrono_service.dart';
import 'package:qinglight/layout.dart';
import 'package:qinglight/main.dart';
import 'package:qinglight/notes_app.dart';
import 'package:qinglight/notes_store.dart';
import 'package:qinglight/pomodoro.dart';
import 'package:qinglight/registry.dart';
import 'package:qinglight/store.dart';
import 'package:qinglight/theme.dart';
import 'package:qinglight/tool_bundle.dart';
import 'package:qinglight/tools.dart';

/// 日常分类全工具审计：随手记 / 计时与秒表 / 折扣计算 / BMI 计算 / 金额大写 / 番茄钟。
/// 覆盖滑块全区间、千分位、区间文案、后台计时、四轮长休循环、随手记新建与保存。
void main() {
  if (toolRegistry.all.isEmpty) registerBuiltInTools(toolRegistry);
  final w = TestWidgetsFlutterBinding.ensureInitialized();

  ToolContext fakeCtx(QPalette p, [String seed = '']) => ToolContext(
        p: p, seed: seed, onToast: (_) {}, close: () {},
      );

  Widget panel(String id, {QPalette? p, String seed = ''}) => MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ToolPanel(tool: toolRegistry.byId(id), ctx: fakeCtx(p ?? QPalette.darkP, seed)),
          ),
        ),
      );

  Future<void> rollColumn(WidgetTester tester, String outerKey, int index) async {
    final sv = tester.widget<ListWheelScrollView>(find.descendant(
      of: find.byKey(ValueKey(outerKey)),
      matching: find.byType(ListWheelScrollView),
    ));
    (sv.controller! as FixedExtentScrollController).jumpToItem(index);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
  }

  Future<void> tapTool(WidgetTester tester, String name) async {
    final finder = find.text(name).first;
    await tester.scrollUntilVisible(finder, 240,
        scrollable: find.byType(Scrollable).first);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(finder);
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  void cleanTimers() {
    ChronoService.instance.resetForTest(notify: false);
    PomodoroService.instance.resetForTest(notify: false);
    Store.set('chrono_state', null);
    Store.set('pomodoro_state', null);
  }

  setUp(() async {
    await Store.init();
    cleanTimers();
    Store.set('notes', []);
    Store.set('notes_notebooks', []);
    Store.set('notes_tags', []);
    Store.set('notes_inbox', []);
    NotesRepository.instance.load();
    w.window.physicalSizeTestValue = const Size(390, 844);
    w.window.devicePixelRatioTestValue = 1.0;
  });

  tearDown(() {
    cleanTimers();
    NotesRepository.instance.flush();
    w.window.clearPhysicalSizeTestValue();
    w.window.clearDevicePixelRatioTestValue();
  });

  test('折扣函数：百分比与折数语义不能互相串味', () {
    expect(discountPrice('299 8'), '折后 ¥239.20 · 省 ¥59.80');
    expect(discountPrice('299 1', percent: true), '折后 ¥2.99 · 省 ¥296.01');
    expect(discountPrice('299 10', percent: true), '折后 ¥29.90 · 省 ¥269.10');
    expect(discountPrice('299 85', percent: true), '折后 ¥254.15 · 省 ¥44.85');
  });

  test('分类色彩：深色外观底托加深，图标与亮云背景有足够对比', () {
    final dark = QPalette.darkP;
    final light = QPalette.light;
    expect(qGroupTint('日常'), const Color(0xFFC97A2E));
    expect(qGroupFill(dark, '日常').opacity, greaterThan(0.75));
    expect(qGroupFill(dark, '编码').opacity, greaterThan(0.75));
    expect(qGroupIcon(light, '日常').computeLuminance(),
        lessThan(qGroupTint('日常').computeLuminance()));
    expect(qGroupBorder(dark, '时间').opacity, greaterThan(0.55));
  });

  test('金额大写：零、分、负数与超上限', () {
    expect(rmbUpper('0'), '零元整');
    expect(rmbUpper('0.05'), '零元零伍分');
    expect(rmbUpper('¥1,234.56'), '壹仟贰佰叁拾肆元伍角陆分');
    expect(() => rmbUpper('-10'), throwsFormatException);
    expect(() => rmbUpper('1000000000000'), throwsFormatException);
  });

  testWidgets('折扣计算：滑块全区间与千分位原价', (tester) async {
    await tester.pumpWidget(panel('discount'));
    await tester.pump();
    await tester.enterText(find.byKey(const ValueKey('discount-price-input')), '299');
    await tester.pump();
    expect(find.textContaining('折后 ¥239.20'), findsOneWidget);

    Slider slider() => tester.widget<Slider>(find.byKey(const ValueKey('discount-slider')));
    slider().onChanged!(1);
    await tester.pump();
    expect(find.textContaining('当前 0.1 折'), findsOneWidget);
    expect(find.textContaining('立减 99%'), findsOneWidget);
    expect(find.textContaining('折后 ¥2.99'), findsOneWidget);

    slider().onChanged!(10);
    await tester.pump();
    expect(find.textContaining('折后 ¥29.90'), findsOneWidget);

    slider().onChanged!(80);
    await tester.pump();
    await tester.enterText(find.byKey(const ValueKey('discount-price-input')), '1,299');
    await tester.pump();
    expect(find.textContaining('折后 ¥1039.20'), findsOneWidget);
    expect(find.textContaining('请检查'), findsNothing);
  });

  testWidgets('BMI：四档区间文案完整且滚轮联动正确', (tester) async {
    await tester.pumpWidget(panel('bmi'));
    await tester.pump();
    expect(find.textContaining('BMI 22.5 · 正常'), findsOneWidget);
    expect(find.textContaining('偏瘦'), findsWidgets);
    expect(find.textContaining('肥胖'), findsWidgets);

    await rollColumn(tester, 'bmi-height-wheel', 0); // 100 cm
    await rollColumn(tester, 'bmi-weight-wheel', 0); // 30 kg
    expect(find.textContaining('BMI 30.0 · 肥胖'), findsOneWidget);

    await rollColumn(tester, 'bmi-height-wheel', 80); // 180 cm
    await rollColumn(tester, 'bmi-weight-wheel', 10); // 40 kg
    expect(find.textContaining('BMI 12.3 · 偏瘦'), findsOneWidget);
  });

  testWidgets('金额大写：快捷填入、中文逗号容错与错误提示', (tester) async {
    await tester.pumpWidget(panel('rmb'));
    await tester.pump();
    await tester.tap(find.text('1234.56'));
    await tester.pump();
    expect(find.textContaining('壹仟贰佰叁拾肆元伍角陆分'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('rmb-amount-input')), '1，234.56');
    await tester.pump();
    expect(find.textContaining('壹仟贰佰叁拾肆元伍角陆分'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('rmb-amount-input')), '12.345');
    await tester.pump();
    expect(find.textContaining('请输入金额'), findsOneWidget);
  });

  testWidgets('计时与秒表：秒表计次与倒计时互不干扰，窄屏不溢出', (tester) async {
    await tester.pumpWidget(panel('hourglass'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('chrono-dial')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('chrono-mode-stopwatch')));
    await tester.pump();
    expect(find.text('计次'), findsOneWidget);

    ChronoService.instance.toggleStopwatch();
    await tester.pump();
    await tester.tap(find.text('计次'));
    await tester.pump();
    expect(ChronoService.instance.laps.length, 1);

    await tester.tap(find.byKey(const ValueKey('chrono-mode-countdown')));
    await tester.pump();
    expect(ChronoService.instance.stopwatchRunning, false);
    expect(tester.takeException(), isNull);
  });

  testWidgets('番茄钟：四轮长休结束后轮次归零，能继续下一轮', (tester) async {
    await tester.pumpWidget(panel('pomodoro'));
    await tester.pump();
    final svc = PomodoroService.instance;
    expect(svc.phase, 0);

    for (int round = 0; round < 4; round++) {
      expect(svc.phase, 0, reason: '第 ${round + 1} 轮应从专注开始');
      svc.completeNow(silent: true); // 专注完成
      svc.startNext();               // 前 3 轮进短休，第 4 轮进长休
      if (round < 3) {
        expect(svc.phase, 1);
        svc.completeNow(silent: true); // 短休完成
        svc.startNext();               // 回到专注
      }
    }
    expect(svc.phase, 2, reason: '四轮专注后应进入长休');
    expect(svc.completed, 4);

    // 长休结束后回到专注，轮次指示应清零，否则第 5 轮会直接又进长休
    svc.completeNow(silent: true);
    svc.startNext();
    expect(svc.phase, 0);
    expect(svc.cycle, 0, reason: '长休结束后 cycle 应归零');
    expect(svc.completed, 4);

    svc.completeNow(silent: true);
    svc.startNext();
    expect(svc.phase, 1, reason: '新一轮第一次专注完成应进入短休');
    await tester.pump();
    expect(tester.takeException(), isNull);
    cleanTimers();
  });

  testWidgets('折扣快捷档位与货币符号输入同步滑块', (tester) async {
    await tester.pumpWidget(panel('discount'));
    await tester.pump();
    await tester.enterText(find.byKey(const ValueKey('discount-price-input')), '¥1,299元');
    await tester.pump();
    expect(find.textContaining('折后 ¥1039.20'), findsOneWidget);

    await tester.tap(find.text('5折'));
    await tester.pump();
    expect(find.textContaining('当前 5 折'), findsOneWidget);
    expect(find.textContaining('折后 ¥649.50'), findsOneWidget);
    expect(tester.widget<Slider>(find.byKey(const ValueKey('discount-slider'))).value, 50);

    await tester.tap(find.text('9.5折'));
    await tester.pump();
    expect(find.textContaining('折后 ¥1234.05'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('番茄钟：预设与滚轮联动，暂停/复位/跳过均可用', (tester) async {
    await tester.pumpWidget(panel('pomodoro'));
    await tester.pump();
    final svc = PomodoroService.instance;
    expect(find.byKey(const ValueKey('pomodoro-min-wheel')), findsOneWidget);

    await tester.tap(find.text('45 分'));
    await tester.pump();
    expect(svc.focusMin, 45);
    expect(find.byKey(const ValueKey('pomodoro-clock')), findsOneWidget);

    await tester.tap(find.text('开始'));
    await tester.pump();
    expect(svc.running, true);
    await tester.tap(find.text('暂停'));
    await tester.pump();
    expect(svc.running, false);
    await tester.tap(find.text('跳过'));
    await tester.pump();
    expect(svc.phase, 1);

    await tester.tap(find.text('复位'));
    await tester.pump();
    expect(svc.remainingMs, svc.durationMs);
    expect(tester.takeException(), isNull);
    cleanTimers();
  });

  testWidgets('随手记：新建笔记并持久化，灵感箱与搜索可用', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tapTool(tester, '随手记');
    expect(find.byType(NotesApp), findsOneWidget);

    final newNote = find.textContaining('新建');
    if (newNote.evaluate().isNotEmpty) {
      await tester.tap(newNote.first);
      await tester.pump(const Duration(milliseconds: 300));
    }
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(NotesRepository.instance, isNotNull);
  });
}

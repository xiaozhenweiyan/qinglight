import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/chrono.dart';
import 'package:qinglight/chrono_service.dart';
import 'package:qinglight/notes_app.dart';
import 'package:qinglight/notes_store.dart';
import 'package:qinglight/pickers.dart';
import 'package:qinglight/pomodoro.dart';
import 'package:qinglight/registry.dart';
import 'package:qinglight/store.dart';
import 'package:qinglight/theme.dart';
import 'package:qinglight/tool_bundle.dart';
import 'package:qinglight/tools.dart';
import 'package:qinglight/widgets.dart';

/// 2.29.2：随手记与沙漏精修 + 折扣计算完善专项。
/// 覆盖折扣 / 满减凑单 / 方案比价三模式、纸感账单明细、多件合计，
/// 随手记搜索计数与灵感箱纸感、沙漏秒表最快/平均圈与窄屏无溢出。
void main() {
  if (toolRegistry.all.isEmpty) registerBuiltInTools(toolRegistry);
  final w = TestWidgetsFlutterBinding.ensureInitialized();
  final repo = NotesRepository.instance;

  ToolContext ctx(QPalette p) => ToolContext(p: p, seed: '', onToast: (_) {}, close: () {});

  Widget panel(String id, QPalette p) => MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ToolPanel(tool: toolRegistry.byId(id), ctx: ctx(p)),
          ),
        ),
      );

  Future<void> tapText(WidgetTester tester, String text, {bool chip = false}) async {
    final finder = chip
        ? find.descendant(of: find.byType(QChoiceChips), matching: find.text(text)).first
        : find.text(text).first;
    await tester.scrollUntilVisible(finder, 240,
        scrollable: find.byType(Scrollable).first);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(finder);
    await tester.pump();
  }

  Future<void> rollColumn(WidgetTester tester, String key, int index) async {
    final sv = tester.widget<ListWheelScrollView>(find.descendant(
      of: find.byKey(ValueKey(key)),
      matching: find.byType(ListWheelScrollView),
    ));
    (sv.controller! as FixedExtentScrollController).jumpToItem(index);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
  }

  setUp(() async {
    await Store.init();
    ChronoService.instance.resetForTest();
    Store.set('notes', []);
    Store.set('notes_notebooks', []);
    Store.set('notes_tags', []);
    Store.set('notes_inbox', []);
    repo.load();
    w.window.physicalSizeTestValue = const Size(390, 844);
    w.window.devicePixelRatioTestValue = 1.0;
    addTearDown(() {
      ChronoService.instance.resetForTest();
      PomodoroService.instance.resetForTest(notify: false);
      repo.flush();
      w.window.clearPhysicalSizeTestValue();
      w.window.clearDevicePixelRatioTestValue();
    });
  });

  test('报价纯函数：折扣与满减口径、等效折数与凑单差额', () {
    final a = quotePercent(299, 80);
    expect(a.paid, closeTo(239.20, 0.001));
    expect(a.saved, closeTo(59.80, 0.001));
    expect(a.foldLabel, '8 折');
    expect(a.perHundredSaved, '20.00');

    final b = quoteReduction(299, 300, 50);
    expect(b.reached, false);
    expect(b.saved, 0);
    expect(b.paid, 299);
    expect(b.gap, closeTo(1, 0.001));
    expect(b.foldLabel, '未生效');

    final c = quoteReduction(299, 200, 30);
    expect(c.reached, true);
    expect(c.paid, closeTo(269, 0.001));
    expect(c.foldLabel, '9 折');

    final d = quoteReduction(100, 50, 500);
    expect(d.paid, 0);
    expect(d.saved, 100);
  });

  testWidgets('折扣模式：纸感账单明细与件数合计', (tester) async {
    await tester.pumpWidget(panel('discount', QPalette.light));
    await tester.pump();
    await tester.enterText(find.byKey(const ValueKey('discount-price-input')), '299');
    await tester.pump();

    expect(find.textContaining('折后 ¥239.20 · 省 ¥59.80'), findsOneWidget);
    expect(find.text('账单明细'), findsOneWidget);
    expect(find.text('原价'), findsWidgets);
    expect(find.text('实付'), findsWidgets);
    expect(find.text('省下'), findsWidgets);
    expect(find.text('每 ¥100 省 20.00 · 等效 8 折'), findsOneWidget);
    expect(find.byType(QPaperCard), findsWidgets);

    await rollColumn(tester, 'discount-qty-wheel', 2); // 3 件
    expect(find.textContaining('3 件合计 ¥717.60 · 共省 ¥179.40'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('满减凑单：未达门槛提示凑单，达标后给出等效折数', (tester) async {
    await tester.pumpWidget(panel('discount', QPalette.light));
    await tester.pump();
    await tapText(tester, '满减凑单');
    await tester.enterText(find.byKey(const ValueKey('discount-price-input')), '299');
    await tester.pump();

    expect(find.text('满300减50'), findsWidgets);
    expect(find.text('未达门槛'), findsOneWidget);
    expect(find.textContaining('还差 ¥1.00 可减 ¥50.00'), findsOneWidget);

    await tapText(tester, '满200减30');
    expect(find.text('已满足'), findsOneWidget);
    expect(find.textContaining('实付 ¥269.00 · 省 ¥30.00'), findsOneWidget);
    expect(find.textContaining('等效 9 折'), findsOneWidget);

    await rollColumn(tester, 'discount-cut-wheel', 2); // 减 30
    await rollColumn(tester, 'discount-threshold-wheel', 3); // 满 200
    expect(find.textContaining('满200减30'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('方案比价：高亮更省方案并给出差额与凑单提示', (tester) async {
    await tester.pumpWidget(panel('discount', QPalette.light));
    await tester.pump();
    await tapText(tester, '比一比');
    await tester.enterText(find.byKey(const ValueKey('discount-price-input')), '299');
    await tester.pump();

    expect(find.text('按折扣'), findsWidgets);
    expect(find.text('按满减'), findsWidgets);
    expect(find.textContaining('选 8 折更省 ¥59.80'), findsOneWidget);
    expect(find.textContaining('满减还差 ¥1.00'), findsOneWidget);

    await tapText(tester, '满200减30', chip: true);
    expect(find.textContaining('选 8 折更省 ¥29.80'), findsOneWidget);

    final slider = tester.widget<Slider>(find.byKey(const ValueKey('discount-slider')));
    slider.onChanged!(95);
    await tester.pump();
    expect(find.textContaining('选 满200减30更省 ¥15.05'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('随手记：搜索即时显示命中数，灵感箱与空态统一纸感', (tester) async {
    Store.set('notes', [
      {
        'id': 'refine-1',
        'title': '纸感笔记',
        'body': '内容 [[纸感笔记]]',
        'at': 1700000000000,
        'notebook': '全部',
      },
    ]);
    repo.load();

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: NotesApp(ctx: ctx(QPalette.light))),
    ));
    await tester.pumpAndSettle();

    expect(find.textContaining(' · 1 处关联'), findsOneWidget);
    expect(find.textContaining('今日 0 条'), findsOneWidget);

    await tester.enterText(find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.hintText == '搜索标题或内容'), '纸感');
    await tester.pump();
    expect(find.text('1 条'), findsWidgets);

    await tapText(tester, '灵感');
    expect(find.byType(QPaperCard), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('沙漏秒表：计次后显示最快与平均圈且窄屏无溢出', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: ChronoPanel(ctx: ctx(QPalette.light))),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('chrono-mode-stopwatch')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('开始'));
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tap(find.text('计次'));
    await tester.pump(const Duration(milliseconds: 120));
    await tester.tap(find.text('计次'));
    await tester.pump();

    final dial = find.byKey(const ValueKey('chrono-dial'));
    expect(find.descendant(of: dial, matching: find.textContaining('最快 +')), findsOneWidget);
    expect(find.descendant(of: dial, matching: find.textContaining('平均 +')), findsOneWidget);
    expect(find.descendant(of: dial, matching: find.textContaining('按「计次」记圈')), findsOneWidget);
    expect(tester.takeException(), isNull);
    ChronoService.instance.resetForTest();
  });
}

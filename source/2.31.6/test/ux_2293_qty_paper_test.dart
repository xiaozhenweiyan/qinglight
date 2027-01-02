import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/chrono.dart';
import 'package:qinglight/chrono_service.dart';
import 'package:qinglight/glass.dart';
import 'package:qinglight/notes_app.dart';
import 'package:qinglight/notes_store.dart';
import 'package:qinglight/pomodoro.dart';
import 'package:qinglight/registry.dart';
import 'package:qinglight/store.dart';
import 'package:qinglight/theme.dart';
import 'package:qinglight/tool_bundle.dart';
import 'package:qinglight/widgets.dart';

/// 2.29.3：折扣件数「滚轮 + 直接输入」双向同步，随手记纸感统一，
/// 沙漏预设选中态与窄屏无溢出专项。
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

  Future<void> tapText(WidgetTester tester, String text) async {
    final finder = find.text(text).first;
    if (find.byType(Scrollable).evaluate().isNotEmpty) {
      await tester.scrollUntilVisible(finder, 240,
          scrollable: find.byType(Scrollable).first);
    }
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

  testWidgets('折扣件数可直接输入，越界收敛并与滚轮双向同步', (tester) async {
    await tester.pumpWidget(panel('discount', QPalette.light));
    await tester.pump();
    await tester.enterText(find.byKey(const ValueKey('discount-price-input')), '299');
    final qtyFinder = find.byKey(const ValueKey('discount-qty-input'));
    expect(qtyFinder, findsOneWidget);

    // 直接输入合法件数，账单合计即时联动
    await tester.enterText(qtyFinder, '3');
    await tester.pump();
    expect(find.textContaining('3 件合计 ¥717.60 · 共省 ¥179.40'), findsOneWidget);

    // 件数直接输入不设上限：128、1000 均即时生效并同步账单
    await tester.enterText(qtyFinder, '128');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(tester.widget<TextField>(qtyFinder).controller!.text, '128');
    expect(find.textContaining('128 件合计'), findsOneWidget);
    await tester.enterText(qtyFinder, '1000');
    await tester.pump();
    expect(find.textContaining('1000 件合计'), findsOneWidget);

    // 非法输入收敛回 1
    await tester.enterText(qtyFinder, 'abc');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(tester.widget<TextField>(qtyFinder).controller!.text, '1');

    // 滚轮改动回填输入框
    await rollColumn(tester, 'discount-qty-wheel', 4); // 5 件
    expect(tester.widget<TextField>(qtyFinder).controller!.text, '5');
    expect(find.textContaining('5 件合计 ¥1196.00 · 共省 ¥299.00'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('随手记时间轴 / 图谱 / 回收站统一纸感且 390px 无溢出', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: NotesApp(ctx: ctx(QPalette.light))),
    ));
    await tester.pumpAndSettle();

    await tapText(tester, '时间轴');
    expect(find.byType(QPaperCard), findsWidgets);
    expect(find.byType(QGlassSurface), findsNothing);

    await tapText(tester, '图谱');
    expect(find.text('还没有知识关联'), findsOneWidget);
    expect(find.byType(QPaperCard), findsWidgets);

    await tapText(tester, '回收站');
    expect(find.text('回收站是空的'), findsOneWidget);
    expect(find.byType(QPaperCard), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('沙漏预设选中态不撑满整行，展开设置区 390px 无溢出', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: ChronoPanel(ctx: ctx(QPalette.light))),
    ));
    await tester.pumpAndSettle();

    expect(find.text('滚动选择时长'), findsOneWidget);

    final preset = find.text('25 分');
    expect(preset, findsOneWidget);
    await tester.tap(preset);
    await tester.pump();

    // 选中后生效，且 chip 没有被 Container.alignment 撑满整行
    expect(find.textContaining('已设定 25 分'), findsWidgets);
    expect(tester.getSize(preset).width, lessThan(200));
    expect(tester.takeException(), isNull);
    ChronoService.instance.resetForTest();
  });
}

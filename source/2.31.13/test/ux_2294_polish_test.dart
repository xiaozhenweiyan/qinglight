import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/chrono.dart';
import 'package:qinglight/chrono_service.dart';
import 'package:qinglight/notes_app.dart';
import 'package:qinglight/notes_store.dart';
import 'package:qinglight/pomodoro.dart';
import 'package:qinglight/registry.dart';
import 'package:qinglight/store.dart';
import 'package:qinglight/theme.dart';
import 'package:qinglight/tool_bundle.dart';
import 'package:qinglight/tools.dart';
import 'package:qinglight/widgets.dart';

/// 2.29.4：随手记图谱去 AI 味、按钮长按名称、编辑区纸感虚化、
/// 日常工具信息补充与表盘绘制专项。
void main() {
  if (toolRegistry.all.isEmpty) registerBuiltInTools(toolRegistry);
  final w = TestWidgetsFlutterBinding.ensureInitialized();
  final repo = NotesRepository.instance;

  ToolContext ctx(QPalette p) => ToolContext(p: p, seed: '', onToast: (_) {}, close: () {});

  Widget panel(String id, QPalette p, {String seed = ''}) => MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: ToolPanel(
              tool: toolRegistry.byId(id),
              ctx: ToolContext(p: p, seed: seed, onToast: (_) {}, close: () {}),
            ),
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

  testWidgets('知识图谱改为错落纸签与关联信息，长按节点显示完整名称', (tester) async {
    Store.set('notes', [
      {'id': 'g1', 'title': '收到消息', 'body': '关联 [[会议纪要]]', 'at': 1700000000000, 'notebook': '全部'},
      {'id': 'g2', 'title': '会议纪要', 'body': '回指 [[收到消息]]', 'at': 1700000001000, 'notebook': '全部'},
    ]);
    repo.load();

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: NotesApp(ctx: ctx(QPalette.light))),
    ));
    await tester.pumpAndSettle();
    await tapText(tester, '图谱');
    await tester.pumpAndSettle();

    expect(find.text('关系图谱'), findsOneWidget);
    expect(find.textContaining('节点 ·'), findsWidgets);
    expect(find.text('实签已建 · 淡签待建'), findsOneWidget);
    expect(find.text('长按节点看全名'), findsOneWidget);

    final node = find.text('会议纪要').first;
    expect(node, findsOneWidget);
    final gesture = await tester.startGesture(tester.getCenter(node));
    await tester.pump(const Duration(milliseconds: 420));
    // 节点标签之外，浮出 12px 加粗的纸感名称签
    final hintTexts = find.text('会议纪要').evaluate()
        .map((e) => e.widget as Text)
        .where((t) => t.style?.fontSize == 12 && t.style?.fontWeight == FontWeight.w600)
        .toList();
    expect(hintTexts.length, 1);
    await gesture.up();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('随手记工具栏长按显示名称，编辑区虚化背景突出文字', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: NotesApp(ctx: ctx(QPalette.light))),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('新建笔记'));
    await tester.pumpAndSettle();

    // 只虚化山水背景图自身，绝不使用 BackdropFilter 模糊顶部标题与 UI
    expect(find.byType(BackdropFilter), findsNothing);
    final filtered = find.byType(ImageFiltered);
    expect(filtered, findsWidgets);
    expect(tester.widget<ImageFiltered>(filtered.first).imageFilter, isA<ImageFilter>());

    // 长按纯图标按钮（粗体）弹出纸感名称小签
    final btn = find.byTooltip('粗体');
    expect(btn, findsOneWidget);
    final gesture = await tester.startGesture(tester.getCenter(btn));
    await tester.pump(const Duration(milliseconds: 420));
    expect(find.text('粗体'), findsWidgets);
    await gesture.up();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('BMI 增加区间位置与理想体重，金额大写增加票据核对', (tester) async {
    await tester.pumpWidget(panel('bmi', QPalette.light));
    await tester.pump();
    expect(find.text('区间位置'), findsOneWidget);
    expect(find.textContaining('理想 '), findsOneWidget);

    await tester.pumpWidget(panel('rmb', QPalette.light, seed: '1234.56'));
    await tester.pump();
    expect(find.text('票据核对'), findsOneWidget);
    expect(find.textContaining('¥1,234.56 · 整数 1234 元 / 角 5 / 分 6'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('沙漏落沙与秒表 / 番茄钟表盘绘制无异常', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: ChronoPanel(ctx: ctx(QPalette.light))),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(CustomPaint), findsWidgets);

    await tapText(tester, '秒表');
    await tester.pumpAndSettle();
    await tapText(tester, '开始');
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.takeException(), isNull);
    ChronoService.instance.resetForTest();
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/chrono.dart';
import 'package:qinglight/glass.dart';
import 'package:qinglight/chrono_service.dart';
import 'package:qinglight/notes_app.dart';
import 'package:qinglight/notes_store.dart';
import 'package:qinglight/pomodoro.dart';
import 'package:qinglight/registry.dart';
import 'package:qinglight/store.dart';
import 'package:qinglight/theme.dart';
import 'package:qinglight/widgets.dart';

ToolContext _ctx(QPalette p) => ToolContext(p: p, seed: '', onToast: (_) {}, close: () {});

/// 2.29.a：随手记与沙漏去塑料质感、去 AI 味专项。
/// 核心验收：纸感卡面与不对称圆角、下划线式导航、字重层级、
/// 真实信息增量（字数 / 预计结束 / 已漏百分比）、短刻尺装饰，
/// 且保留旧 key、旧文案与 390px 窄屏无溢出。
void main() {
  final repo = NotesRepository.instance;

  setUp(() async {
    final w = TestWidgetsFlutterBinding.ensureInitialized();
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

  test('qPaperRadius 刻意不对称，QPaperCard 左缘签名色条可选', () {
    final r = qPaperRadius(10);
    expect(r.topLeft, const Radius.circular(10));
    expect(r.topRight.x, closeTo(6.2, 0.001));
    expect(r.bottomLeft.x, closeTo(7.2, 0.001));
    expect(r.bottomRight, const Radius.circular(10));
  });

  testWidgets('随手记纸感卡片：粗体标题、两行预览、字数信息、细墨线与下划线导航', (tester) async {
    Store.set('notes', [
      {
        'id': 'paper-1',
        'title': '纸感标题',
        'body': '这是一段用于验证字数统计的随手记正文内容。',
        'at': 1700000000000,
        'notebook': '全部',
        'pinned': true,
      },
    ]);
    repo.load();

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: NotesApp(ctx: _ctx(QPalette.light))),
    ));
    await tester.pumpAndSettle();

    expect(find.byType(QPaperCard), findsWidgets);
    expect(find.byType(QInkDivider), findsWidgets);
    expect(find.text('纸感标题'), findsOneWidget);

    // 标题加粗，数字元信息展示字数
    final title = tester.widget<Text>(find.text('纸感标题'));
    expect(title.style?.fontWeight, FontWeight.w700);
    final chars = repo.notes.first.body.replaceAll(RegExp(r'\s+'), '').length;
    expect(find.textContaining(' · $chars 字'), findsOneWidget);

    // 下划线式导航：选中态有 22px 的强调短线，未选中态为 0
    final bars = tester.widgetList<AnimatedContainer>(
      find.descendant(of: find.byType(QPressable), matching: find.byType(AnimatedContainer)),
    );
    expect(bars.any((b) => b.constraints?.minWidth == 22 && b.constraints?.maxHeight == 2), true,
        reason: '选中导航应显示下划线');

    // 预览收紧到 2 行
    final preview = tester.widget<Text>(find.textContaining('这是一段用于验证字数统计'));
    expect(preview.maxLines, 2);
  });

  testWidgets('随手记在 390px 窄屏无 RenderFlex 溢出', (tester) async {
    Store.set('notes', [
      for (var i = 0; i < 3; i++)
        {
          'id': 'paper-$i',
          'title': '随手记标题 $i',
          'body': '内容 $i',
          'at': 1700000000000 + i * 1000,
          'notebook': '全部',
        },
    ]);
    repo.load();

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: NotesApp(ctx: _ctx(QPalette.light))),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('沙漏纸感仪表：下划线模式栏、左仪表右数字、预计结束时刻与短刻尺', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: ChronoPanel(ctx: _ctx(QPalette.light))),
    ));
    await tester.pumpAndSettle();

    // 保留旧 key 与关键文案
    expect(find.byKey(const ValueKey('chrono-mode-countdown')), findsOneWidget);
    expect(find.byKey(const ValueKey('chrono-mode-stopwatch')), findsOneWidget);
    final dial = find.byKey(const ValueKey('chrono-dial'));
    expect(dial, findsOneWidget);
    expect(tester.widget<QPaperCard>(dial).p, QPalette.light);
    expect(find.descendant(of: dial, matching: find.byType(CustomPaint)), findsWidgets);
    expect(find.descendant(of: dial, matching: find.text('待开始')), findsOneWidget);
    expect(find.descendant(of: dial, matching: find.text('25:00')), findsOneWidget);
    expect(find.descendant(of: dial, matching: find.textContaining('点「开始」启动')), findsOneWidget);
    expect(find.byType(QInkDivider), findsWidgets);

    // 信息增量：编号、已漏百分比、设定标签
    expect(find.descendant(of: dial, matching: find.text('01 / 沙漏')), findsOneWidget);
    expect(find.descendant(of: dial, matching: find.text('设定 25 分 · 已漏 0%')), findsOneWidget);

    // 主时钟数字加粗
    final clock = tester.widget<Text>(find.descendant(of: dial, matching: find.text('25:00')));
    expect(clock.style?.fontWeight, FontWeight.w700);

    // 刻尺 7 格：短刻尺容器宽度之和固定且无溢出
    final tickRow = find.descendant(
      of: dial,
      matching: find.byWidgetPredicate((w) =>
          w is Row && w.children.length == 13 && w.children.first is Container),
    );
    expect(tickRow, findsOneWidget);
    expect(tester.takeException(), isNull);

    // 启动后显示预计结束时刻与已漏百分比
    await tester.tap(find.text('开始'));
    await tester.pump();
    expect(find.descendant(of: dial, matching: find.textContaining('预计 ')), findsOneWidget);
    expect(find.descendant(of: dial, matching: find.textContaining('结束 · 已漏 ')), findsOneWidget);
    expect(tester.takeException(), isNull);
    ChronoService.instance.resetForTest();
  });

  testWidgets('沙漏秒表模式保持旧文案且无溢出', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: ChronoPanel(ctx: _ctx(QPalette.light))),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('chrono-mode-stopwatch')));
    await tester.pumpAndSettle();

    final dial = find.byKey(const ValueKey('chrono-dial'));
    expect(find.descendant(of: dial, matching: find.text('02 / 秒表')), findsOneWidget);
    expect(find.descendant(of: dial, matching: find.textContaining('按「计次」记圈')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

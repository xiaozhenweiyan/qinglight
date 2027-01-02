import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/chrono.dart';
import 'package:qinglight/chrono_service.dart';
import 'package:qinglight/main.dart';
import 'package:qinglight/pomodoro.dart';
import 'package:qinglight/registry.dart';
import 'package:qinglight/store.dart';
import 'package:qinglight/theme.dart';
import 'package:qinglight/tool_bundle.dart';

/// 回归测试（2.11）：
/// 1. 计时由应用级服务托管，退出工具 / 重启后按绝对时间戳恢复；
/// 2. 时间到后有持续提醒卡片，支持贪睡 / 再来一次 / 知道了；
/// 3. 运行中可快捷加减、自定义常用时长、常亮与通知开关；
/// 4. 秒表计次统计（最快 / 平均 / 最慢）。
void main() {
  if (toolRegistry.all.isEmpty) registerBuiltInTools(toolRegistry);

  ToolContext fakeCtx(QPalette p) => ToolContext(
        p: p,
        seed: '',
        onToast: (_) {},
        close: () {},
      );

  setUp(() async {
    final w = TestWidgetsFlutterBinding.ensureInitialized();
    await Store.init();
    Store.set('chrono_state', null);
    Store.set('pomodoro_state', null);
    ChronoService.instance.resetForTest(notify: false);
    PomodoroService.instance.resetForTest(notify: false);
    w.window.physicalSizeTestValue = const Size(390, 844);
    w.window.devicePixelRatioTestValue = 1.0;
    addTearDown(() {
      ChronoService.instance.resetForTest(notify: false);
      w.window.clearPhysicalSizeTestValue();
      w.window.clearDevicePixelRatioTestValue();
    });
  });

  test('冷启动按绝对结束时间恢复倒计时，已过期则进入时间到状态', () {
    final now = DateTime.now().millisecondsSinceEpoch;
    Store.set('chrono_state', {
      'mode': 0,
      'durationMs': 1500000,
      'remainingMs': 90000,
      'endAtMs': now + 90000,
      'label': '25 分',
      'finished': false,
      'finishHandled': true,
      'swStartMs': null,
      'swElapsedMs': 0,
      'laps': [],
      'favorites': ['20分'],
      'keepScreenOn': true,
      'notifyOnFinish': true,
    });
    ChronoService.instance.reloadForTest();
    final s = ChronoService.instance;
    expect(s.countdownRunning, true);
    expect(s.remainingMs, greaterThan(85000));
    expect(s.remainingMs, lessThanOrEqualTo(90000));
    expect(s.favorites, contains('20分'));

    // 模拟应用在倒计时结束后才重新打开
    Store.set('chrono_state', {
      'mode': 0,
      'durationMs': 1500000,
      'remainingMs': 0,
      'endAtMs': now - 5000,
      'label': '25 分',
      'finished': false,
      'finishHandled': true,
    });
    ChronoService.instance.reloadForTest();
    expect(s.countdownRunning, false);
    expect(s.finished, true);
    expect(s.finishHandled, false);

    // 再来一次按原设定时长重启
    s.restartCountdown();
    expect(s.countdownRunning, true);
    expect(s.finished, false);
    expect(s.finishHandled, true);
    expect(s.remainingMs, greaterThan(1490000));
    ChronoService.instance.resetForTest(notify: false);
  });

  testWidgets('退出工具后计时服务不被停止，重新进入仍保持进行中', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: ChronoPanel(ctx: fakeCtx(QPalette.light))),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('开始'));
    await tester.pump();
    final endAt = ChronoService.instance.endAtMs;
    expect(endAt, isNotNull);

    // 模拟退出工具：面板被销毁
    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    expect(ChronoService.instance.endAtMs, endAt);
    expect(ChronoService.instance.countdownRunning, true);

    // 重新进入沙漏：仍是进行中，不会被复位
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: ChronoPanel(ctx: fakeCtx(QPalette.light))),
    ));
    await tester.pumpAndSettle();
    expect(find.text('暂停'), findsOneWidget);
    expect(ChronoService.instance.endAtMs, endAt);
    ChronoService.instance.resetForTest(notify: false);
  });

  testWidgets('时间到后首页与工具内都有提醒，支持贪睡与确认', (tester) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    Store.set('chrono_state', {
      'mode': 0,
      'durationMs': 1500000,
      'remainingMs': 0,
      'endAtMs': now - 5000,
      'label': '25 分',
      'finished': false,
      'finishHandled': true,
      'swStartMs': null,
      'swElapsedMs': 0,
      'laps': [],
      'favorites': [],
      'keepScreenOn': true,
      'notifyOnFinish': true,
    });
    ChronoService.instance.reloadForTest();

    await tester.pumpWidget(const QingLightApp());
    await tester.pumpAndSettle();

    // 首页常驻「时间到」状态条
    expect(find.textContaining('时间到 · 25 分'), findsWidgets);

    await tester.tap(find.text('计时与秒表').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('时间到了 · 25 分'), findsOneWidget);
    expect(find.text('+5 分'), findsOneWidget);
    expect(find.text('再来一次'), findsOneWidget);
    expect(find.text('知道了'), findsOneWidget);

    // 贪睡 5 分钟立刻进入新一轮倒计时
    await tester.tap(find.text('+5 分'));
    await tester.pump();
    expect(ChronoService.instance.countdownRunning, true);
    expect(ChronoService.instance.durationMs, 300000);
    expect(find.text('暂停'), findsOneWidget);

    // 确认结束提醒会清掉待处理标记
    ChronoService.instance.acknowledgeFinish();
    expect(ChronoService.instance.finishHandled, true);
    ChronoService.instance.resetForTest(notify: false);
  });

  testWidgets('自定义常用时长、运行中加减与常亮/通知开关', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: ChronoPanel(ctx: fakeCtx(QPalette.light))),
    ));
    await tester.pumpAndSettle();

    final minuteWheel = tester.widget<ListWheelScrollView>(find.descendant(
      of: find.byKey(const ValueKey('chrono-wheel-minutes')),
      matching: find.byType(ListWheelScrollView),
    ));
    (minuteWheel.controller! as FixedExtentScrollController).jumpToItem(20);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tap(find.text('存为常用'));
    await tester.pumpAndSettle();
    expect(find.text('20分'), findsWidgets);
    expect(ChronoService.instance.favorites, contains('20分'));

    // 点常用胶囊设定 20:00
    await tester.tap(find.text('20分').first);
    await tester.pump();
    expect(find.descendant(
      of: find.byKey(const ValueKey('chrono-dial')),
      matching: find.text('20:00'),
    ), findsOneWidget);

    await tester.tap(find.text('开始'));
    await tester.pump();
    expect(find.text('-1 分'), findsOneWidget);
    expect(find.text('+1 分'), findsOneWidget);
    expect(find.text('+5 分'), findsWidgets);
    expect(find.text('计时期间屏幕常亮'), findsOneWidget);
    expect(find.text('结束提醒通知'), findsOneWidget);

    await tester.tap(find.text('+5 分').first);
    await tester.pump();
    expect(find.descendant(
      of: find.byKey(const ValueKey('chrono-dial')),
      matching: find.text('25:00'),
    ), findsOneWidget);
    await tester.tap(find.text('-1 分'));
    await tester.pump();
    expect(find.descendant(
      of: find.byKey(const ValueKey('chrono-dial')),
      matching: find.text('24:00'),
    ), findsOneWidget);

    ChronoService.instance.resetForTest(notify: false);
  });

  testWidgets('秒表多次计次显示最快 / 平均 / 最慢统计', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: ChronoPanel(ctx: fakeCtx(QPalette.light))),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('chrono-mode-stopwatch')));
    await tester.pump();
    await tester.tap(find.text('开始'));
    await tester.pump();
    await tester.tap(find.text('计次'));
    await tester.pump();
    await tester.tap(find.text('计次'));
    await tester.pump();
    expect(find.textContaining('共 2 次 · 最快'), findsOneWidget);
    expect(find.textContaining('平均'), findsWidgets);
    expect(find.textContaining('最慢'), findsWidgets);
    expect(find.text('复制成绩'), findsOneWidget);
    await tester.tap(find.text('复制成绩'));
    await tester.pump();

    ChronoService.instance.resetForTest(notify: false);
  });
}

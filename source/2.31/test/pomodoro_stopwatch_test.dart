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

/// 2.23 回归：
/// 1. 秒表使用机械表盘，不再套沙漏；倒计时仍用沙漏；
/// 2. 番茄钟独立注册、可切换专注/短休/长休、预设点选改时长；
/// 3. 番茄钟按绝对时间戳后台计时，完成后累计番茄数并进入下一段；
/// 4. 首页计时提示条在番茄钟运行时直达番茄钟工具。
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
      PomodoroService.instance.resetForTest(notify: false);
      w.window.clearPhysicalSizeTestValue();
      w.window.clearDevicePixelRatioTestValue();
    });
  });

  void cleanTimers() {
    PomodoroService.instance.resetForTest(notify: false);
    ChronoService.instance.resetForTest(notify: false);
    Store.set('pomodoro_state', null);
    Store.set('chrono_state', null);
  }

  bool hasPainter(WidgetTester tester, String typeName) {
    return tester.widgetList<CustomPaint>(find.byType(CustomPaint)).any(
        (w) => w.painter?.runtimeType.toString() == typeName);
  }

  testWidgets('秒表切到机械表盘，倒计时仍为沙漏', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: ChronoPanel(ctx: fakeCtx(QPalette.darkP))),
    ));
    await tester.pump();

    expect(hasPainter(tester, '_HourglassPainter'), true);
    expect(hasPainter(tester, '_StopwatchPainter'), false);

    await tester.tap(find.byKey(const ValueKey('chrono-mode-stopwatch')));
    await tester.pump();

    expect(hasPainter(tester, '_StopwatchPainter'), true);
    expect(hasPainter(tester, '_HourglassPainter'), false);
    expect(find.text('计次'), findsOneWidget);
    expect(find.text('秒表计时中'), findsNothing);
    cleanTimers();
  });

  test('番茄钟已注册并可按名称搜到', () {
    final p = toolRegistry.byId('pomodoro');
    expect(p.name, '番茄钟');
    expect(p.group, '日常');
    expect(toolRegistry.search('番茄钟').map((t) => t.id), contains('pomodoro'));
  });

  testWidgets('番茄钟可切阶段、点选预设、开始计时并后台恢复', (tester) async {
    final svc = PomodoroService.instance;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: PomodoroPanel(ctx: fakeCtx(QPalette.darkP))),
    ));
    await tester.pump();

    expect(find.byKey(const ValueKey('pomodoro-clock')), findsOneWidget);
    expect(find.text('25:00'), findsOneWidget);

    // 切到短休并点 10 分预设：全程点选，不手填
    await tester.tap(find.byKey(const ValueKey('pomodoro-phase-1')));
    await tester.pump();
    expect(find.text('短休 · 5 分'), findsOneWidget);
    await tester.tap(find.text('10 分'));
    await tester.pump();
    expect(svc.shortMin, 10);
    expect(find.text('10:00'), findsOneWidget);

    // 回到专注并开始计时
    await tester.tap(find.byKey(const ValueKey('pomodoro-phase-0')));
    await tester.pump();
    await tester.tap(find.text('开始'));
    await tester.pump();
    expect(svc.running, true);
    expect(svc.endAtMs, isNotNull);

    // 模拟应用在计时进行中重启：按绝对结束时间恢复
    Store.set('pomodoro_state', {
      'phase': 0, 'focusMin': 25, 'shortMin': 10, 'longMin': 15,
      'durationMs': 25 * 60 * 1000, 'remainingMs': 13 * 60 * 1000,
      'endAtMs': DateTime.now().millisecondsSinceEpoch + 13 * 60 * 1000,
      'completed': 2, 'cycle': 2, 'autoNext': false,
      'keepScreenOn': true, 'notifyOnFinish': true,
      'finished': false, 'finishHandled': true,
    });
    svc.reloadForTest();
    await tester.pump();
    expect(svc.running, true);
    expect(svc.completed, 2);
    expect(svc.cycle, 2);
    expect(find.textContaining('累计完成 2 个番茄'), findsOneWidget);
    cleanTimers();
  });

  test('专注结束累计番茄数并进入休息，四轮后进入长休', () {
    final svc = PomodoroService.instance;
    for (int i = 0; i < 4; i++) {
      svc.setPhase(0);
      svc.completeNow(silent: true);
      expect(svc.completed, i + 1);
      expect(svc.pendingPhase, i == 3 ? 2 : 1);
      if (i < 3) svc.acknowledgeFinish();
    }
    cleanTimers();
  });

  testWidgets('首页计时提示条在番茄钟运行时直达番茄钟', (tester) async {
    PomodoroService.instance.toggle();
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();

    expect(find.textContaining('番茄钟 · 专注中'), findsOneWidget);
    await tester.tap(find.textContaining('番茄钟 · 专注中'));
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    expect(find.text('专注 · 25 分'), findsWidgets);
    cleanTimers();
  });
}

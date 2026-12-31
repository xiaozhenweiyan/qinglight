import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/chrono.dart';
import 'package:qinglight/chrono_service.dart';
import 'package:qinglight/registry.dart';
import 'package:qinglight/store.dart';
import 'package:qinglight/theme.dart';

/// 双向沙漏 UI/UE 专项（2.14）：
/// 1. 用真正的沙漏图形替代圆环进度，倒计时与秒表都可读、不误导；
/// 2. 主操作区固定在表盘正下方，开始/暂停与设置区展开状态互不干扰；
/// 3. 待开始 / 进行中 / 已暂停 / 时间到状态可见，设定与启动关系明确；
/// 4. 两种模式共享常亮设置，390px 窄屏无溢出。
void main() {
  ToolContext fakeCtx(QPalette p) => ToolContext(
        p: p,
        seed: '',
        onToast: (_) {},
        close: () {},
      );

  setUp(() async {
    final w = TestWidgetsFlutterBinding.ensureInitialized();
    await Store.init();
    ChronoService.instance.resetForTest();
    w.window.physicalSizeTestValue = const Size(390, 844);
    w.window.devicePixelRatioTestValue = 1.0;
    addTearDown(() {
      ChronoService.instance.resetForTest();
      w.window.clearPhysicalSizeTestValue();
      w.window.clearDevicePixelRatioTestValue();
    });
  });

  testWidgets('沙漏表盘显示沙漏图形与明确状态，不再是圆环', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: ChronoPanel(ctx: fakeCtx(QPalette.light))),
    ));
    await tester.pumpAndSettle();

    final dial = find.byKey(const ValueKey('chrono-dial'));
    expect(dial, findsOneWidget);
    expect(find.descendant(of: dial, matching: find.byType(CustomPaint)), findsWidgets);
    expect(find.descendant(of: dial, matching: find.byType(CircularProgressIndicator)), findsNothing);
    expect(find.descendant(of: dial, matching: find.text('待开始')), findsOneWidget);
    expect(find.descendant(of: dial, matching: find.text('25:00')), findsOneWidget);
    expect(find.textContaining('点「开始」启动'), findsOneWidget);

    // 模式标签准确表达当前运行状态
    expect(tester.widget<Semantics>(
      find.descendant(of: find.byKey(const ValueKey('chrono-mode-countdown')),
          matching: find.byType(Semantics)),
    ).properties.selected, true);
  });

  testWidgets('开始 / 暂停按钮位置始终固定在表盘下方，不随设置区跳动', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: ChronoPanel(ctx: fakeCtx(QPalette.light))),
    ));
    await tester.pumpAndSettle();

    final dialBottom = tester.getBottomLeft(find.byKey(const ValueKey('chrono-dial'))).dy;
    final startTop = tester.getTopLeft(find.text('开始')).dy;
    expect(startTop, greaterThan(dialBottom));
    expect(startTop - dialBottom, lessThan(30));

    await tester.tap(find.text('开始'));
    await tester.pump();
    expect(tester.getTopLeft(find.text('暂停')).dy, closeTo(startTop, 2));
    expect(find.descendant(of: find.byKey(const ValueKey('chrono-dial')),
        matching: find.text('倒计时中')), findsOneWidget);
    // 运行中不能改时长，设置区收起
    expect(find.byKey(const ValueKey('chrono-wheel-minutes')), findsNothing);

    await tester.tap(find.text('暂停'));
    await tester.pump();
    expect(tester.getTopLeft(find.text('开始')).dy, closeTo(startTop, 2));
    expect(find.descendant(of: find.byKey(const ValueKey('chrono-dial')),
        matching: find.text('已暂停')), findsOneWidget);

    // 从后台运行中重新进入面板：默认收起设置区，暂停后可主动展开，主按钮依然不跳动
    ChronoService.instance.toggleCountdown();
    await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: ChronoPanel(ctx: fakeCtx(QPalette.light))),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('chrono-wheel-minutes')), findsNothing);
    expect(find.text('更换时长'), findsNothing);
    await tester.tap(find.text('暂停'));
    await tester.pump();
    expect(find.text('更换时长'), findsOneWidget);
    await tester.tap(find.text('更换时长'));
    await tester.pump();
    expect(find.byKey(const ValueKey('chrono-wheel-minutes')), findsOneWidget);
    expect(tester.getTopLeft(find.text('开始')).dy, closeTo(startTop, 2));
    ChronoService.instance.resetForTest();
  });

  testWidgets('秒表模式同样提供屏幕常亮开关，切换模式无布局溢出', (tester) async {
    final overflows = <String>[];
    final prev = FlutterError.onError;
    FlutterError.onError = (d) {
      if (d.exceptionAsString().contains('overflowed by')) overflows.add(d.exceptionAsString());
    };
    addTearDown(() => FlutterError.onError = prev);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: ChronoPanel(ctx: fakeCtx(QPalette.light))),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('chrono-mode-stopwatch')));
    await tester.pumpAndSettle();

    expect(find.text('计时期间屏幕常亮'), findsOneWidget);
    expect(find.descendant(of: find.byKey(const ValueKey('chrono-dial')),
        matching: find.text('待开始')), findsOneWidget);
    expect(overflows, isEmpty);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/chrono.dart';
import 'package:qinglight/chrono_service.dart';
import 'package:qinglight/main.dart';
import 'package:qinglight/registry.dart';
import 'package:qinglight/store.dart';
import 'package:qinglight/theme.dart';

/// 2.16 修复回归：
/// 1. 自定义深色背景锁死时，切换外观模式仍能变浅色并保留自定义按钮色；
/// 2. 首页后台计时提示条点击后打开双向沙漏，而不是随手记；
/// 3. 沙漏运行中落沙相位随时间推进，沙粒持续流动。
void main() {
  setUp(() {
    Store.set('reduce', false);
    Store.set('log', []);
    ChronoService.instance.resetForTest(notify: false);
  });
  tearDown(() => ChronoService.instance.resetForTest(notify: false));

  testWidgets('深色自定义背景时切换外观能恢复浅色', (tester) async {
    Store.set('darkMode', 2);
    Store.set('accent', 'custom');
    Store.set('bgColor', 0xFF101014);
    Store.set('buttonColor', 0xFFFF9F4A);

    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    Color bg() => tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor!;
    expect(bg(), const Color(0xFF101014));

    await tester.tap(find.byKey(const ValueKey('nav-parent-settings')));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('外观模式').first);
    await tester.pump();

    expect(Store.get<int?>('darkMode', null), 0);
    expect(Store.get<int?>('bgColor', 0), isNull);
    expect(Store.get<int?>('buttonColor', 0), 0xFFFF9F4A);
    expect(bg(), QPalette.light.bg);
    expect(find.textContaining('保留自定义按钮色'), findsOneWidget);
  });

  testWidgets('首页后台计时提示条点击进入双向沙漏而非随手记', (tester) async {
    Store.set('darkMode', 1);
    ChronoService.instance.setDuration(600000, '10 分钟');
    ChronoService.instance.toggleCountdown();

    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    expect(find.textContaining('倒计时进行中'), findsOneWidget);

    await tester.tap(find.textContaining('倒计时进行中'));
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    expect(find.byKey(const ValueKey('chrono-dial')), findsOneWidget);
    expect(find.text('暂停'), findsOneWidget);
    expect(find.text('新建笔记'), findsNothing);
    ChronoService.instance.resetForTest(notify: false);
  });

  testWidgets('运行中沙漏落沙相位随时间推进', (tester) async {
    final ctx = ToolContext(p: QPalette.light, seed: '', onToast: (_) {}, close: () {});
    ChronoService.instance.setDuration(600000, '10 分钟');
    ChronoService.instance.toggleCountdown();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: ChronoPanel(ctx: ctx)),
    ));
    await tester.pump();
    dynamic painter() => tester.widget<CustomPaint>(find.descendant(
      of: find.byKey(const ValueKey('chrono-dial')),
      matching: find.byType(CustomPaint),
    ).first).painter;
    final first = painter().phase as double;
    await tester.pump(const Duration(milliseconds: 160));
    final second = painter().phase as double;
    expect(first, isNot(second));
    ChronoService.instance.resetForTest(notify: false);
  });
}

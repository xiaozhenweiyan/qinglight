import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/chrono.dart';
import 'package:qinglight/chrono_service.dart';
import 'package:qinglight/main.dart';
import 'package:qinglight/registry.dart';
import 'package:qinglight/store.dart';
import 'package:qinglight/theme.dart';

/// 2.15 UX 修复回归：
/// 1. 底部导航选中小圆圈在任意按钮间（含工具子菜单展开/收起）都保持滑动动画；
/// 2. 外观模式切换有明确反馈并正确持久化；
/// 3. 沙漏在浅/深主题、不同进度、运行/暂停下均可正常绘制。
void main() {
  setUp(() {
    Store.set('reduce', false);
    Store.set('darkMode', 0);
    Store.set('accent', 'orange');
    Store.set('bgColor', null);
    Store.set('log', []);
    ChronoService.instance.resetForTest(notify: false);
  });

  tearDown(() {
    ChronoService.instance.resetForTest(notify: false);
  });

  double circleLeft(WidgetTester tester) =>
      tester.getRect(find.byKey(const ValueKey('nav-active-spot'))).left;

  Future<List<double>> tapAndSample(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(ValueKey(key)));
    final samples = <double>[];
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 30));
      samples.add(circleLeft(tester));
    }
    await tester.pump(const Duration(milliseconds: 300));
    return samples;
  }

  testWidgets('底部导航小圆圈在跨按钮点击时始终滑动，不因子菜单展开而跳变', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    final start = circleLeft(tester);

    final toSettings = await tapAndSample(tester, 'nav-parent-settings');
    expect(toSettings.toSet().length, greaterThan(2), reason: '工具 → 设置应有滑动中间帧');
    expect(toSettings.first, closeTo(start, 1));
    expect(circleLeft(tester), greaterThan(start + 100));

    // 回到工具会展开子菜单，历史上此处会顶掉 AnimatedPositioned 的状态
    final toTools = await tapAndSample(tester, 'nav-parent-tools');
    expect(toTools.toSet().length, greaterThan(2), reason: '设置 → 工具应有滑动中间帧');
    expect(circleLeft(tester), closeTo(start, 1));

    // 再切到搜索，子菜单收起同样不能丢动画
    final toSearch = await tapAndSample(tester, 'nav-parent-search');
    expect(toSearch.toSet().length, greaterThan(2), reason: '工具 → 搜索应有滑动中间帧');
  });

  testWidgets('外观模式切换给出明确反馈并持久化', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    Color bg() => tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor!;
    final lightBg = bg();

    await tester.tap(find.byKey(const ValueKey('nav-parent-settings')));
    await tester.pump(const Duration(milliseconds: 400));

    // 跟随系统(浅) → 浅色：外观不变，但要有明确反馈
    await tester.tap(find.text('外观模式').first);
    await tester.pump();
    expect(find.textContaining('当前外观不变'), findsOneWidget);
    expect(Store.get<int?>('darkMode', null), 1);
    expect(bg(), lightBg);

    await tester.pump(const Duration(milliseconds: 2400));
    await tester.tap(find.text('外观模式').first);
    await tester.pump();
    expect(Store.get<int?>('darkMode', null), 2);
    expect(bg(), isNot(lightBg));
    expect(find.text('已切换为深色外观'), findsOneWidget);
  });

  testWidgets('沙漏在浅/深主题与运行/暂停/结束态下正常绘制', (tester) async {
    final w = TestWidgetsFlutterBinding.ensureInitialized();
    w.window.physicalSizeTestValue = const Size(390, 844);
    w.window.devicePixelRatioTestValue = 1.0;
    addTearDown(() {
      w.window.clearPhysicalSizeTestValue();
      w.window.clearDevicePixelRatioTestValue();
    });
    ToolContext ctx(QPalette p) => ToolContext(p: p, seed: '', onToast: (_) {}, close: () {});
    for (final pal in [QPalette.light, QPalette.darkP]) {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: ChronoPanel(ctx: ctx(pal))),
      ));
      await tester.pumpAndSettle();
      expect(find.descendant(of: find.byKey(const ValueKey('chrono-dial')),
          matching: find.byType(CustomPaint)), findsWidgets);

      ChronoService.instance.setDuration(60000, '测试');
      ChronoService.instance.toggleCountdown();
      await tester.pumpAndSettle();
      expect(find.text('倒计时中'), findsOneWidget);

      ChronoService.instance.toggleCountdown();
      await tester.pumpAndSettle();
      expect(find.text('已暂停'), findsOneWidget);
      ChronoService.instance.resetForTest(notify: false);
    }
  });
}

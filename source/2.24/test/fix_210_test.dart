import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/chrono.dart';
import 'package:qinglight/chrono_service.dart';
import 'package:qinglight/main.dart';
import 'package:qinglight/registry.dart';
import 'package:qinglight/store.dart';
import 'package:qinglight/tool_bundle.dart';

/// 回归测试（2.10）：
/// 1. 倒计时 / 秒表合并为单个「双向沙漏」工具，旧 id 自动兼容；
/// 2. 时长输入口语化，不用写带年份的日期；
/// 3. 一个页面内可切换倒计时与秒表，倒计时加时、秒表计次都正常。
void main() {
  if (toolRegistry.all.isEmpty) registerBuiltInTools(toolRegistry);

  setUp(() async {
    final w = TestWidgetsFlutterBinding.ensureInitialized();
    await Store.init();
    Store.set('notes', []);
    ChronoService.instance.resetForTest();
    w.window.physicalSizeTestValue = const Size(390, 844);
    w.window.devicePixelRatioTestValue = 1.0;
    addTearDown(() {
      ChronoService.instance.resetForTest(notify: false);
      w.window.clearPhysicalSizeTestValue();
      w.window.clearDevicePixelRatioTestValue();
    });
  });

  test('口语化时长解析', () {
    expect(parseFriendlyDuration('25'), const Duration(minutes: 25));
    expect(parseFriendlyDuration('25分'), const Duration(minutes: 25));
    expect(parseFriendlyDuration('25分钟'), const Duration(minutes: 25));
    expect(parseFriendlyDuration('两分钟'), const Duration(minutes: 2));
    expect(parseFriendlyDuration('二十分钟'), const Duration(minutes: 20));
    expect(parseFriendlyDuration('1小时30分'), const Duration(hours: 1, minutes: 30));
    expect(parseFriendlyDuration('半小时'), const Duration(minutes: 30));
    expect(parseFriendlyDuration('一个半小时'), const Duration(minutes: 90));
    expect(parseFriendlyDuration('一刻钟'), const Duration(minutes: 15));
    expect(parseFriendlyDuration('90秒'), const Duration(seconds: 90));
    expect(parseFriendlyDuration('1.5小时'), const Duration(minutes: 90));
    expect(parseFriendlyDuration('1天'), const Duration(days: 1));
    expect(parseFriendlyDuration('1周'), const Duration(days: 7));
    expect(parseFriendlyDuration('25:00'), const Duration(minutes: 25));
    expect(parseFriendlyDuration('01:30:00'), const Duration(hours: 1, minutes: 30));
    expect(parseFriendlyDuration('随便写'), isNull);
    expect(parseFriendlyDuration(''), isNull);
  });

  test('目录里只有一个合并工具，旧工具 id 兼容', () {
    expect(toolRegistry.all.where((t) => t.id == 'hourglass').length, 1);
    expect(toolRegistry.all.any((t) => t.id == 'countdown'), false);
    expect(toolRegistry.all.any((t) => t.id == 'stopwatch'), false);
    expect(toolRegistry.byId('countdown').id, 'hourglass');
    expect(toolRegistry.byId('stopwatch').id, 'hourglass');
    expect(toolRegistry.search('秒表').map((t) => t.id), contains('hourglass'));
    expect(toolRegistry.search('倒计时').map((t) => t.id), contains('hourglass'));
  });

  testWidgets('双向沙漏：滚动选择设定倒计时，并可切换到秒表计次', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('计时与秒表').first);
    await tester.pumpAndSettle(const Duration(milliseconds: 600));

    // 默认 25 分钟，且不再出现手填输入框
    expect(find.descendant(of: find.byKey(const ValueKey('chrono-dial')), matching: find.text('25:00')), findsOneWidget);
    expect(find.text('滚动选择时长'), findsOneWidget);
    expect(find.byKey(const ValueKey('chrono-wheel-minutes')), findsOneWidget);
    expect(find.descendant(of: find.byType(ChronoPanel), matching: find.byType(TextField)), findsNothing);

    // 滚动「时 / 分」列设为 1 小时 30 分
    Future<void> roll(String key, int index) async {
      final sv = tester.widget<ListWheelScrollView>(find.descendant(
        of: find.byKey(ValueKey(key)), matching: find.byType(ListWheelScrollView)));
      (sv.controller! as FixedExtentScrollController).jumpToItem(index);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
    }
    await roll('chrono-wheel-hours', 1);
    await roll('chrono-wheel-minutes', 30);
    await tester.tap(find.text('设定'));
    await tester.pump();
    expect(find.descendant(of: find.byKey(const ValueKey('chrono-dial')), matching: find.text('01:30:00')), findsOneWidget);

    // 倒计时可开始 / 暂停 / 加时
    await tester.tap(find.text('开始'));
    await tester.pump();
    expect(find.text('暂停'), findsOneWidget);
    await tester.tap(find.text('+1 分'));
    await tester.pump();
    expect(find.descendant(of: find.byKey(const ValueKey('chrono-dial')), matching: find.text('01:31:00')), findsOneWidget);

    // 翻转到秒表
    await tester.tap(find.byKey(const ValueKey('chrono-mode-stopwatch')));
    await tester.pump();
    expect(find.text('计次'), findsOneWidget);
    await tester.tap(find.text('开始'));
    await tester.pump();
    await tester.tap(find.text('计次'));
    await tester.pump();
    expect(find.text('第 1 次'), findsOneWidget);

    // 计时服务是应用级常驻的，测试结束需主动清理后台 Timer
    ChronoService.instance.resetForTest(notify: false);
  });
}

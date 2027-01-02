import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/grid_bg.dart';
import 'package:qinglight/main.dart';
import 'package:qinglight/notes_app.dart';
import 'package:qinglight/panels.dart';
import 'package:qinglight/registry.dart';
import 'package:qinglight/store.dart';
import 'package:qinglight/tool_bundle.dart';

/// 回归测试（2.08）：
/// 除随手记（standalone）以外的所有工具打开后都必须有自己的独立界面背景。
/// 之前的根因：ToolSheet 最外层 Container 的 color 是 Colors.transparent，
/// 于是工具内容直接盖在首页上，首页目录列表与底部导航栏会从下面透出来。
void main() {
  if (toolRegistry.all.isEmpty) registerBuiltInTools(toolRegistry);

  setUp(() async {
    final w = TestWidgetsFlutterBinding.ensureInitialized();
    await Store.init();
    Store.set('notes', []);
    Store.set('toolOrder', null);
    w.window.physicalSizeTestValue = const Size(390, 844);
    w.window.devicePixelRatioTestValue = 1.0;
    addTearDown(() {
      w.window.clearPhysicalSizeTestValue();
      w.window.clearDevicePixelRatioTestValue();
    });
  });

  testWidgets('打开普通工具后有独立的不透明背景（不再透出首页）', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pumpAndSettle();

    // 首页目录里点一个非 standalone 的工具
    await tester.tap(find.text('字数统计').first);
    await tester.pumpAndSettle(const Duration(milliseconds: 600));

    final sheet = find.byType(ToolSheet);
    expect(sheet, findsOneWidget);
    // 随手记之外的工具不是 standalone，应该带通用标题栏
    expect(find.descendant(of: sheet, matching: find.text('字数统计')), findsWidgets);

    // 工具页内部必须自己铺一层背景
    final bg = find.descendant(of: sheet, matching: find.byType(QGridBackground));
    expect(bg, findsOneWidget);

    // 这层背景必须是实心色，alpha = 255
    final colored = tester.widget<ColoredBox>(
        find.descendant(of: bg, matching: find.byType(ColoredBox)).first);
    expect(colored.color.alpha, 255);
  });

  testWidgets('随手记仍是完整独立界面（不受影响）', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('随手记').first);
    await tester.pumpAndSettle(const Duration(milliseconds: 600));
    expect(find.byType(NotesApp), findsOneWidget);
  });
}

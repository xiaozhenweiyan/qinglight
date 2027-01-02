import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/glass.dart';
import 'package:qinglight/grid_bg.dart';
import 'package:qinglight/icons.dart';
import 'package:qinglight/main.dart';
import 'package:qinglight/nav_bar.dart';
import 'package:qinglight/notes_app.dart';
import 'package:qinglight/notes_editor.dart';
import 'package:qinglight/widgets.dart';

/// 2.31.7 / 2.31.8：底栏圆盘恒正圆、边缘撑开但绝不越屏、
/// 全屏只跟 X 轴不断续、试试这些留白、随手记只虚化背景、工具子菜单点外收回。
void main() {
  Future<void> setup(WidgetTester tester) async {
    tester.binding.window.physicalSizeTestValue = const Size(390, 844);
    tester.binding.window.devicePixelRatioTestValue = 1.0;
    addTearDown(() {
      tester.binding.window.clearPhysicalSizeTestValue();
      tester.binding.window.clearDevicePixelRatioTestValue();
    });
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
  }

  testWidgets('拖动黄色圆盘始终保持正圆，绝不变成椭圆', (tester) async {
    await setup(tester);
    final spot = tester.getRect(find.byKey(const ValueKey('nav-active-spot')));
    final gesture = await tester.createGesture();
    await gesture.down(spot.center);
    await tester.pump();
    for (final dx in [24.0, 48.0, 72.0, -30.0]) {
      await gesture.moveBy(Offset(dx, 0));
      await tester.pump();
      final current = tester.getRect(find.byKey(const ValueKey('nav-active-spot')));
      expect(current.width, closeTo(72, 0.5), reason: '拖动中宽度必须恒为 72');
      expect(current.height, closeTo(72, 0.5), reason: '拖动中高度必须恒为 72');
      final painter = tester.widget<CustomPaint>(
          find.byKey(const ValueKey('nav-bump-outline'))).painter;
      // ignore: avoid_dynamic_calls
      expect((painter as dynamic).flowVelocity.abs(), greaterThan(0.1),
          reason: '仍保留胶囊内渐隐尾流带来的流动感');
    }
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 600));
    final after = tester.getRect(find.byKey(const ValueKey('nav-active-spot')));
    expect(after.width, closeTo(72, 0.5));
    expect(after.height, closeTo(72, 0.5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('手动滑到屏幕外也绝不飞出边界，只利用原有安全距离撑开并吸附', (tester) async {
    await setup(tester);
    final spot = tester.getRect(find.byKey(const ValueKey('nav-active-spot')));
    final gesture = await tester.createGesture();
    await gesture.down(spot.center);
    await tester.pump();
    // 故意把手指拖到屏幕外很远处：圆盘和胶囊都必须被硬边界兜住
    await gesture.moveTo(Offset(900, spot.center.dy + 260));
    await tester.pump();
    final right = tester.getRect(find.byKey(const ValueKey('nav-active-spot')));
    expect(right.width, closeTo(72, 0.5));
    expect(right.right, lessThanOrEqualTo(390 - 9.5),
        reason: '圆盘右缘最多推进到距屏幕边 10px，绝不能飞出去');
    expect(right.center.dx, greaterThan(330),
        reason: '应能利用原本 28px 安全边把右侧撑开');
    var painter = tester.widget<CustomPaint>(
        find.byKey(const ValueKey('nav-bump-outline'))).painter;
    // ignore: avoid_dynamic_calls
    final extRight = (painter as dynamic).edgeExtendRight as double;
    expect(extRight, greaterThan(20), reason: '胶囊右端应在安全距离内同步撑开');
    expect(extRight, lessThanOrEqualTo(22.5), reason: '撑开量不得超过 22px');
    expect(28 + 334 + extRight, lessThanOrEqualTo(390 - 5.5),
        reason: '胶囊右端距屏幕边至少留 6px');

    // 再一路拖到左侧屏幕外，右侧撑开收回、左侧对称撑开
    await gesture.moveTo(const Offset(-300, -120));
    await tester.pump();
    final left = tester.getRect(find.byKey(const ValueKey('nav-active-spot')));
    expect(left.width, closeTo(72, 0.5));
    expect(left.left, greaterThanOrEqualTo(9.5),
        reason: '圆盘左缘最多推进到距屏幕边 10px，绝不能飞出去');
    expect(left.center.dx, lessThan(60),
        reason: '应能利用原本 28px 安全边把左侧撑开');
    painter = tester.widget<CustomPaint>(
        find.byKey(const ValueKey('nav-bump-outline'))).painter;
    // ignore: avoid_dynamic_calls
    final extLeft = (painter as dynamic).edgeExtendLeft as double;
    expect(extLeft, greaterThan(20), reason: '胶囊左端应在安全距离内同步撑开');
    expect(extLeft, lessThanOrEqualTo(22.5), reason: '撑开量不得超过 22px');
    expect(28 - extLeft, greaterThanOrEqualTo(5.5),
        reason: '胶囊左端距屏幕边至少留 6px');

    // 回到极右松手：吸附到最右节点并恢复原本 28px 安全距离
    await gesture.moveTo(Offset(900, spot.center.dy));
    await tester.pump();
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    final settled = tester.getRect(find.byKey(const ValueKey('nav-active-spot')));
    expect(settled.center.dx,
        closeTo(tester.getRect(find.byKey(const ValueKey('nav-parent-account'))).center.dx, 1.5),
        reason: '松手应吸附到最右节点');
    expect(settled.right, lessThanOrEqualTo(390 - 27.5),
        reason: '吸附后圆盘完整且离屏幕边留有安全距离');
    expect(tester.takeException(), isNull);
  });

  testWidgets('按住黄球只跟 X 轴，手指大幅上下移动或离开底栏也不断续', (tester) async {
    await setup(tester);
    final spot = tester.getRect(find.byKey(const ValueKey('nav-active-spot')));
    final gesture = await tester.createGesture();
    await gesture.down(spot.center);
    await tester.pump();
    // 手指直接移到屏幕上方，X 轴仍连续推进，不应被 Y 轴判定打断
    await gesture.moveTo(Offset(spot.center.dx + 130, 120));
    await tester.pump();
    final moved = tester.getRect(find.byKey(const ValueKey('nav-active-spot')));
    expect(moved.center.dx, greaterThan(spot.center.dx + 100),
        reason: '手指离开底栏后仍应按 X 轴连续拖动');
    expect(moved.width, closeTo(72, 0.5));
    expect(moved.height, closeTo(72, 0.5));
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    final settled = tester.getRect(find.byKey(const ValueKey('nav-active-spot')));
    expect(settled.center.dx,
        closeTo(tester.getRect(find.byKey(const ValueKey('nav-parent-account'))).center.dx, 1.5),
        reason: '跨到最右节点附近松手应利落吸附');
    expect(tester.takeException(), isNull);
  });

  testWidgets('「试试这些」胶囊与下方分隔线之间留出清晰间距', (tester) async {
    await setup(tester);
    final chips = find.byWidgetPredicate(
        (w) => w is QGlassButton && w.compact && w.height == 30);
    expect(chips, findsWidgets);
    final chipBottom = tester.getRect(chips.at(chips.evaluate().length - 1)).bottom;
    final divider = tester.getRect(find.byType(QInkDivider).first);
    expect(divider.top - chipBottom, greaterThanOrEqualTo(12),
        reason: '示例胶囊不能紧贴分隔线');
    expect(tester.takeException(), isNull);
  });

  testWidgets('随手记编辑区只虚化背景图，不虚化顶部标题与任何 UI', (tester) async {
    await setup(tester);
    await tester.tap(find.text('随手记').first);
    await tester.pumpAndSettle(const Duration(milliseconds: 600));
    expect(find.byType(NotesApp), findsOneWidget);

    final plusFinder = find.byWidgetPredicate((w) => w is QIcon && w.name == 'plus');
    await tester.tap(plusFinder.last);
    await tester.pumpAndSettle(const Duration(milliseconds: 600));
    expect(find.byType(NotesEditor), findsOneWidget);

    // 编辑器内部绝不允许出现 BackdropFilter（它会模糊掉上层已绘制的标题栏与按钮）
    expect(find.descendant(of: find.byType(NotesEditor),
        matching: find.byType(BackdropFilter)), findsNothing);
    // 虚化只发生在随手记自己的山水背景层
    expect(find.descendant(of: find.byType(NotesApp),
        matching: find.byType(ImageFiltered)), findsWidgets);
    final bg = tester.widget<QGridBackground>(find.descendant(
        of: find.byType(NotesApp), matching: find.byType(QGridBackground)).first);
    expect(bg.blur, greaterThan(0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('工具子菜单点击其他位置自动收回，点击子菜单本身仍可用', (tester) async {
    await setup(tester);
    await tester.tap(find.byKey(const ValueKey('nav-parent-tools')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('nav-child-tools')), findsOneWidget);

    // 点击页面其他位置（顶部品牌区）应自动收起子菜单
    await tester.tapAt(const Offset(200, 300));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('nav-child-tools')), findsNothing);

    // 再次展开后点击「最近」子项，切换仍正常
    await tester.tap(find.byKey(const ValueKey('nav-parent-tools')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('nav-child-recent')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('nav-child-recent')));
    await tester.pumpAndSettle();
    expect(find.text('最近使用'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}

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

/// 2.31.10：底栏圆盘恒正圆、边缘鼓起同心贴合、五项等距联动、绝不越屏、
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
      expect(current.width, closeTo(64, 0.5), reason: '拖动中宽度必须恒为 64');
      expect(current.height, closeTo(64, 0.5), reason: '拖动中高度必须恒为 64');
      final painter = tester.widget<CustomPaint>(
          find.byKey(const ValueKey('nav-bump-outline'))).painter;
      // ignore: avoid_dynamic_calls
      expect((painter as dynamic).flowVelocity.abs(), greaterThan(0.1),
          reason: '仍保留胶囊内渐隐尾流带来的流动感');
    }
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 600));
    final after = tester.getRect(find.byKey(const ValueKey('nav-active-spot')));
    expect(after.width, closeTo(64, 0.5));
    expect(after.height, closeTo(64, 0.5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('拖动可到屏幕最边并鼓起边界，但硬边界兜死不无限滑；松手吸附留安全距离', (tester) async {
    await setup(tester);
    final spot = tester.getRect(find.byKey(const ValueKey('nav-active-spot')));
    final gesture = await tester.createGesture();
    await gesture.down(spot.center);
    await tester.pump();
    // 拖到极右：圆盘可以直接推到最边边，边界鼓起来包住圆盘，但绝不越屏
    await gesture.moveTo(Offset(900, spot.center.dy + 260));
    await tester.pump();
    final right = tester.getRect(find.byKey(const ValueKey('nav-active-spot')));
    expect(right.width, closeTo(64, 0.5));
    expect(right.right, greaterThan(390 - 5.5),
        reason: '拖动时没有吸附留白，圆盘可以直接到最边');
    expect(right.right, lessThanOrEqualTo(390 - 3.5),
        reason: '圆盘仍被硬边界兜住，绝不能飞出屏幕');
    expect(right.center.dx, greaterThan(340));
    var painter = tester.widget<CustomPaint>(
        find.byKey(const ValueKey('nav-bump-outline'))).painter;
    // ignore: avoid_dynamic_calls
    final extRight = (painter as dynamic).edgeExtendRight as double;
    expect(extRight, greaterThan(27), reason: '胶囊应把原有 28px 空白全部鼓起');
    expect(extRight, lessThanOrEqualTo(28.5), reason: '鼓起量不得超过原有安全边');
    expect(28 + 334 + extRight, lessThanOrEqualTo(390.5),
        reason: '胶囊鼓起后也不能越出屏幕');
    expect(right.right, lessThanOrEqualTo(28 + 334 + extRight - 3.5),
        reason: '圆盘应被鼓起的胶囊端完整包住');

    // 手指再往屏幕外无限划，圆盘位置纹丝不动
    await gesture.moveTo(Offset(1600, spot.center.dy + 260));
    await tester.pump();
    final clamped = tester.getRect(find.byKey(const ValueKey('nav-active-spot')));
    expect(clamped.center.dx, closeTo(right.center.dx, 0.5),
        reason: '不是无限往左右滑，硬边界必须锁死');

    // 再一路拖到左侧屏幕外，右侧鼓起收回、左侧对称鼓起
    await gesture.moveTo(const Offset(-300, -120));
    await tester.pump();
    final left = tester.getRect(find.byKey(const ValueKey('nav-active-spot')));
    expect(left.width, closeTo(64, 0.5));
    expect(left.left, lessThan(5.5), reason: '左侧拖动同样可以直接到最边');
    expect(left.left, greaterThanOrEqualTo(3.5), reason: '绝不飞出屏幕');
    expect(left.center.dx, lessThan(50));
    painter = tester.widget<CustomPaint>(
        find.byKey(const ValueKey('nav-bump-outline'))).painter;
    // ignore: avoid_dynamic_calls
    final extLeft = (painter as dynamic).edgeExtendLeft as double;
    expect(extLeft, greaterThan(27), reason: '胶囊左端应全部鼓起');
    expect(extLeft, lessThanOrEqualTo(28.5), reason: '鼓起量不得超过原有安全边');
    expect(28 - extLeft, greaterThanOrEqualTo(-0.5), reason: '胶囊不能越出屏幕');
    expect(left.left, greaterThanOrEqualTo(28 - extLeft + 3.5),
        reason: '圆盘应被鼓起的胶囊端完整包住');

    // 回到极右松手：吸附到最右节点，并重新留出与胶囊端的距离
    await gesture.moveTo(Offset(900, spot.center.dy));
    await tester.pump();
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    final settled = tester.getRect(find.byKey(const ValueKey('nav-active-spot')));
    expect(settled.center.dx,
        closeTo(tester.getRect(find.byKey(const ValueKey('nav-parent-account'))).center.dx, 1.5),
        reason: '松手应吸附到最右节点');
    expect(settled.right, lessThanOrEqualTo(28 + 334 - 10),
        reason: '吸附后圆盘应与胶囊端留出明显距离，不顶端头');
    expect(settled.right, lessThanOrEqualTo(390 - 38),
        reason: '吸附后圆盘离屏幕边恢复安全距离');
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
    expect(moved.width, closeTo(64, 0.5));
    expect(moved.height, closeTo(64, 0.5));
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

  testWidgets('五项严格等距，按下后其余按钮等距离向外让位', (tester) async {
    await setup(tester);
    final bar = tester.getRect(find.byType(QNavBar));
    // 基础槽位：两端各留 12 + 39，中间严格等距
    const edge = 12.0 + 32.0;
    final base = List<double>.generate(navParents.length,
        (i) => bar.left + 28 + edge + (334 - edge * 2) * i / (navParents.length - 1));
    for (var i = 1; i < base.length; i++) {
      expect(base[i] - base[i - 1], closeTo(61.5, 0.5),
          reason: '五个基础槽位必须严格等距');
    }
    List<double> centers() => navParents
        .map((id) => tester.getRect(find.byKey(ValueKey('nav-parent-$id'))).center.dx)
        .toList();

    // 按下最左「搜索」：其余四项统一向右让开 5px，选中项原位不动并与圆盘同心
    await tester.tap(find.byKey(const ValueKey('nav-parent-search')));
    await tester.pumpAndSettle();
    final onSearch = centers();
    expect(onSearch[0], closeTo(base[0], 1.0), reason: '选中项不应移动');
    for (var i = 1; i < base.length; i++) {
      expect(onSearch[i] - base[i], closeTo(5.0, 1.0),
          reason: '${navParents[i]} 应等距离往旁边缩 5px');
    }
    final spot = tester.getRect(find.byKey(const ValueKey('nav-active-spot')));
    expect(spot.center.dx, closeTo(onSearch[0], 1.5), reason: '圆盘与选中项保持同心');

    // 按下最右「个人」：其余四项统一向左让开 5px
    await tester.tap(find.byKey(const ValueKey('nav-parent-account')));
    await tester.pumpAndSettle();
    final onAccount = centers();
    expect(onAccount[4], closeTo(base[4], 1.0));
    for (var i = 0; i < 4; i++) {
      expect(onAccount[i] - base[i], closeTo(-5.0, 1.0),
          reason: '${navParents[i]} 应等距离往旁边缩 5px');
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('连体画布铺满整屏，推到两端时端头鼓起与圆盘同心贴合无截断', (tester) async {
    await setup(tester);
    final outline = tester.getRect(find.byKey(const ValueKey('nav-main-position')));
    expect(outline.left, closeTo(0, 0.5), reason: '画布必须铺满屏幕左边，不能内缩裁切');
    expect(outline.right, closeTo(390, 0.5), reason: '画布必须铺满屏幕右边');

    final spot = tester.getRect(find.byKey(const ValueKey('nav-active-spot')));
    final gesture = await tester.createGesture();
    await gesture.down(spot.center);
    await tester.pump();
    await gesture.moveTo(Offset(900, spot.center.dy + 260));
    await tester.pump();
    final right = tester.getRect(find.byKey(const ValueKey('nav-active-spot')));
    var painter = tester.widget<CustomPaint>(
        find.byKey(const ValueKey('nav-bump-outline'))).painter;
    // ignore: avoid_dynamic_calls
    expect((painter as dynamic).squeezeRight as double, closeTo(1.0, 0.01),
        reason: '右端应完全挤压贴合圆盘');
    // ignore: avoid_dynamic_calls
    expect((painter as dynamic).centerX as double, closeTo(right.center.dx, 0.5),
        reason: '端头弧圆心应与圆盘同心');
    expect(right.right, lessThanOrEqualTo(390 - 3.5), reason: '圆盘不得越出屏幕');

    await gesture.moveTo(const Offset(-300, -120));
    await tester.pump();
    final left = tester.getRect(find.byKey(const ValueKey('nav-active-spot')));
    painter = tester.widget<CustomPaint>(
        find.byKey(const ValueKey('nav-bump-outline'))).painter;
    // ignore: avoid_dynamic_calls
    expect((painter as dynamic).squeezeLeft as double, closeTo(1.0, 0.01),
        reason: '左端应完全挤压贴合圆盘');
    // ignore: avoid_dynamic_calls
    expect((painter as dynamic).centerX as double, closeTo(left.center.dx, 0.5),
        reason: '端头弧圆心应与圆盘同心');
    expect(left.left, greaterThanOrEqualTo(3.5), reason: '圆盘不得越出屏幕');
    expect(tester.takeException(), isNull);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/layout.dart';
import 'package:qinglight/main.dart';
import 'package:qinglight/nav_bar.dart';
import 'package:qinglight/store.dart';
import 'package:qinglight/version.dart';

/// 2.31.15：底栏圆盘缩小、三种布局下每个工具按住跟手拖动并落回本类最近槽位、
/// 拖动完成不再弹出「已调整顺序」提示。
void main() {
  Future<void> setup(WidgetTester tester, {String mode = layoutGrid}) async {
    // 仅使用内存态隔离顺序与布局，不调用 Store.init() 读写磁盘，
    // 避免把真实运行数据带入测试导致初始化挂起或污染后续用例。
    Store.set('toolOrder', null);
    Store.set('layout', mode);
    tester.binding.window.physicalSizeTestValue = const Size(390, 844);
    tester.binding.window.devicePixelRatioTestValue = 1.0;
    addTearDown(() {
      tester.binding.window.clearPhysicalSizeTestValue();
      tester.binding.window.clearDevicePixelRatioTestValue();
      Store.set('toolOrder', null);
      Store.set('layout', null);
    });
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
  }

  test('版本号递增到 2.31.15 / 73，第二位仍固定为 31', () {
    expect(appVersion, '2.31.15');
    expect(appBuild, 73);
    expect(appDisplayVersion, 'alpha 2.31.15');
    expect(appVersion.split('.')[1], '31');
  });

  testWidgets('底栏黄色圆盘缩小为 64 正圆，拖动全程不变形', (tester) async {
    await setup(tester);
    final spot = tester.getRect(find.byKey(const ValueKey('nav-active-spot')));
    expect(spot.width, closeTo(64, 0.5));
    expect(spot.height, closeTo(64, 0.5));
    final gesture = await tester.createGesture();
    await gesture.down(spot.center);
    await tester.pump();
    await gesture.moveBy(const Offset(52, 180));
    await tester.pump();
    final moved = tester.getRect(find.byKey(const ValueKey('nav-active-spot')));
    expect(moved.width, closeTo(64, 0.5));
    expect(moved.height, closeTo(64, 0.5));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 600));
    final after = tester.getRect(find.byKey(const ValueKey('nav-active-spot')));
    expect(after.width, closeTo(64, 0.5));
    expect(after.height, closeTo(64, 0.5));
    expect(tester.takeException(), isNull);
  });

  for (final mode in [layoutGrid, layoutCapsule, layoutTwoCol]) {
    testWidgets('$mode：按住任一工具浮起跟手，松手落回本类最近位置且不弹提示', (tester) async {
      await setup(tester, mode: mode);
      final target = find.text('JSON 格式化').first;
      await tester.ensureVisible(target);
      await tester.pump();
      final center = tester.getCenter(target);
      final gesture = await tester.createGesture();
      await gesture.down(center);
      await tester.pump(const Duration(milliseconds: 650));
      // 胶囊为单列纵向排列，跨槽与跟手都走 Y 轴；网格/双列走水平格位。
      final isCapsule = mode == layoutCapsule;
      await gesture.moveBy(isCapsule ? const Offset(0, 78) : const Offset(48, 24));
      await tester.pump();
      final floating = find.byKey(const ValueKey('tool-drag-floating'));
      expect(floating, findsOneWidget, reason: '按住后应浮起跟手卡片');
      final firstPos = tester.getRect(floating).center;
      await gesture.moveBy(isCapsule ? const Offset(0, 40) : const Offset(60, 0));
      await tester.pump();
      final secondPos = tester.getRect(floating).center;
      if (isCapsule) {
        expect(secondPos.dy, greaterThan(firstPos.dy + 30),
            reason: '浮起卡片必须跟随手指实时移动');
      } else {
        expect(secondPos.dx, greaterThan(firstPos.dx + 40),
            reason: '浮起卡片必须跟随手指实时移动');
      }
      await gesture.up();
      await tester.pump();
      expect(floating, findsNothing, reason: '松手后浮起层消失，卡片落回最近槽位');
      final saved = Store.get<dynamic>('toolOrder', []);
      expect(saved, isA<List>());
      expect((saved as List).isNotEmpty, true, reason: '落位后应持久化本类顺序');
      expect(find.textContaining('已调整'), findsNothing,
          reason: '拖动排序不再弹出提示');
      expect(tester.takeException(), isNull);
    });
  }
}

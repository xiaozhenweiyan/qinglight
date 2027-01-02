import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/account_page.dart';
import 'package:qinglight/draw_icon.dart';
import 'package:qinglight/main.dart';
import 'package:qinglight/nav_bar.dart';
import 'package:qinglight/settings_page.dart';

/// 2.30：底部导航从四项改为五项（搜索 / 冲浪 / 工具 / 设置 / 个人），
/// 参考 Telegram 布局；冷启动默认工具页，切后台再回来保持当前页。
void main() {
  Future<void> tapNav(WidgetTester tester, String label) async {
    final key = {
      '搜索': 'nav-parent-search',
      '冲浪': 'nav-parent-surf',
      '工具': 'nav-parent-tools',
      '设置': 'nav-parent-settings',
      '个人': 'nav-parent-account',
    }[label]!;
    await tester.tap(find.byKey(ValueKey(key)));
    await tester.pump(const Duration(milliseconds: 480));
  }

  testWidgets('五项导航顺序、图标与标签符合 Telegram 风格', (tester) async {
    expect(navParents, ['search', 'surf', 'tools', 'settings', 'account']);
    expect(navLabels['search'], '搜索');
    expect(navLabels['surf'], '冲浪');
    expect(navLabels['tools'], '工具');
    expect(navLabels['settings'], '设置');
    expect(navLabels['account'], '个人');
    expect(navIcons['account'], 'user');

    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    for (final id in navParents) {
      expect(find.byKey(ValueKey('nav-parent-$id')), findsOneWidget, reason: '底栏应显示「${navLabels[id]}」');
    }
    // 连体鼓包轮廓 + 主题高亮圆盘 + 唯一描边动画图标
    expect(find.byType(QDrawIcon), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-bump-outline')), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-active-spot')), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-active-bulge')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('连体鼓包轮廓与高亮盘同步滑动，选中图标文字明显大于未选中', (tester) async {
    tester.binding.window.physicalSizeTestValue = const Size(390, 844);
    tester.binding.window.devicePixelRatioTestValue = 1.0;
    addTearDown(() {
      tester.binding.window.clearPhysicalSizeTestValue();
      tester.binding.window.clearDevicePixelRatioTestValue();
    });
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    for (final id in navParents) {
      if (id == 'tools') continue;
      await tapNav(tester, navLabels[id]!);
      await tester.pump(const Duration(milliseconds: 600));
      final idx = navParents.indexOf(id);
      final bar = tester.getRect(find.byType(QNavBar));
      final outline = tester.getRect(find.byKey(const ValueKey('nav-main-position')));
      final spot = tester.getRect(find.byKey(const ValueKey('nav-active-spot')));
      final iconFinder = find.byKey(ValueKey('nav-draw-$id'));
      final icon = tester.getRect(iconFinder);
      final label = find.byKey(ValueKey('nav-parent-$id'));
      final labelRect = tester.getRect(label);
      final cell = (bar.width - 48) / navParents.length;
      final cellCenterX = bar.left + 24 + idx * cell + cell / 2;
      expect(spot.center.dx, closeTo(cellCenterX, 1.0), reason: '$id 圆盘水平未对齐');
      expect(spot.center.dx, closeTo(icon.center.dx, 1.0), reason: '$id 圆盘与图标水平未对齐');
      expect(spot.center.dy, closeTo((icon.top + labelRect.bottom) / 2, 2.0),
          reason: '$id 圆盘与图标+文字整体垂直未对齐');
      // 圆盘与连体鼓包上下都顶出 54 高胶囊主体，形成被撑开的挤压轮廓
      final capsuleTop = outline.center.dy - 27;
      final capsuleBottom = outline.center.dy + 27;
      expect(spot.top, lessThan(capsuleTop), reason: '$id 圆盘应向上顶出胶囊');
      expect(spot.bottom, greaterThan(capsuleBottom), reason: '$id 圆盘应向下顶出胶囊');
      expect(outline.height, 80);
      expect(spot.height, 70);
      expect(tester.widget<QDrawIcon>(iconFinder).size, 27);
      expect(tester.widget<Text>(label).style!.fontSize, 11.5);
      // 未选中的图标与文字明显小于选中项
      for (final other in navParents) {
        if (other == id) continue;
        // ignore: avoid_dynamic_calls
        final otherSize = (tester.widget(find.byKey(ValueKey('nav-off-$other'))) as dynamic).size as double;
        expect(otherSize, lessThan(27));
        final otherLabel = tester.widget<Text>(find.byKey(ValueKey('nav-parent-$other')));
        expect(otherLabel.style!.fontSize, lessThan(11.5));
      }
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('个人页设置入口与底栏设置入口都可进入 Telegram 式设置页', (tester) async {
    tester.binding.window.physicalSizeTestValue = const Size(390, 844);
    tester.binding.window.devicePixelRatioTestValue = 1.0;
    addTearDown(() {
      tester.binding.window.clearPhysicalSizeTestValue();
      tester.binding.window.clearDevicePixelRatioTestValue();
    });
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    // 底栏设置直达
    await tapNav(tester, '设置');
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(find.text('检查更新'), findsOneWidget);
    // 个人页标题栏齿轮与资料页设置入口
    await tapNav(tester, '个人');
    expect(find.byType(AccountPage), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('account-open-settings')));
    await tester.pump(const Duration(milliseconds: 480));
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(find.text('主题颜色'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('冷启动默认工具页；切后台再回来不回工具；大退重进回工具', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    expect(find.text('全部工具'), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-parent-tools')), findsOneWidget);

    // 进入个人页后模拟切后台再回前台：必须留在个人页
    await tapNav(tester, '个人');
    expect(find.byType(AccountPage), findsOneWidget);
    final appState = tester.state<State<QingLightApp>>(find.byType(QingLightApp));
    // ignore: avoid_dynamic_calls
    (appState as dynamic).didChangeAppLifecycleState(AppLifecycleState.paused);
    // ignore: avoid_dynamic_calls
    (appState as dynamic).didChangeAppLifecycleState(AppLifecycleState.resumed);
    await tester.pump();
    expect(find.byType(AccountPage), findsOneWidget);

    // 大退重进（重新创建根 State）：默认回到工具页
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    expect(find.text('全部工具'), findsOneWidget);
    expect(find.byType(AccountPage), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('五项间切换与工具子菜单在 390px 下无溢出', (tester) async {
    tester.binding.window.physicalSizeTestValue = const Size(390, 844);
    tester.binding.window.devicePixelRatioTestValue = 1.0;
    addTearDown(() {
      tester.binding.window.clearPhysicalSizeTestValue();
      tester.binding.window.clearDevicePixelRatioTestValue();
    });
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    for (final label in ['搜索', '冲浪', '工具', '设置', '个人', '工具']) {
      await tapNav(tester, label);
    }
    // 切回工具父节点时，子菜单自动展开并悬浮在「工具」上方
    final bar = tester.getRect(find.byType(QNavBar));
    expect(find.byKey(const ValueKey('nav-child-tools')), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-child-recent')), findsOneWidget);
    final submenu = tester.getRect(find.byKey(const ValueKey('nav-submenu-position')));
    expect(submenu.center.dx, closeTo(bar.center.dx, 2));
    expect(tester.takeException(), isNull);
  });
}

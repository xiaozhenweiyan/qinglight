import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/account.dart';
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

  testWidgets('连体鼓包与高亮盘、SVG 图标严格同心，选中无文字、未选中有文字且边缘不截断', (tester) async {
    tester.binding.window.physicalSizeTestValue = const Size(390, 844);
    tester.binding.window.devicePixelRatioTestValue = 1.0;
    addTearDown(() {
      tester.binding.window.clearPhysicalSizeTestValue();
      tester.binding.window.clearDevicePixelRatioTestValue();
    });
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    const navEdge = 28.0;
    const bumpSize = 72.0;
    const spotSize = 72.0;
    final safe = bumpSize / 2 + 12; // 吸附态圆盘与胶囊端保留安全距离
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
      final item = find.byKey(ValueKey('nav-parent-$id'));
      final width = bar.width - navEdge * 2;
      final cell = width / navParents.length;
      final ideal = idx * cell + cell / 2;
      final slotCenter = bar.left + navEdge + ideal.clamp(safe, width - safe);
      expect(spot.center.dx, closeTo(slotCenter, 1.0), reason: '$id 圆盘水平未对齐槽位');
      expect(spot.center.dx, closeTo(icon.center.dx, 1.0), reason: '$id 圆盘与图标水平未对齐');
      expect(spot.center.dx, closeTo(tester.getRect(item).center.dx, 1.0), reason: '$id 圆盘与节点未对齐');
      expect(spot.center.dy, closeTo(icon.center.dy, 2.0), reason: '$id 圆盘与图标垂直未对齐');
      // 圆形鼓包上下顶出 50 高胶囊主体，左右完整落在胶囊范围内（不截断）
      expect(outline.height, bumpSize);
      expect(spot.height, spotSize);
      expect(spot.left, greaterThanOrEqualTo(bar.left + navEdge - 0.5), reason: '$id 圆盘左侧被截断');
      expect(spot.right, lessThanOrEqualTo(bar.right - navEdge + 0.5), reason: '$id 圆盘右侧被截断');
      expect(tester.widget<QDrawIcon>(iconFinder).size, 28);
      // 选中的一项只显示 SVG 不显示中文，其余四项保留中文标签
      expect(find.descendant(of: find.byKey(ValueKey('nav-parent-$id')),
          matching: find.byType(Text)), findsNothing);
      expect(find.descendant(of: find.byKey(const ValueKey('nav-main-position')),
          matching: find.byType(Text)), findsNWidgets(4));
      for (final other in navParents) {
        if (other == id) continue;
        expect(find.byKey(ValueKey('nav-label-$other')), findsOneWidget);
      }
      // 未选中的图标明显更小
      for (final other in navParents) {
        if (other == id) continue;
        // ignore: avoid_dynamic_calls
        final otherSize = (tester.widget(find.byKey(ValueKey('nav-off-$other'))) as dynamic).size as double;
        expect(otherSize, lessThan(28));
      }
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('设置页账号入口与个人页设置入口走同一套页面切换', (tester) async {
    tester.binding.window.physicalSizeTestValue = const Size(390, 844);
    tester.binding.window.devicePixelRatioTestValue = 1.0;
    addTearDown(() {
      tester.binding.window.clearPhysicalSizeTestValue();
      tester.binding.window.clearDevicePixelRatioTestValue();
    });
    final prevAccount = AccountStore.current.value;
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    // 底栏设置直达
    await tapNav(tester, '设置');
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(find.text('检查更新'), findsOneWidget);
    // 设置页点击账号 -> 直接切到个人导航页，不是单独滑入层
    await tester.tap(find.byKey(const ValueKey('settings-open-account')));
    await tester.pump(const Duration(milliseconds: 480));
    expect(find.byType(AccountPage), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-parent-account')), findsOneWidget);
    expect(find.text('个人'), findsOneWidget);
    // 登录后资料页设置入口 -> 同一设置页
    AccountStore.register(username: 'navtestuser', password: '123456', nickname: '导航测试');
    await tester.pump();
    expect(find.byKey(const ValueKey('account-settings-entry')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('account-settings-entry')));
    await tester.pump(const Duration(milliseconds: 480));
    expect(find.byType(SettingsPage), findsOneWidget);
    expect(find.text('主题颜色'), findsOneWidget);
    AccountStore.current.value = prevAccount;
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

  testWidgets('按住黄色圆盘无节点拖动、实时挤压变形，松手吸附最近节点', (tester) async {
    tester.binding.window.physicalSizeTestValue = const Size(390, 844);
    tester.binding.window.devicePixelRatioTestValue = 1.0;
    addTearDown(() {
      tester.binding.window.clearPhysicalSizeTestValue();
      tester.binding.window.clearDevicePixelRatioTestValue();
    });
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    final spotBefore = tester.getRect(find.byKey(const ValueKey('nav-active-spot')));
    final gesture = await tester.createGesture();
    await gesture.down(spotBefore.center);
    await tester.pump();
    // 不跨节点，拖到「工具」与「设置」之间靠近设置的位置
    await gesture.moveTo(spotBefore.center + const Offset(44, 0));
    await tester.pump();
    final spotDragging = tester.getRect(find.byKey(const ValueKey('nav-active-spot')));
    expect(spotDragging.center.dx, greaterThan(spotBefore.center.dx + 30),
        reason: '黄色圆盘应实时跟随手指无节点移动');
    expect(spotDragging.width, closeTo(72, 0.5), reason: '拖动时圆盘必须保持正圆，不得变椭圆');
    expect(find.byType(SettingsPage), findsOneWidget, reason: '拖动跨过槽位时页面应实时跟随移动');
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    final spotAfter = tester.getRect(find.byKey(const ValueKey('nav-active-spot')));
    expect(find.byType(SettingsPage), findsOneWidget, reason: '松手应吸附并切到最近的设置页');
    // 吸附到「设置」槽位中心，与设置图标严格同心
    expect(spotAfter.center.dx,
        closeTo(tester.getRect(find.byKey(const ValueKey('nav-parent-settings'))).center.dx, 1.5),
        reason: '松手后应自动吸附到最近节点');
    expect(spotAfter.width, closeTo(72, 0.5), reason: '圆盘始终为正圆');
    expect(tester.takeException(), isNull);
  });

  testWidgets('黄色圆盘回弹利落，不拖尾', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    final navState = tester.state(find.byType(QNavBar));
    // ignore: avoid_dynamic_calls
    expect((navState as dynamic).spotDuration, const Duration(milliseconds: 90));
    expect(tester.takeException(), isNull);
  });

  testWidgets('个人页只虚化自己的山水背景，顶部标题清晰不被虚化', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tapNav(tester, '个人');
    expect(find.byType(AccountPage), findsOneWidget);
    expect(find.text('个人'), findsOneWidget);
    expect(find.descendant(of: find.byType(AccountPage),
        matching: find.byType(BackdropFilter)), findsNothing);
    expect(find.descendant(of: find.byType(AccountPage),
        matching: find.byType(ImageFiltered)), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('工具「更多」弹层自绘无异常黄色文字下划线', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tester.ensureVisible(find.text('更多').first);
    await tester.tap(find.text('更多').first);
    await tester.pump();
    expect(find.byType(Dialog), findsNothing);
    expect(find.byKey(const ValueKey('group-sheet-card')), findsOneWidget);
    for (final t in tester.widgetList<Text>(find.descendant(
        of: find.byKey(const ValueKey('group-sheet-card')),
        matching: find.byType(Text)))) {
      expect(t.style?.decoration == TextDecoration.underline, isFalse,
          reason: '「${t.data}」不应带异常下划线');
    }
    expect(tester.takeException(), isNull);
  });
}

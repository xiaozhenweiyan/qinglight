import 'dart:math' as math;
import 'dart:ui' show Canvas, PictureRecorder;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';
import 'package:qinglight/accent_picker.dart';
import 'package:qinglight/account.dart';
import 'package:qinglight/account_page.dart';
import 'package:qinglight/align.dart';
import 'package:qinglight/draw_icon.dart';
import 'package:qinglight/glass.dart';
import 'package:qinglight/grid_bg.dart';
import 'package:qinglight/icons.dart';
import 'package:qinglight/layout.dart';
import 'package:qinglight/recent.dart';
import 'package:qinglight/main.dart';
import 'package:qinglight/molecule.dart';
import 'package:qinglight/motion.dart';
import 'package:qinglight/nav_bar.dart';
import 'package:qinglight/notes_app.dart';
import 'package:qinglight/panels.dart';
import 'package:qinglight/registry.dart';
import 'package:qinglight/settings_page.dart';
import 'package:qinglight/store.dart';
import 'package:qinglight/surf.dart';
import 'package:qinglight/theme.dart';
import 'package:qinglight/tool_bundle.dart';
import 'package:qinglight/tools.dart';
import 'package:qinglight/update.dart';
import 'package:qinglight/update_dialog.dart';
import 'package:qinglight/version.dart';
import 'package:qinglight/widgets.dart';

const Map<String, String> _navKeys = {
  '工具': 'nav-parent-tools',
  '搜索': 'nav-parent-search',
  '冲浪': 'nav-parent-surf',
  '设置': 'nav-parent-settings',
  '个人': 'nav-parent-account',
};

Future<void> tapNav(WidgetTester tester, String label) async {
  final target = find.byKey(ValueKey(_navKeys[label]!));
  expect(target, findsOneWidget, reason: '导航栏应显示「$label」');
  await tester.tap(target);
  await tester.pump(const Duration(milliseconds: 480));
}

/// 通过 Navigator 触发真实系统返回路径，而不是直接调用 onWillPop。
/// 这样能验证 WillPopScope 确实注册到了 MaterialApp 内的根路由上。
Future<void> systemBack(WidgetTester tester) async {
  final nav = Navigator.of(
    tester.element(find.byType(Scaffold).first),
    rootNavigator: true,
  );
  await nav.maybePop();
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> tapTool(WidgetTester tester, String name) async {
  final finder = find.text(name).first;
  final state = Scrollable.of(tester.element(finder))!;
  for (int attempt = 0; attempt < 6; attempt++) {
    final box = tester.renderObject<RenderBox>(finder);
    final center = box.localToGlobal(box.size.center(Offset.zero));
    final viewportTop = tester.getRect(find.byWidget(state.widget)).top;
    final viewportCenter = viewportTop + state.position.viewportDimension / 2;
    state.position.jumpTo(state.position.pixels + center.dy - viewportCenter);
    // 结束可能残留的滚动模拟，保证点击坐标与绘制位置一致
    if (state.position is ScrollPositionWithSingleContext) {
      (state.position as ScrollPositionWithSingleContext).goIdle();
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    final hit = tester.hitTestOnBinding(tester.getCenter(finder)).path;
    if (hit.any((e) => e.target == tester.renderObject<RenderBox>(finder))) break;
  }
  await tester.tap(finder);
  for (int i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// 在极简地址栏中输入网址并提交，走真实输入路径。
Future<void> openSurfUrl(WidgetTester tester, String url) async {
  final addr = find.descendant(of: find.byType(SurfPage), matching: find.byType(TextField));
  await tester.enterText(addr, url);
  await tester.testTextInput.receiveAction(TextInputAction.done);
  await tester.pump();
}

void main() {
  if (toolRegistry.all.isEmpty) registerBuiltInTools(toolRegistry);

  setUp(() {
    final w = TestWidgetsFlutterBinding.ensureInitialized();
    w.window.physicalSizeTestValue = const Size(390, 844);
    w.window.devicePixelRatioTestValue = 1.0;
    Store.set('layout', layoutGrid);
    Store.set('accent', 'orange');
    Store.set('customAccent', 0xFFFF9F4A);
    Store.set('reduce', false);
    Store.set('dark', null);
    Store.set('darkMode', 0);
    QMotion.reduce.value = false;
    if (toolRegistry.all.isEmpty) registerBuiltInTools(toolRegistry);
    addTearDown(() {
      QMotion.reduce.value = false;
      w.window.clearPhysicalSizeTestValue();
      w.window.clearDevicePixelRatioTestValue();
    });
  });

  testWidgets('icons parse cleanly', (tester) async {
    for (final k in P.keys) iconPath(k);
    for (final k in P_EXTRA.keys) iconPath(k);
    iconPath('search');
  });

  testWidgets('glass chip text is vertically centered', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump(const Duration(milliseconds: 60));
    final label = find.text('1766769312');
    final btn = find.ancestor(
      of: label,
      matching: find.byWidgetPredicate((w) => w.runtimeType.toString() == 'QGlassButton'),
    );
    expect(btn, findsOneWidget);
    final b = tester.getRect(btn.first);
    final t = tester.getRect(label.first);
    expect((t.center.dy - b.center.dy).abs(), lessThan(2.5));
  });

  testWidgets('app boots and switches parent tabs', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('轻light'), findsWidgets);
    expect(find.text('粘贴点什么'), findsOneWidget);
    for (final label in ['搜索', '冲浪', '设置', '工具']) {
      await tapNav(tester, label);
    }
    expect(find.text('粘贴点什么'), findsOneWidget);
  });

  testWidgets('search suggestion chips are compact and in one wrap', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tapNav(tester, '搜索');
    expect(find.byType(QChipButton), findsNWidgets(6));
    final chipFinder = find.byType(QChipButton);
    final chips = List.generate(chipFinder.evaluate().length, (i) => tester.getRect(chipFinder.at(i)));
    expect(chips.every((r) => r.height <= 40), true);
    final firstY = chips.first.top;
    expect(chips.where((r) => (r.top - firstY).abs() < 1).length, greaterThanOrEqualTo(3));
    await tester.tap(find.text('JSON').first);
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.text('找到 1 个工具'), findsOneWidget);
  });

  testWidgets('tools home shows only catalog, no recent section', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    expect(find.text('全部工具'), findsOneWidget);
    expect(find.text('最近使用'), findsNothing);
  });

  testWidgets('tools submenu holds recent while surf is third parent', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    // 冲浪是下方导航第三个父节点，不再藏在工具子节点里
    expect(find.byKey(const ValueKey('nav-parent-surf')), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-child-recent')), findsNothing);
    final nav = find.byType(QNavBar);
    await tester.tap(find.descendant(of: nav, matching: find.byType(QDrawIcon)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('nav-child-tools')), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-child-recent')), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-child-surf')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('nav-child-recent')));
    await tester.pump(const Duration(milliseconds: 480));
    expect(find.byType(RecentPage), findsOneWidget);
    expect(find.text('最近使用'), findsOneWidget);
    await tapNav(tester, '冲浪');
    expect(find.byType(SurfPage), findsOneWidget);
    expect(find.text('搜索或输入网址'), findsOneWidget);
    expect(find.byKey(const ValueKey('surf-water-molecule')), findsOneWidget);
  });

  testWidgets('surf page is minimal with one centered address bar and water molecule', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tapNav(tester, '冲浪');
    await tester.pump(const Duration(milliseconds: 300));
    final addr = find.descendant(of: find.byType(SurfPage), matching: find.byType(TextField));
    final field = find.ancestor(of: addr, matching: find.byType(Container)).last;
    final r = tester.getRect(field);
    expect(r.left, greaterThanOrEqualTo(8));
    expect(r.right, lessThanOrEqualTo(390 - 8));
    final mol = find.byKey(const ValueKey('surf-water-molecule'));
    expect(mol, findsOneWidget);
    final mr = tester.getRect(mol);
    expect(((mr.left + mr.right) / 2 - 195).abs(), lessThan(1));
    // 不再出现搜索分类、个人收藏、纯净模式等冗余按钮
    for (final label in ['全部', '图片', '视频', '地图', '个人收藏', '最近使用', '开始纯净浏览']) {
      expect(find.text(label), findsNothing);
    }
  });

  testWidgets('grid background is plain without flowing waves in both themes', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    expect(find.byType(QGridBackground), findsOneWidget);
    expect(find.descendant(of: find.byType(QGridBackground), matching: find.byType(CustomPaint)), findsNothing);
    expect((tester.state(find.byType(QGridBackground)) as dynamic).isFlowing, false);
    // 3D 透视画师在深/浅两种主题与不同相位下均可正常绘制
    for (final pal in [QPalette.light, QPalette.darkP]) {
      for (final phase in [0.0, 0.25, 0.5, 0.75]) {
        final recorder = PictureRecorder();
        QGridPainter(p: pal, phase: phase)
            .paint(Canvas(recorder), const Size(390, 844));
        recorder.endRecording().dispose();
      }
    }
    await tapNav(tester, '设置');
    await tester.drag(find.byType(ListView).first, const Offset(0, -260));
    await tester.pump();
    await tester.tap(find.text('外观模式').first);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(QGridBackground), findsOneWidget);
    expect((tester.state(find.byType(QGridBackground)) as dynamic).isFlowing, false);
    await tester.ensureVisible(find.text('减少动态效果'));
    await tester.pump();
    await tester.tap(find.text('减少动态效果'));
    await tester.pump();
    expect((tester.state(find.byType(QGridBackground)) as dynamic).isFlowing, false);
  });

  testWidgets('text selection menu uses Chinese labels', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    final ctx = tester.element(find.byType(Scaffold).first);
    final loc = MaterialLocalizations.of(ctx);
    expect(loc.copyButtonLabel, '复制');
    expect(loc.cutButtonLabel, '剪切');
    expect(loc.pasteButtonLabel, '粘贴');
  });

  testWidgets('keyboard does not resize root scaffold', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
    expect(scaffold.resizeToAvoidBottomInset, false);
  });

  testWidgets('soft demo preview is removed from settings', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tapNav(tester, '设置');
    expect(find.text('柔和界面预览'), findsNothing);
    expect(find.text('测试'), findsNothing);
  });

  testWidgets('every tool is categorized and headers appear in every layout', (tester) async {
    expect(toolRegistry.all.length, greaterThanOrEqualTo(25));
    expect(toolRegistry.groups, ['日常', '文本', '编码', '时间', '计算', '设计', '效率']);
    for (final t in toolRegistry.all) {
      expect(toolRegistry.groups, contains(t.group));
    }
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    for (final g in toolRegistry.groups) {
      expect(find.text(g), findsWidgets);
    }
    for (final mode in [layoutGrid, layoutCapsule, layoutTwoCol]) {
      Store.set('layout', mode);
      QMotion.reduce.value = false;
      await tester.pumpWidget(const QingLightApp());
      await tester.pump();
      for (final g in toolRegistry.groups) {
        expect(find.text(g), findsWidgets, reason: '$mode 应显示分类「$g」');
      }
    }
  });

  test('everyday tool helpers compute correct results', () {
    expect(calcExpr('(12 + 8) * 3 / 4'), '15');
    expect(reverseText('轻light'), 'thgil轻');
    expect(cleanLines(' a \n\n b '), 'a\nb');
    expect(dedupeLines('a\nb\na'), 'a\nb');
    expect(textToHex('Hi'), '48 69');
    expect(hexToText('48 69'), 'Hi');
    expect(toMorse('SOS'), '... --- ...');
    expect(fromMorse('... --- ...'), 'SOS');
    expect(percentRatio('200 50'), '25%');
    expect(percentOf('200 50'), '100');
    expect(percentGrowth('200 250'), '25%');
    expect(kmToMile('10'), '6.21371 英里');
    expect(kgToJin('3'), '6 斤');
    expect(splitBill('235.5 3'), '每人 ¥78.50 · 3 人合计 ¥235.50');
    expect(complementColor('#000000'), '#FFFFFF · rgb(255, 255, 255)');
    expect(dateDays('2026-01-01, 2026-01-11'), '相隔 10 天 · 约 1.4 周');
    expect(randomPick('只此一项'), '只此一项');
  });

  testWidgets('new everyday tools run through declarative forms', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tapTool(tester, '计算器');
    await tester.enterText(find.byType(TextField).first, '(12 + 8) * 3 / 4');
    await tester.pump();
    expect(find.text('15'), findsWidgets);
    await systemBack(tester);
    expect(find.byType(ToolSheet), findsNothing);

    await tapTool(tester, 'AA 分账');
    await tester.enterText(find.byType(TextField).first, '235.5');
    await tester.pump();
    await tester.tap(find.descendant(of: find.byType(ToolSheet), matching: find.text('计算')).last);
    await tester.pump();
    expect(find.textContaining('每人 ¥78.50'), findsWidgets);
    // 人数改为 4 人，滚轮生效后人均立即更新
    final peopleWheel = tester.widget<ListWheelScrollView>(find.descendant(
      of: find.byKey(const ValueKey('split-people-wheel')),
      matching: find.byType(ListWheelScrollView),
    ));
    (peopleWheel.controller! as FixedExtentScrollController).jumpToItem(3);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.textContaining('每人 ¥58.88'), findsWidgets);
  });

  test('update checker parses newer version and ignores current or older', () {
    final next = appBuild + 1;
    final newer = UpdateChecker.parse('{"versionCode":$next,"versionName":"next","apk":"qinglight-next.apk"}');
    expect(newer, isNotNull);
    expect(newer!.versionCode, next);
    expect(newer.versionName, 'next');
    expect(UpdateChecker.apkUrl(newer.apk), 'https://xiaozhenweiyan.github.io/qinglight/qinglight-next.apk');
    expect(UpdateChecker.parse('{"versionCode":$appBuild,"versionName":"$appVersion"}'), isNull);
    expect(UpdateChecker.parse('{"versionCode":8,"versionName":"1.0.7"}'), isNull);
  });

  testWidgets('settings exposes check for updates entry', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tapNav(tester, '设置');
    expect(find.text('检查更新'), findsOneWidget);
  });

  test('update checker parses release notes and github pages urls', () {
    final next = appBuild + 1;
    final info = UpdateChecker.parse(
      '{"versionCode":$next,"versionName":"alpha 2.01","apk":"qinglight-2.01.apk","notes":"新增启动自动检测更新"}',
    );
    expect(info, isNotNull);
    expect(info!.notes, '新增启动自动检测更新');
    expect(UpdateChecker.base, 'https://xiaozhenweiyan.github.io/qinglight');
    expect(UpdateChecker.metaUrl(), 'https://xiaozhenweiyan.github.io/qinglight/version.json');
  });

  testWidgets('startup update choice dialog shows notes and two choices', (tester) async {
    final info = UpdateInfo(
      versionCode: appBuild + 1,
      versionName: 'alpha 2.01',
      apk: 'qinglight-2.01.apk',
      notes: '新增启动自动检测与更新内容展示',
    );
    var chosen = 'none';
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (_) => UpdateChoiceDialog(
          info: info,
          p: QPalette.light,
          onUpdate: () => chosen = 'update',
          onLater: () => chosen = 'later',
        ),
      ),
    ));
    expect(find.text('发现新版本'), findsOneWidget);
    expect(find.text('alpha 2.01'), findsOneWidget);
    expect(find.text('新增启动自动检测与更新内容展示'), findsOneWidget);
    expect(find.text('稍后更新'), findsOneWidget);
    expect(find.text('立即更新'), findsOneWidget);
    await tester.tap(find.text('稍后更新'));
    expect(chosen, 'later');
    await tester.tap(find.text('立即更新'));
    expect(chosen, 'update');
  });

  testWidgets('system back returns to home then warns before exit', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    // WillPopScope 必须位于 MaterialApp 内的根路由上，否则返回键会直接退出
    expect(find.ancestor(of: find.byType(WillPopScope), matching: find.byType(MaterialApp)),
        findsOneWidget);
    await tapNav(tester, '设置');
    await systemBack(tester);
    expect(find.text('粘贴点什么'), findsOneWidget);
    expect(find.text('再次返回将退出轻light'), findsNothing);
    await systemBack(tester);
    expect(find.text('粘贴点什么'), findsOneWidget);
    expect(find.text('再次返回将退出轻light'), findsOneWidget);
  });

  testWidgets('system back closes tool page and child page step by step', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tapTool(tester, '计算器');
    expect(find.byType(ToolSheet), findsOneWidget);
    await systemBack(tester);
    expect(find.byType(ToolSheet), findsNothing);
    expect(find.text('轻light'), findsOneWidget);

    await tapNav(tester, '冲浪');
    await systemBack(tester);
    expect(find.text('轻light'), findsOneWidget);
  });

  testWidgets('open JSON tool and format without freezing', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tester.tap(find.text('JSON 格式化').first);
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('格式化'), findsOneWidget);
    await tester.tap(find.text('格式化'));
    await tester.pump(const Duration(milliseconds: 450));
    await tester.enterText(find.byType(TextField).first, '{"a":1}');
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.textContaining('"a": 1'), findsWidgets);
    await tester.tap(find.text('压缩'));
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.textContaining('{"a":1}'), findsWidgets);
  });

  testWidgets('glass light edge matches button outline', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(width: 300, height: 44,
            child: QGlassButton('clock', '时间戳', p: QPalette.darkP, minWidth: 0, height: 44)),
        ),
      ),
    ));
    await tester.pump();
    final btn = find.byWidgetPredicate((w) => w.runtimeType.toString() == 'QGlassButton');
    final paint = find.descendant(of: btn, matching: find.byType(CustomPaint)).first;
    final bRect = tester.getRect(btn.first);
    final pRect = tester.getRect(paint);
    expect((bRect.left - pRect.left).abs(), lessThan(0.5));
    expect((bRect.right - pRect.right).abs(), lessThan(0.5));
    expect((bRect.top - pRect.top).abs(), lessThan(0.5));
    expect((bRect.bottom - pRect.bottom).abs(), lessThan(0.5));
  });

  testWidgets('layout picker defaults to grid and visibly switches modes', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    Finder tiles(String name) => find.byWidgetPredicate((w) => w.runtimeType.toString() == name);
    expect(tiles('_GridTile'), findsNWidgets(toolRegistry.all.length));
    await tester.tap(find.text('网格').first);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('工具排列'), findsOneWidget);
    await tester.tap(find.text('胶囊').first);
    await tester.pump();
    await tester.tap(find.text('完成'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tiles('CapsuleButton'), findsNWidgets(toolRegistry.all.length));
    expect(tiles('_GridTile'), findsNothing);

    await tester.tap(find.text('胶囊').first);
    await tester.pump();
    await tester.tap(find.text('双列').first);
    await tester.pump();
    await tester.tap(find.text('完成'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tiles('_TwoColTile'), findsNWidgets(toolRegistry.all.length));
  });

  testWidgets('button highlight and grid waves removed; normal transitions kept', (tester) async {
    Store.set('reduce', true);
    QMotion.reduce.value = true;
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    final btnState = tester.state(find.byType(QGlassButton).first);
    final gridState = tester.state(find.byType(QGridBackground));
    expect((btnState as dynamic).isFlowing, false);
    expect((gridState as dynamic).isFlowing, false);
    final liquid = tester.widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((c) => c.painter)
        .whereType<QLiquidPainter>();
    expect(liquid.isNotEmpty, true);
    expect(liquid.every((p) => p.showHighlight == false), true);
    // 底部导航鼓包滑动动效在减少动效模式下关闭
    final navState = tester.state(find.byType(QNavBar));
    // ignore: avoid_dynamic_calls
    expect((navState as dynamic).spotDuration, Duration.zero);
    // 正常页面切换动画保留，且比此前更利落
    expect(tester.widget<AnimatedSwitcher>(find.byType(AnimatedSwitcher).first).duration,
        const Duration(milliseconds: 90));

    await tapNav(tester, '设置');
    expect(find.byType(SlideTransition), findsWidgets);

    QMotion.reduce.value = false;
    await tester.pump();
    await tapNav(tester, '工具');
    final liveBtn = tester.state(find.byType(QGlassButton).first);
    expect((liveBtn as dynamic).isFlowing, false);
    final liveGrid = tester.state(find.byType(QGridBackground));
    expect((liveGrid as dynamic).isFlowing, false);
    final liveLiquid = tester.widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((c) => c.painter)
        .whereType<QLiquidPainter>();
    expect(liveLiquid.isNotEmpty, true);
    expect(liveLiquid.every((p) => p.showHighlight == false), true);
  });

  testWidgets('accent color can be changed globally', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tapNav(tester, '设置');
    await tester.tap(find.text('主题颜色').first);
    await tester.pump();
    expect(find.byType(AccentPickerSheet), findsOneWidget);
    await tester.tap(find.descendant(of: find.byType(AccentPickerSheet), matching: find.text('蓝')));
    await tester.pump();
    await tester.tap(find.descendant(of: find.byType(AccentPickerSheet), matching: find.text('完成')));
    await tester.pump();
    expect(Store.get('accent', 'orange'), 'blue');
    expect(QPalette.fromAccent(false, qAccentById('blue')).accent, const Color(0xFF0A66C2));
    expect(QPalette.fromAccent(true, qAccentById('blue')).accent, const Color(0xFF0A84FF));
    expect(find.text('蓝'), findsWidgets);
  });

  testWidgets('registering a new tool auto-appends to every layout and search', (tester) async {
    final reg = ToolRegistry();
    registerBuiltInTools(reg);
    final before = reg.all.length;
    reg.register(QToolSpec(
      'reverse2', '文本反转测试', '文本', '倒序排列字符', 'textformat',
      keywords: ['倒序', '反转'],
      form: ToolForm(
        fieldIcon: 'textformat', fieldLabel: '文本', hint: '输入文字',
        actions: [ToolAction('textformat', '反转', (s) => s.split('').reversed.join(), solid: true)],
      ),
    ));
    expect(reg.all.length, before + 1);
    expect(reg.all.last.id, 'reverse2');
    expect(reg.search('倒序').map((t) => t.id), contains('reverse2'));
    expect(reg.groups, contains('文本'));
    expect(reg.ordered(['reverse2', 'json']).take(2).map((t) => t.id).toList(), ['reverse2', 'json']);
    expect(reg.ordered(['reverse2', 'json']).length, before + 1);

    for (final mode in [layoutGrid, layoutCapsule, layoutTwoCol]) {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: SingleChildScrollView(
          child: ToolCatalog(registry: reg, mode: mode, p: QPalette.light, onTap: (_) {}),
        )),
      ));
      await tester.pump();
      expect(find.text('文本反转测试'), findsOneWidget);
    }
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: ToolPanel(
        tool: reg.byId('reverse2'),
        ctx: ToolContext(p: QPalette.light, seed: 'abc', onToast: (_) {}, close: () {}),
      )),
    ));
    await tester.pump();
    await tester.tap(find.text('反转'));
    await tester.pump();
    expect(find.text('cba'), findsWidgets);
  });

  testWidgets('selected tab draws svg with accent label (telegram style)', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    expect(find.byType(QDrawIcon), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-parent-tools')), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-parent-account')), findsOneWidget);
    await tapNav(tester, '设置');
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.byType(QDrawIcon), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-parent-settings')), findsOneWidget);
    expect(find.byKey(const ValueKey('nav-parent-tools')), findsOneWidget);
  });

  testWidgets('nav bar drags horizontally to switch parent pages', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    final nav = tester.getRect(find.byType(QNavBar));
    final start = Offset(nav.center.dx, nav.bottom - 54);
    final gesture = await tester.startGesture(start);
    await gesture.moveBy(const Offset(70, 0));
    await tester.pump(const Duration(milliseconds: 100));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('主题颜色'), findsWidgets);
  });

  testWidgets('tool page slides in from right', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tester.tap(find.text('JSON 格式化').first);
    await tester.pump(const Duration(milliseconds: 40));
    final sheet = find.byType(ToolSheet);
    expect(sheet, findsOneWidget);
    final outer = find.descendant(of: sheet, matching: find.byType(Transform)).first;
    final transform = tester.widget<Transform>(outer);
    // 从右向左滑入：初始位移为正的 X 偏移
    expect((transform.transform.getTranslation()[0] > 0), true);
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final settled = tester.widget<Transform>(outer);
    expect(settled.transform.getTranslation()[0], closeTo(0, 1));
  });

  testWidgets('settings shows version number', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tapNav(tester, '设置');
    expect(find.text('$appDisplayVersion ($appBuild)'), findsOneWidget);
  });

  test('fine 3D terrain elevation loops seamlessly with small cells', () {
    expect(QGridPainter.step, lessThan(0.4));
    expect(QGridPainter.dz, lessThan(0.3));
    for (final gx in [-4.0, 0.0, 3.0]) {
      for (final row in [1.0, 4.0, 9.0]) {
        expect(QGridPainter.elevation(gx, row),
            closeTo(QGridPainter.elevation(gx, row + QGridPainter.cycleRows), 1e-9));
      }
    }
  });

  testWidgets('daily tools sit at the top and compute correctly', (tester) async {
    expect(toolRegistry.groups.first, '日常');
    expect(toolRegistry.inGroup('日常').map((t) => t.id).toList(),
        ['note', 'hourglass', 'discount', 'bmi', 'rmb', 'pomodoro']);
    expect(discountPrice('299 8'), '折后 ¥239.20 · 省 ¥59.80');
    expect(bmiValue('170 65'), 'BMI 22.5 · 正常');
    expect(rmbUpper('1234.56'), '壹仟贰佰叁拾肆元伍角陆分');
    expect(countdownText(DateTime(2027, 1, 1), DateTime(2026, 12, 31)), '1 天 00:00:00');

    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    // 2.31.11 起快捷目录条也显示分类名，用于一键跳转，因此「日常」会出现多处
    final heads = find.text('日常');
    expect(heads, findsWidgets);
    expect(tester.getRect(heads.first).top,
        lessThanOrEqualTo(tester.getRect(find.text('文本').first).top));
    expect(tester.getRect(heads.first).left,
        lessThan(tester.getRect(find.text('文本').first).left));
  });

  testWidgets('surf browser opens via official WebViewWidget without channel errors', (tester) async {
    final loaded = <String>[];
    WebViewPlatform.instance = _FakeWebViewPlatform(loaded);
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tapNav(tester, '冲浪');
    expect(find.byType(WebViewWidget), findsNothing);
    await openSurfUrl(tester, 'https://www.bing.com');
    for (int i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    expect(find.byType(WebViewWidget), findsOneWidget);
    expect(find.text('浏览器组件未能启动，请重试'), findsNothing);
    expect(loaded, contains('https://www.bing.com'));
    final state = tester.state<SurfPageState>(find.byType(SurfPage));
    expect(state.handleBack(), true);
    await tester.pump();
    expect(find.byType(WebViewWidget), findsNothing);
    expect(find.byKey(const ValueKey('surf-water-molecule')), findsOneWidget);
    // 返回主页后底栏恢复；再次进入网页时底栏隐藏、WebView 铺满到底部
    expect(find.byType(QNavBar), findsOneWidget);
    await openSurfUrl(tester, 'https://www.bing.com');
    for (int i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    expect(find.byType(QNavBar), findsNothing);
  });

  testWidgets('custom accent color can be chosen freely', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tapNav(tester, '设置');
    await tester.tap(find.text('主题颜色').first);
    await tester.pump();
    await tester.tap(find.descendant(of: find.byType(AccentPickerSheet), matching: find.text('自定义')));
    await tester.pump();
    expect(find.byKey(const ValueKey('accent-color-wheel')), findsOneWidget);
    expect(find.byKey(const ValueKey('accent-rgb-R')), findsOneWidget);
    expect(find.byKey(const ValueKey('accent-rgb-G')), findsOneWidget);
    expect(find.byKey(const ValueKey('accent-rgb-B')), findsOneWidget);
    // 颜色只能点 / 拖 / 选，绝无 HEX 输入框
    expect(find.byKey(const ValueKey('accent-hex-field')), findsNothing);
    expect(find.descendant(of: find.byType(AccentPickerSheet), matching: find.byType(TextField)), findsNothing);
    expect(find.byKey(const ValueKey('accent-hex-readout')), findsOneWidget);
    // 按钮色独立设置：拖动 RGB 滑条
    await tester.tap(find.descendant(of: find.byType(AccentPickerSheet), matching: find.text('按钮色')));
    await tester.pump();
    await tester.drag(find.byKey(const ValueKey('accent-rgb-R')), const Offset(-60, 0));
    await tester.pump();
    await tester.drag(find.byKey(const ValueKey('accent-rgb-G')), const Offset(60, 0));
    await tester.pump();
    await tester.drag(find.byKey(const ValueKey('accent-rgb-B')), const Offset(90, 0));
    await tester.pump();
    expect(Store.get('accent', 'orange'), 'custom');
    final afterButton = Store.get('buttonColor', 0);
    expect(afterButton, isNot(0xFFFF9F4A));
    final wheel = find.byKey(const ValueKey('accent-color-wheel'));
    await tester.tapAt(tester.getRect(wheel).center + const Offset(40, -20));
    await tester.pump();
    expect(Store.get('buttonColor', 0), isNot(afterButton));
    // 背景色与按钮色分开设置
    await tester.tap(find.descendant(of: find.byType(AccentPickerSheet), matching: find.text('背景色')));
    await tester.pump();
    final bgBefore = Store.get('bgColor', 0);
    await tester.drag(find.byKey(const ValueKey('accent-rgb-R')), const Offset(80, 0));
    await tester.pump();
    expect(Store.get('bgColor', 0), isNot(bgBefore));
    expect(Store.get('buttonColor', 0), isNot(Store.get('bgColor', 0)));
    // 五套四色配色方案
    await tester.tap(find.descendant(of: find.byType(AccentPickerSheet), matching: find.text('配色')));
    await tester.pump();
    await tester.tap(find.descendant(of: find.byType(AccentPickerSheet), matching: find.text('黑金贵族')));
    await tester.pump();
    expect(Store.get('bgColor', 0), 0xFF111111);
    expect(Store.get('buttonColor', 0), 0xFFB8860B);
    await tester.tap(find.descendant(of: find.byType(AccentPickerSheet), matching: find.text('完成')));
    await tester.pump();
    expect(find.byType(AccentPickerSheet), findsNothing);
    expect(QPalette.fromColors(true, 0xFF111111, 0xFFB8860B).bg, const Color(0xFF111111));
    expect(QPalette.fromColors(true, 0xFF111111, 0xFFB8860B).accent, isNot(QPalette.darkP.accent));
  });

  testWidgets('notes app lists, searches title and body, adds and saves notes', (tester) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    Store.set('notes', [
      {'id': '1', 'title': '购物清单', 'body': '买牛奶和面包', 'at': now},
      {'id': '2', 'title': '会议记录', 'body': '讨论主题颜色', 'at': now - 10000},
    ]);
    addTearDown(() => Store.set('notes', []));
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tapTool(tester, '随手记');
    expect(find.byType(NotesApp), findsOneWidget);
    expect(find.text('全部随手记'), findsOneWidget);
    expect(find.text('购物清单'), findsOneWidget);
    expect(find.text('会议记录'), findsOneWidget);

    final search = find.byWidgetPredicate((w) => w is TextField && w.decoration?.hintText == '搜索标题或内容');
    expect(search, findsOneWidget);
    await tester.enterText(search, '牛奶');
    await tester.pump();
    expect(find.text('购物清单'), findsOneWidget);
    expect(find.text('会议记录'), findsNothing);
    await tester.enterText(search, '会议');
    await tester.pump();
    expect(find.text('购物清单'), findsNothing);
    expect(find.byWidgetPredicate((w) => w is RichText && w.text.toPlainText().contains('会议记录')),
        findsOneWidget);
    await tester.enterText(search, '');
    await tester.pump();

    final plus = find.byWidgetPredicate((w) => w is QIcon && w.name == 'plus');
    expect(plus, findsOneWidget);
    await tester.tap(plus);
    await tester.pump();
    expect(find.text('编辑随手记'), findsOneWidget);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '新想法');
    await tester.enterText(fields.at(1), '把网格做得更细密');
    await tester.pump();
    final check = find.byWidgetPredicate((w) => w is QIcon && w.name == 'checkmark');
    await tester.tap(check);
    await tester.pump();
    expect(find.text('全部随手记'), findsOneWidget);
    expect(find.text('新想法'), findsOneWidget);
    final saved = Store.get<dynamic>('notes', []);
    expect(saved is List && saved.length == 3, true);
  });

  testWidgets('every tool opens as a standalone app shell with flowing terrain', (tester) async {
    expect(toolRegistry.byId('note').standalone, true);
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tapTool(tester, '计算器');
    expect(find.byType(QGridBackground), findsWidgets);
    expect(find.text('计算器'), findsWidgets);
    await systemBack(tester);
    expect(find.byType(ToolSheet), findsNothing);
    await tapTool(tester, '随手记');
    expect(find.byType(NotesApp), findsOneWidget);
    expect(find.text('本机保存的笔记列表'), findsNothing);
  });

  test('terrain waves cover the full viewport height with fine spacing', () {
    const h = 844.0;
    expect(QGridPainter.rowToY(0, h), closeTo(h, 0.01));
    expect(QGridPainter.rowToY(QGridPainter.spanRows, h), closeTo(0, 0.01));
    // 近端与远端相邻行间距都足够细密，不再出现大格稀疏区
    for (final row in [4.0, 24.0, 48.0]) {
      final gap = QGridPainter.rowToY(row, h) - QGridPainter.rowToY(row + 1, h);
      expect(gap, lessThan(24));
    }
    expect(QGridPainter.perspective(0), closeTo(1.0, 1e-9));
    expect(QGridPainter.perspective(QGridPainter.spanRows), closeTo(0.64, 1e-9));
  });

  testWidgets('notes empty state centers its text and editor shows Evernote-like workspace', (tester) async {
    Store.set('notes', []);
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tapTool(tester, '随手记');
    expect(find.byType(NotesApp), findsOneWidget);
    expect(find.text('还没有随手记'), findsOneWidget);
    // 空状态文字位于 Center 之内，水平垂直居中
    expect(find.ancestor(of: find.text('还没有随手记'), matching: find.byType(Center)), findsWidgets);
    expect(find.ancestor(of: find.text('点右下角加号，记下忽然想到的事'), matching: find.byType(Center)), findsWidgets);

    await tester.tap(find.byWidgetPredicate((w) => w is QIcon && w.name == 'plus'));
    await tester.pump();
    expect(find.text('编辑随手记'), findsOneWidget);
    expect(find.text('笔记标题'), findsOneWidget);
    expect(find.text('开始写点什么或者'), findsOneWidget);
    expect(find.text('应用模板'), findsOneWidget);
    expect(find.text('快捷模板'), findsOneWidget);
    expect(find.text('写文章'), findsOneWidget);
    expect(find.text('待办清单'), findsOneWidget);

    // 点击模板后正文插入内容，快捷模板区收起，底部字数更新
    await tester.tap(find.text('待办清单'));
    await tester.pump();
    expect(find.text('待办清单'), findsNothing);
    expect(find.textContaining('- [ ] 待办 1'), findsOneWidget);
    // 撤销可用（顶部操作栏与底部工具栏均提供入口）
    expect(find.byWidgetPredicate((w) => w is QIcon && w.name == 'undo'), findsWidgets);
  });

  testWidgets('surf uses mobile UA, blocks app-scheme redirects and hides nav while browsing', (tester) async {
    final loaded = <String>[];
    final platform = _FakeWebViewPlatform(loaded);
    WebViewPlatform.instance = platform;
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tapNav(tester, '冲浪');
    expect(find.byKey(const ValueKey('surf-water-molecule')), findsOneWidget);
    expect(find.byType(QWaterMolecule), findsOneWidget);
    expect(find.text('搜索或输入网址'), findsOneWidget);
    expect(find.text('历史记录'), findsOneWidget);
    // 新标签页：水分子在上、搜索栏在中间偏上、历史记录在下方
    final molRect = tester.getRect(find.byKey(const ValueKey('surf-water-molecule')));
    final searchRect = tester.getRect(find.text('搜索或输入网址'));
    final histRect = tester.getRect(find.text('历史记录'));
    expect(molRect.center.dy, lessThan(searchRect.center.dy));
    expect(searchRect.center.dy, lessThan(histRect.center.dy));
    expect(find.byType(QNavBar), findsOneWidget);
    // 极简冲浪页不出现任何搜索分类或冗余按钮
    expect(find.byWidgetPredicate((w) => w is CustomPaint && w.painter.toString().contains('Google')), findsNothing);
    await openSurfUrl(tester, 'https://www.bing.com');
    for (int i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    expect(find.text('全部'), findsNothing);
    expect(find.text('图片'), findsNothing);
    expect(find.text('地图'), findsNothing);
    expect(loaded, contains('https://www.bing.com'));
    expect(platform.controllers.single.userAgent, SurfPageState.mobileUserAgent);
    expect(platform.controllers.single.userAgent, contains('Mobile'));
    expect(find.byType(QNavBar), findsNothing);
    // 浏览网页时顶部只留「返回 · 网址 · 退回」，隐藏全局标题与搜索标志
    expect(find.text('冲浪'), findsNothing);
    expect(find.byWidgetPredicate((w) => w is QIcon && w.name == 'search'), findsNothing);
    expect(find.byWidgetPredicate((w) => w is QIcon && w.name == 'chevLeft'), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is QIcon && w.name == 'xmark'), findsOneWidget);
    final nav = platform.delegates.single.navigationRequest;
    expect(nav, isNotNull);
    expect((await nav!(NavigationRequest(url: 'baiduboxapp://utils?action=send', isMainFrame: true))),
        NavigationDecision.prevent);
    expect((await nav(NavigationRequest(url: 'https://www.baidu.com', isMainFrame: true))),
        NavigationDecision.navigate);
    // 返回冲浪主页后底部导航栏恢复
    final surfState = tester.state<SurfPageState>(find.byType(SurfPage));
    expect(surfState.handleBack(), true);
    await tester.pump();
    expect(find.byType(QNavBar), findsOneWidget);
  });

  testWidgets('settings uses Telegram grouped cards with centered text and alpha version', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tapNav(tester, '设置');
    expect(find.text('轻light'), findsOneWidget);
    expect(find.text('alpha $appVersion ($appBuild)'), findsOneWidget);
    expect(find.text('账号'), findsWidgets);
    expect(find.text('检查更新'), findsOneWidget);
    expect(find.text('版本'), findsOneWidget);
    // Telegram 式分组卡片 + 彩色圆角方形图标行（无三段 tab）
    expect(find.text('偏好'), findsNothing);
    expect(find.text('数据'), findsNothing);
    // 2.31.11 新增「关于」与反馈邮箱入口
    expect(find.text('关于'), findsOneWidget);
    expect(find.text('反馈邮箱'), findsOneWidget);
    expect(find.text('xiaozhen.weiyan@gmail.com'), findsOneWidget);
    expect(find.text('主题颜色'), findsOneWidget);
    expect(find.text('工具排列'), findsOneWidget);
    expect(find.text('外观模式'), findsOneWidget);
    // 设置页所有文字均居中对齐
    final texts = find.descendant(of: find.byType(SettingsPage), matching: find.byType(Text));
    expect(texts, findsWidgets);
    for (final e in texts.evaluate()) {
      final t = e.widget as Text;
      expect(t.textAlign, TextAlign.center, reason: '设置页文字应居中: ${t.data}');
    }
  });

  testWidgets('QAlign forces true geometric centering', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 300,
            child: QAlign.scope(
              child: Column(children: [QAlign.text('居中测试')]),
            ),
          ),
        ),
      ),
    ));
    final rect = tester.getRect(find.text('居中测试'));
    expect((rect.left + rect.right) / 2, closeTo(195, 1.0));
  });

  testWidgets('appearance follows system by default without explanation copy', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tapNav(tester, '设置');
    expect(find.text('跟随系统'), findsOneWidget);
    for (final label in ['本地账号', '本机完成', '不会上传', '全部离线运行', '打下基础', '自动下载安装']) {
      expect(find.textContaining(label), findsNothing);
    }
    await tester.tap(find.text('账号'));
    await tester.pump();
    expect(find.textContaining('本地账号'), findsNothing);
    expect(find.textContaining('不会上传'), findsNothing);
  });

  test('water molecule is one continuous stroke drawn left to right', () {
    final path = QWaterMoleculePainter.moleculePath();
    final metrics = path.computeMetrics().toList();
    // 单条连续路径：只有一个 moveTo，不拆成化学键 + 氧 + 氢多段
    expect(metrics.length, 1);
    final m = metrics.first;
    expect(m.length, greaterThan(100));
    final bounds = path.getBounds();
    // 三个圆完整：左氢最左、右氢最右、氧原子最下
    expect(bounds.left, lessThan(8));
    expect(bounds.right, greaterThan(40));
    expect(bounds.bottom, greaterThan(35));
    final start = m.extractPath(0, 0.1).getBounds();
    final end = m.extractPath(m.length - 0.1, m.length).getBounds();
    expect(start.center.dx, lessThan(16));
    expect(end.center.dx, greaterThan(32));
    final half = m.extractPath(0, m.length * 0.5).getBounds();
    expect(half.center.dx, lessThan(end.center.dx - 2));

    final recorder = PictureRecorder();
    final canvas = Canvas(recorder);
    final painter = QWaterMoleculePainter(p: QPalette.darkP, draw: 1);
    painter.paint(canvas, const Size(84, 84));
    expect(QWaterMoleculePainter.drawPartial(canvas, path, 1, Paint()), closeTo(m.length, 0.01));
    recorder.endRecording().dispose();
  });

  test('every SVG icon is geometrically centered in 24x24', () {
    for (final name in [...P.keys, 'search']) {
      final b = iconBounds(name);
      expect(b.isEmpty, false, reason: '图标 $name 为空');
      expect((b.left + b.right) / 2, closeTo(12, 0.6), reason: '图标 $name 横向偏心');
      expect((b.top + b.bottom) / 2, closeTo(12, 0.6), reason: '图标 $name 纵向偏心');
    }
    // 十六进制与头像共用的 hex 图标此前只占 x=0..16，中心为 8
    expect((iconBounds('hex').left + iconBounds('hex').right) / 2, closeTo(12, 0.1));
  });

  testWidgets('avatar upload entry exists in profile editor', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tapNav(tester, '设置');
    await tester.tap(find.text('账号'));
    await tester.pump();
    await tester.tap(find.text('注册'));
    await tester.pump();
    await tester.enterText(
      find.descendant(of: find.byType(AccountPage), matching: find.byType(TextField)).at(0),
      'uploadtest',
    );
    await tester.enterText(
      find.descendant(of: find.byType(AccountPage), matching: find.byType(TextField)).at(1),
      '123456',
    );
    await tester.tap(find.byKey(const ValueKey('account-submit')));
    await tester.pump();
    await tester.tap(find.text('编辑资料'));
    await tester.pump();
    expect(find.text('选择头像'), findsOneWidget);
    expect(find.byIcon(Icons.photo_camera), findsNothing); // 全部使用 SVG 图标库
    expect(find.byType(QIcon).evaluate().any((e) =>
        (e.widget as QIcon).name == 'camera'), true);
  });

  test('surf nav icon is an atom', () {
    expect(navIcons['surf'], 'atom');
    expect(P['atom'], contains('C')); // 三条旋转椭圆轨道
    expect(P_EXTRA['atom'], contains('a2 2')); // 原子核
  });

  testWidgets('settings and surf text is geometrically centered', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tapNav(tester, '设置');
    final card = find.ancestor(
      of: find.text('主题颜色').first,
      matching: find.byType(QGlassSurface),
    ).first;
    final cardRect = tester.getRect(card);
    final labelRect = tester.getRect(find.text('主题颜色').first);
    expect((labelRect.left + labelRect.right) / 2,
        closeTo((cardRect.left + cardRect.right) / 2, 1.5));
    for (final e in find.descendant(
      of: find.byType(SettingsPage), matching: find.byType(Text),
    ).evaluate()) {
      if ((e.widget as Text).textAlign != TextAlign.center) debugPrint('NOT_CENTER_SETTINGS=${(e.widget as Text).data}');
      expect((e.widget as Text).textAlign, TextAlign.center);
    }
    await tapNav(tester, '冲浪');
    // 输入框的占位提示属于可编辑文本，保持自然左对齐
    final hints = find.byType(TextField).evaluate()
        .map((e) => (e.widget as TextField).decoration?.hintText)
        .whereType<String>().toSet();
    for (final e in find.descendant(
      of: find.byType(SurfPage), matching: find.byType(Text),
    ).evaluate()) {
      final t = e.widget as Text;
      if (hints.contains(t.data)) continue;
      final effective = t.textAlign ?? DefaultTextStyle.of(e).textAlign;
      expect(effective, TextAlign.center, reason: '冲浪页文字应居中: ${t.data}');
    }
  });

  testWidgets('subresource errors do not show false network error banner', (tester) async {
    final loaded = <String>[];
    final platform = _FakeWebViewPlatform(loaded);
    WebViewPlatform.instance = platform;
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tapNav(tester, '冲浪');
    await openSurfUrl(tester, 'https://www.bing.com');
    for (int i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    final d = platform.delegates.single;
    expect(d.pageFinished, isNotNull);
    d.pageStarted!('https://www.bing.com');
    d.pageFinished!('https://www.bing.com');
    d.resourceError!(WebResourceError(
      errorCode: -2, description: 'net::ERR_NAME_NOT_RESOLVED', isForMainFrame: false,
    ));
    await tester.pump(const Duration(milliseconds: 1000));
    expect(find.text('网页加载失败，请检查网络或换个网址重试'), findsNothing);
  });

  testWidgets('account supports register, profile edit, logout and login', (tester) async {
    AccountStore.logout();
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tapNav(tester, '设置');
    await tester.tap(find.text('账号'));
    await tester.pump();
    expect(find.byType(AccountPage), findsOneWidget);
    await tester.tap(find.text('注册'));
    await tester.pump();
    final fields = find.descendant(of: find.byType(AccountPage), matching: find.byType(TextField));
    await tester.enterText(fields.at(0), 'qinguser');
    await tester.enterText(fields.at(1), '123456');
    await tester.tap(find.byKey(const ValueKey('account-submit')));
    await tester.pump();
    expect(AccountStore.current.value?.username, 'qinguser');
    expect(find.descendant(of: find.byType(AccountPage), matching: find.text('qinguser')), findsOneWidget);
    // 编辑资料：改昵称、简介与头像
    await tester.tap(find.text('编辑资料'));
    await tester.pump();
    final editFields = find.descendant(of: find.byType(AccountPage), matching: find.byType(TextField));
    await tester.enterText(editFields.at(0), '轻风');
    await tester.enterText(editFields.at(1), '记录一点光');
    await tester.tap(find.descendant(
      of: find.byType(AccountPage),
      matching: find.byWidgetPredicate((w) => w is QIcon && w.name == 'drop'),
    ).first);
    await tester.pump();
    await tester.tap(find.text('保存'));
    await tester.pump();
    expect(AccountStore.current.value?.nickname, '轻风');
    expect(AccountStore.current.value?.avatar, 'drop');
    expect(AccountStore.current.value?.bio, '记录一点光');
    // 退出后再登录
    await tester.tap(find.text('退出登录'));
    await tester.pump();
    expect(AccountStore.current.value, isNull);
    final loginFields = find.descendant(of: find.byType(AccountPage), matching: find.byType(TextField));
    await tester.enterText(loginFields.at(0), 'qinguser');
    await tester.enterText(loginFields.at(1), 'wrongpw');
    await tester.tap(find.byKey(const ValueKey('account-submit')));
    await tester.pump();
    expect(find.byKey(const ValueKey('account-error')), findsOneWidget);
    await tester.enterText(loginFields.at(1), '123456');
    await tester.tap(find.byKey(const ValueKey('account-submit')));
    await tester.pump();
    expect(AccountStore.current.value?.nickname, '轻风');
    AccountStore.logout();
  });

  for (final tool in toolRegistry.all) {
    testWidgets('panel ${tool.id} builds', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          // 与真实 ToolSheet 一致：内容较长的面板（如颜色调色台）由外层滚动，
          // 这里补上滚动容器以覆盖全部工具面板的正常构建。
          body: SingleChildScrollView(
            child: ToolPanel(
              tool: tool,
              ctx: ToolContext(p: QPalette.light, seed: '', onToast: (_) {}, close: () {}),
            ),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(ToolPanel), findsOneWidget);
    });
  }

  testWidgets('QCenteredText centers both horizontally and vertically', (tester) async {
    Widget box(Widget child) => MaterialApp(
      home: Scaffold(body: Center(child: SizedBox(width: 200, height: 80, child: child))),
    );
    await tester.pumpWidget(box(QAlign.text('水平竖直居中')));
    final container = tester.getRect(find.byType(SizedBox).last);
    final text = tester.getRect(find.text('水平竖直居中'));
    expect(text.center.dx, closeTo(container.center.dx, 1.0));
    expect(text.center.dy, closeTo(container.center.dy, 1.0));
  });

  testWidgets('segmented control centers label both axes', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: Center(
        child: SizedBox(width: 300, child: QAlign.segmented(
          key: const ValueKey('seg'), p: QPalette.darkP,
          labels: const ['偏好', '数据', '关于'], selected: 0, onSelect: (_) {},
        )),
      )),
    ));
    final seg = tester.getRect(find.byKey(const ValueKey('seg')));
    final t = tester.getRect(find.text('偏好'));
    expect(t.center.dx, closeTo(seg.left + seg.width / 6, 1.5));
    expect(t.center.dy, closeTo(seg.center.dy, 1.5));
  });

  testWidgets('glass button centers icon and label both axes', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: Center(
        child: QGlassButton('checkmark', '完成', p: QPalette.darkP, solid: true,
          minWidth: 160, height: 46, onTap: () {}),
      )),
    ));
    final btn = tester.getRect(find.byType(QGlassButton));
    final icon = tester.getRect(find.byType(QIcon));
    final label = tester.getRect(find.text('完成'));
    final contentLeft = math.min(icon.left, label.left);
    final contentRight = math.max(icon.right, label.right);
    final contentTop = math.min(icon.top, label.top);
    final contentBottom = math.max(icon.bottom, label.bottom);
    expect((contentLeft + contentRight) / 2, closeTo(btn.center.dx, 2.0));
    expect((contentTop + contentBottom) / 2, closeTo(btn.center.dy, 2.0));
  });

  testWidgets('app title and settings rows center both axes', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    final screen = tester.getRect(find.byType(Scaffold));
    // 设计稿首页品牌艺术字左对齐；其余页面标题仍居中
    final title = tester.getRect(find.text('轻light'));
    expect(title.left, closeTo(screen.left + 18, 10));
    expect(title.center.dy, closeTo(22, 10));
    await tapNav(tester, '设置');
    final rowText = find.text('账号');
    final row = tester.getRect(find.ancestor(of: rowText, matching: find.byWidgetPredicate(
      (w) => w is Container && w.constraints?.maxHeight == 62,
    )).first);
    final t = tester.getRect(rowText);
    expect(t.center.dx, closeTo(row.center.dx, 1.5));
    // 标题下方带副标题，标题本身相对整行中心上浮约 9px，整体内容仍垂直居中
    expect(t.center.dy, closeTo(row.center.dy, 12.0));
  });

  testWidgets('nav bar SVG items center both axes inside their slots', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    final bar = tester.getRect(find.byKey(const ValueKey('nav-main-position')));
    final icon = tester.getRect(find.byKey(const ValueKey('nav-draw-tools')));
    final item = tester.getRect(find.byKey(const ValueKey('nav-parent-tools')));
    final spot = tester.getRect(find.byKey(const ValueKey('nav-active-spot')));
    expect(item.center.dx, closeTo(bar.center.dx, 2.0));
    expect(icon.center.dx, closeTo(spot.center.dx, 2.0));
    expect(icon.center.dy, closeTo(spot.center.dy, 3.0));
    // 选中的一项只显示 SVG、不显示中文标签；未选中项保留中文标签
    expect(find.descendant(of: find.byKey(const ValueKey('nav-parent-tools')),
        matching: find.byType(Text)), findsNothing);
    for (final id in navParents) {
      if (id == 'tools') continue;
      expect(find.byKey(ValueKey('nav-label-$id')), findsOneWidget);
    }
  });
}

/// 测试用 WebView 平台实现：仅记录加载网址，不触发原生通道。
class _FakeWebViewPlatform extends WebViewPlatform with MockPlatformInterfaceMixin {
  final List<String> loaded;
  final List<_FakeWebViewController> controllers = [];
  final List<_FakeNavigationDelegate> delegates = [];
  _FakeWebViewPlatform(this.loaded);
  @override
  PlatformWebViewController createPlatformWebViewController(
          PlatformWebViewControllerCreationParams params) {
    final c = _FakeWebViewController(params, loaded);
    controllers.add(c);
    return c;
  }
  @override
  PlatformNavigationDelegate createPlatformNavigationDelegate(
          PlatformNavigationDelegateCreationParams params) {
    final d = _FakeNavigationDelegate(params);
    delegates.add(d);
    return d;
  }
  @override
  PlatformWebViewWidget createPlatformWebViewWidget(
          PlatformWebViewWidgetCreationParams params) =>
      _FakeWebViewWidget(params);
}

class _FakeWebViewController extends PlatformWebViewController {
  final List<String> loaded;
  String? userAgent;
  _FakeWebViewController(PlatformWebViewControllerCreationParams params, this.loaded)
      : super.implementation(params);
  @override
  Future<void> setJavaScriptMode(JavaScriptMode mode) async {}
  @override
  Future<void> setBackgroundColor(Color color) async {}
  @override
  Future<void> setUserAgent(String? userAgent) async => this.userAgent = userAgent;
  @override
  Future<void> setPlatformNavigationDelegate(PlatformNavigationDelegate handler) async {}
  @override
  Future<void> loadRequest(LoadRequestParams params) async => loaded.add(params.uri.toString());
  @override
  Future<bool> canGoBack() async => false;
  @override
  Future<bool> canGoForward() async => false;
  @override
  Future<void> goBack() async {}
  @override
  Future<void> goForward() async {}
  @override
  Future<void> reload() async {}
  @override
  Future<String> runJavaScriptReturningResult(String javaScriptCode) async => 'complete|260';
}

class _FakeNavigationDelegate extends PlatformNavigationDelegate {
  NavigationRequestCallback? navigationRequest;
  PageEventCallback? pageStarted;
  PageEventCallback? pageFinished;
  WebResourceErrorCallback? resourceError;
  _FakeNavigationDelegate(PlatformNavigationDelegateCreationParams params) : super.implementation(params);
  @override
  Future<void> setOnPageStarted(PageEventCallback onPageStarted) async =>
      this.pageStarted = onPageStarted;
  @override
  Future<void> setOnPageFinished(PageEventCallback onPageFinished) async =>
      this.pageFinished = onPageFinished;
  @override
  Future<void> setOnWebResourceError(WebResourceErrorCallback onWebResourceError) async =>
      this.resourceError = onWebResourceError;
  @override
  Future<void> setOnNavigationRequest(NavigationRequestCallback onNavigationRequest) async =>
      this.navigationRequest = onNavigationRequest;
}

class _FakeWebViewWidget extends PlatformWebViewWidget {
  _FakeWebViewWidget(PlatformWebViewWidgetCreationParams params) : super.implementation(params);
  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

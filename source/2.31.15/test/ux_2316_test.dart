import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/glass.dart';
import 'package:qinglight/main.dart';
import 'package:qinglight/nav_bar.dart';
import 'package:qinglight/store.dart';
import 'package:qinglight/surf.dart';
import 'package:qinglight/update.dart';
import 'package:qinglight/update_dialog.dart';
import 'package:qinglight/version.dart';
import 'package:qinglight/widgets.dart';

/// 2.31.6：更新弹层、个人页版本入口、更多弹层深色、分隔线去重、
/// 扫码对接冲浪、多功能粘贴目的地、黄色胶囊上下完全覆盖与流体拖动。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final w = TestWidgetsFlutterBinding.instance;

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

  setUp(() async {
    await Store.init();
    Store.set('notes', []);
    Store.set('accent', 'auto');
    w.window.physicalSizeTestValue = const Size(390, 844);
    w.window.devicePixelRatioTestValue = 1.0;
  });

  tearDown(() {
    UpdateChecker.debugCheck = null;
    UpdateChecker.debugProbe = null;
    UpdateChecker.debugDownload = null;
    const MethodChannel('com.qinglight.qinglight/scanner')
        .setMockMethodCallHandler(null);
    w.window.clearPhysicalSizeTestValue();
    w.window.clearDevicePixelRatioTestValue();
  });

  testWidgets('个人页显示版本号并可检查更新，与个人页其他入口共用单弹窗', (tester) async {
    UpdateChecker.debugCheck = () async => const UpdateCheckResult(info: null);
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tapNav(tester, '个人');

    expect(find.byKey(const ValueKey('account-version-card')), findsOneWidget);
    expect(find.text('$appDisplayVersion ($appBuild)'), findsWidgets);
    expect(find.byKey(const ValueKey('account-check-update')), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('account-check-update')));
    await tester.pumpAndSettle();
    expect(find.byType(UpdateStatusDialog), findsOneWidget);
    expect(find.text('已是最新版本'), findsOneWidget);
    await tester.tap(find.text('好'));
    await tester.pumpAndSettle();
    expect(find.byType(UpdateStatusDialog), findsNothing);
  });

  testWidgets('主页粘贴区扫码按钮调起原生扫码并自动对接冲浪浏览器', (tester) async {
    const channel = MethodChannel('com.qinglight.qinglight/scanner');
    final calls = <String>[];
    channel.setMockMethodCallHandler((call) async {
      calls.add(call.method);
      if (call.method == 'openScanner') return 'https://example.com/scanned';
      return null;
    });

    final loaded = <String>[];
    WebViewPlatform.instance = _FakeWebViewPlatform(loaded);
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('instant-scan')));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
    expect(calls, ['openScanner']);
    final surfState = tester.state<SurfPageState>(find.byType(SurfPage));
    expect(surfState.isBrowsing, isTrue, reason: '扫码结果应自动对接到冲浪浏览器');
    expect(loaded, contains('https://example.com/scanned'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('无法识别的内容弹出不同目的地，且识别区交界只有一条分隔线', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    expect(find.byKey(const ValueKey('instant-scan')), findsOneWidget);
    await tester.enterText(
        find.byType(TextField).first, 'xyzzy-plain-text-9981');
    await tester.pump();
    expect(find.text('没识别出类型，送去哪里？'), findsOneWidget);
    expect(find.text('去冲浪搜一下'), findsOneWidget);
    expect(find.text('搜索工具'), findsOneWidget);

    final bar = tester.widget<Container>(find.byKey(const ValueKey('catalog-switch-bar')));
    final box = bar.decoration as BoxDecoration;
    expect(box.border!.top.style, BorderStyle.none,
        reason: '目录栏不得再画顶线，避免与识别区底线叠成双线');
    expect(box.border!.bottom.style, BorderStyle.solid);

    await tester.tap(find.text('搜索工具'));
    await tester.pump(const Duration(milliseconds: 480));
    expect(find.byKey(const ValueKey('search-field')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('工具「更多」弹层使用更深实底，不再透出底层页面', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tester.ensureVisible(find.text('更多').first);
    await tester.tap(find.text('更多').first);
    await tester.pump();

    final card = tester.widget<QGlassSurface>(find.byKey(const ValueKey('group-sheet-card')));
    expect(card.opacity, 1.0);
    expect(card.liveBlur, isFalse);
    expect(card.backgroundColor, isNotNull);
    expect(card.backgroundColor!.computeLuminance(), lessThan(0.05));
    expect(tester.takeException(), isNull);
  });

  testWidgets('黄色高亮上下顶满鼓包，子菜单高亮覆盖整行，拖动带流动形变', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    final outline = tester.getRect(find.byKey(const ValueKey('nav-bump-outline')));
    final spot = tester.getRect(find.byKey(const ValueKey('nav-active-spot')));
    expect(spot.height, outline.height, reason: '黄色高亮必须上下完全覆盖鼓包');

    // 点击工具父节点展开「工具 / 最近」子菜单，选中高亮覆盖整行上下端
    await tester.tap(find.byKey(const ValueKey('nav-parent-tools')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('nav-child-tools')), findsOneWidget);
    final submenu = tester.getRect(find.byKey(const ValueKey('nav-submenu-position')));
    final childHolder = find.ancestor(
      of: find.byKey(const ValueKey('nav-child-tools')),
      matching: find.byType(Container),
    ).first;
    final child = tester.getRect(childHolder);
    expect(child.height, greaterThanOrEqualTo(submenu.height - 2),
        reason: '工具/最近按钮高亮应覆盖子菜单上下两端');

    // 拖住黄色圆盘，轮廓 painter 应产生非零流动速度，形成黏滞拖尾形变
    final gesture = await tester.createGesture();
    await gesture.down(spot.center);
    await tester.pump();
    await gesture.moveTo(spot.center + const Offset(46, 0));
    await tester.pump();
    final painter = tester.widget<CustomPaint>(
        find.byKey(const ValueKey('nav-bump-outline'))).painter;
    // ignore: avoid_dynamic_calls
    expect((painter as dynamic).flowVelocity.abs(), greaterThan(0.1),
        reason: '拖动时轮廓应有流动惯性形变');
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 480));
    expect(tester.takeException(), isNull);
  });
}

class _FakeWebViewPlatform extends WebViewPlatform with MockPlatformInterfaceMixin {
  final List<String> loaded;
  _FakeWebViewPlatform(this.loaded);
  @override
  PlatformWebViewController createPlatformWebViewController(
          PlatformWebViewControllerCreationParams params) =>
      _FakeWebViewController(params, loaded);
  @override
  PlatformNavigationDelegate createPlatformNavigationDelegate(
          PlatformNavigationDelegateCreationParams params) =>
      _FakeNavigationDelegate(params);
  @override
  PlatformWebViewWidget createPlatformWebViewWidget(
          PlatformWebViewWidgetCreationParams params) =>
      _FakeWebViewWidget(params);
}

class _FakeWebViewController extends PlatformWebViewController {
  final List<String> loaded;
  _FakeWebViewController(PlatformWebViewControllerCreationParams params, this.loaded)
      : super.implementation(params);
  @override
  Future<void> setJavaScriptMode(JavaScriptMode mode) async {}
  @override
  Future<void> setBackgroundColor(Color color) async {}
  @override
  Future<void> setUserAgent(String? userAgent) async {}
  @override
  Future<void> setPlatformNavigationDelegate(PlatformNavigationDelegate handler) async {}
  @override
  Future<void> loadRequest(LoadRequestParams params) async =>
      loaded.add(params.uri.toString());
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
  _FakeNavigationDelegate(PlatformNavigationDelegateCreationParams params)
      : super.implementation(params);
  @override
  Future<void> setOnPageStarted(PageEventCallback? onPageStarted) async {}
  @override
  Future<void> setOnPageFinished(PageEventCallback? onPageFinished) async {}
  @override
  Future<void> setOnWebResourceError(WebResourceErrorCallback? onWebResourceError) async {}
  @override
  Future<void> setOnNavigationRequest(NavigationRequestCallback? onNavigationRequest) async {}
}

class _FakeWebViewWidget extends PlatformWebViewWidget {
  _FakeWebViewWidget(PlatformWebViewWidgetCreationParams params)
      : super.implementation(params);
  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}


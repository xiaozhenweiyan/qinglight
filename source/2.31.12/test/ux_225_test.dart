import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/accent_picker.dart';
import 'package:qinglight/align.dart';
import 'package:qinglight/glass.dart';
import 'package:qinglight/icons.dart';
import 'package:qinglight/main.dart';
import 'package:qinglight/settings_page.dart';
import 'package:qinglight/store.dart';
import 'package:qinglight/theme.dart';
import 'package:qinglight/update.dart';
import 'package:qinglight/update_dialog.dart';

const Map<String, String> _navKeys = {
  '工具': 'nav-parent-tools',
  '搜索': 'nav-parent-search',
  '冲浪': 'nav-parent-surf',
  '设置': 'nav-parent-settings',
  '个人': 'nav-parent-account',
};

Future<void> tapNav(WidgetTester tester, String label) async {
  await tester.tap(find.byKey(ValueKey(_navKeys[label]!)));
  await tester.pump(const Duration(milliseconds: 480));
}

/// 2.25：默认自动配色、语义色搭配、图标线宽、按压反馈、检查更新单弹窗与检测中状态。
void main() {
  const newer = UpdateInfo(
    versionCode: 999,
    versionName: 'alpha 9.99',
    apk: 'qinglight-9.99.apk',
    notes: '自动配色与更新弹窗体验优化',
  );

  TestWidgetsFlutterBinding.ensureInitialized();
  final w = TestWidgetsFlutterBinding.instance;

  setUp(() async {
    await Store.init();
    Store.set('notes', []);
    w.window.physicalSizeTestValue = const Size(390, 844);
    w.window.devicePixelRatioTestValue = 1.0;
    UpdateChecker.debugCheck = () async => const UpdateCheckResult(info: null);
  });

  tearDown(() {
    UpdateChecker.debugCheck = null;
    w.window.clearPhysicalSizeTestValue();
    w.window.clearDevicePixelRatioTestValue();
  });

  test('自动语义色板足够丰富，且只在自动配色下生效', () {
    expect(qIsAutoAccent('auto'), true);
    expect(qIsAutoAccent('orange'), false);
    final darkTones = qAutoToneColors(QPalette.darkP).toSet();
    final lightTones = qAutoToneColors(QPalette.light).toSet();
    expect(darkTones.length, greaterThanOrEqualTo(5));
    expect(lightTones.length, greaterThanOrEqualTo(5));
    expect(qRoleTone(QPalette.darkP, 'auto', 'sky'), qAutoTone(QPalette.darkP, 'sky'));
    expect(qRoleTone(QPalette.darkP, 'orange', 'sky'), QPalette.darkP.accent);
    expect(qRoleWash(QPalette.darkP, 'auto', 'plum').opacity, greaterThan(0));
  });

  testWidgets('全新安装默认为自动配色，设置页快捷卡配色各不相同', (tester) async {
    // accent 未写入时回退到 'auto'
    Store.set('accent', null);
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tapNav(tester, '设置');

    final settings = tester.widget<SettingsPage>(find.byType(SettingsPage));
    expect(settings.accentId, 'auto');
    expect(find.text('自动'), findsWidgets);

    // 三张快捷卡的图标槽底色应互不相同（plum / sky / wheat）
    final washes = <Color>{};
    for (final card in tester.widgetList<Container>(find.descendant(
      of: find.byType(SettingsPage),
      matching: find.byType(Container),
    ))) {
      final dec = card.decoration as BoxDecoration?;
      final c = dec?.color;
      if (c != null && c.opacity > 0.10 && c.opacity < 0.30) washes.add(c);
    }
    expect(washes.length, greaterThanOrEqualTo(3));
  });

  testWidgets('小图标描边不低于 2px 且按压有可见反馈', (tester) async {
    expect(QIcon('xmark', color: Colors.white).strokeWidth, 2.0);
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tapNav(tester, '设置');

    final checkRow = find.text('检查更新').first;
    final scaleFinder = find.ancestor(
      of: checkRow,
      matching: find.byType(AnimatedScale),
    ).first;
    expect(tester.widget<AnimatedScale>(scaleFinder).scale, 1.0);

    final gesture = await tester.startGesture(tester.getCenter(checkRow));
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.widget<AnimatedScale>(scaleFinder).scale, lessThan(1.0));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.widget<AnimatedScale>(scaleFinder).scale, 1.0);
  });

  testWidgets('连点检查更新只出现一个弹窗，先显示检测中再原地切换结果', (tester) async {
    final gate = Completer<UpdateCheckResult>();
    UpdateChecker.debugCheck = () => gate.future;
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tapNav(tester, '设置');

    final checkRow = find.text('检查更新').first;
    await tester.tap(checkRow);
    await tester.pump();
    expect(find.byType(UpdateStatusDialog), findsOneWidget);
    expect(find.text('正在检查更新'), findsOneWidget);

    // 弹窗存在时再点几次，绝不能叠出第二个弹窗
    await tester.tap(checkRow, warnIfMissed: false);
    await tester.pump();
    await tester.tap(checkRow, warnIfMissed: false);
    await tester.pump();
    expect(find.byType(UpdateStatusDialog), findsOneWidget);
    expect(find.text('正在检查更新'), findsOneWidget);

    gate.complete(const UpdateCheckResult(info: newer));
    await tester.pumpAndSettle();
    expect(find.byType(UpdateStatusDialog), findsOneWidget);
    expect(find.text('发现新版本'), findsOneWidget);
    expect(find.text('alpha 9.99'), findsOneWidget);
    expect(find.text('自动配色与更新弹窗体验优化'), findsOneWidget);
    expect(find.text('立即更新'), findsOneWidget);
    expect(find.text('稍后更新'), findsOneWidget);

    await tester.tap(find.text('稍后更新'));
    await tester.pumpAndSettle();
    expect(find.byType(UpdateStatusDialog), findsNothing);
  });

  testWidgets('已是最新版本与检查失败都在同一弹窗内展示', (tester) async {
    UpdateChecker.debugCheck = () async => const UpdateCheckResult(info: null);
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tapNav(tester, '设置');
    await tester.tap(find.text('检查更新').first);
    await tester.pumpAndSettle();
    expect(find.byType(UpdateStatusDialog), findsOneWidget);
    expect(find.text('已是最新版本'), findsOneWidget);
    await tester.tap(find.text('好'));
    await tester.pumpAndSettle();
    expect(find.byType(UpdateStatusDialog), findsNothing);

    UpdateChecker.debugCheck = () async => const UpdateCheckResult(error: '网络不可用');
    await tester.tap(find.text('检查更新').first);
    await tester.pumpAndSettle();
    expect(find.byType(UpdateStatusDialog), findsOneWidget);
    expect(find.text('检查更新失败'), findsOneWidget);
    expect(find.text('网络不可用'), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);
    await tester.tap(find.text('关闭'));
    await tester.pumpAndSettle();
    expect(find.byType(UpdateStatusDialog), findsNothing);
  });

  testWidgets('配色弹层把自动列为默认推荐', (tester) async {
    Store.set('accent', 'auto');
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tapNav(tester, '设置');
    await tester.tap(find.text('主题颜色').first);
    await tester.pumpAndSettle();
    expect(find.byType(AccentPickerSheet), findsOneWidget);
    expect(find.text('默认与单色主题'), findsOneWidget);
    expect(find.descendant(
      of: find.byType(AccentPickerSheet),
      matching: find.text('自动'),
    ), findsOneWidget);
    expect(qAutoToneColors(QPalette.darkP).length, greaterThanOrEqualTo(5));
  });
}

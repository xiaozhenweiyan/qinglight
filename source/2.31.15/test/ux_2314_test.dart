import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/main.dart';
import 'package:qinglight/settings_page.dart';
import 'package:qinglight/store.dart';
import 'package:qinglight/version.dart';

void main() {
  setUp(() {
    Store.set('log', []);
    Store.set('darkMode', 1);
    Store.set('bgColor', null);
    Store.set('accent', 'orange');
    Store.set('buttonColor', 0xFFFF9F4A);
    Store.set('gridAlign', 'center');
    Store.set('toolOrder', null);
    Store.set('chrono_state', null);
  });

  test('版本号递增到 2.31.15 / 73', () {
    expect(appVersion, '2.31.15');
    expect(appBuild, 73);
    expect(appDisplayVersion, 'alpha 2.31.15');
  });

  testWidgets('设置页顶部标题固定不动，仅下方内容滚动', (tester) async {
    tester.binding.window.physicalSizeTestValue = const Size(390, 844);
    tester.binding.window.devicePixelRatioTestValue = 1.0;
    addTearDown(() {
      tester.binding.window.clearPhysicalSizeTestValue();
      tester.binding.window.clearDevicePixelRatioTestValue();
    });

    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('nav-parent-settings')).first);
    await tester.pumpAndSettle();

    expect(find.text('设置'), findsOneWidget);
    final titleBefore = tester.getRect(find.text('设置')).top;
    final footerBefore = find.textContaining('轻light 客户端 ·').evaluate().isEmpty;

    final list = find.descendant(
      of: find.byType(SettingsPage),
      matching: find.byType(ListView),
    );
    expect(list, findsOneWidget);
    await tester.drag(list.first, const Offset(0, -420));
    await tester.pumpAndSettle();

    final titleAfter = tester.getRect(find.text('设置')).top;
    expect((titleAfter - titleBefore).abs(), lessThan(1.0),
        reason: '设置页顶部标题栏必须固定不动');
    expect(footerBefore, isTrue,
        reason: '滚动前底部版本行位于屏幕下方');
    expect(find.textContaining('轻light 客户端 ·'), findsOneWidget,
        reason: '设置页下方内容应正常滚动');
  });

  testWidgets('设置页关于弹层仍可正常打开', (tester) async {
    tester.binding.window.physicalSizeTestValue = const Size(390, 844);
    tester.binding.window.devicePixelRatioTestValue = 1.0;
    addTearDown(() {
      tester.binding.window.clearPhysicalSizeTestValue();
      tester.binding.window.clearDevicePixelRatioTestValue();
    });

    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('nav-parent-settings')).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('settings-about')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('settings-about-card')), findsOneWidget);
  });

  test('源码守护：设置页标题位于固定头部而非滚动列表内', () {
    final settings = File('lib/settings_page.dart').readAsStringSync();
    final titlePos = settings.indexOf("QAlign.pageTitle('设置'");
    final listPos = settings.indexOf('Expanded(child: ListView(');
    expect(titlePos, greaterThan(0));
    expect(listPos, greaterThan(titlePos),
        reason: '标题栏必须置于 Expanded 滚动列表之外，才能固定不动');
    expect(settings, contains('Column(children: ['));
  });
}

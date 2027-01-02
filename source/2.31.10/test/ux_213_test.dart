import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/glass.dart';
import 'package:qinglight/main.dart';
import 'package:qinglight/store.dart';
import 'package:qinglight/theme.dart';
import 'package:qinglight/update.dart';
import 'package:qinglight/update_dialog.dart';

Future<void> tapTool(WidgetTester tester, String name) async {
  final finder = find.text(name).first;
  await tester.scrollUntilVisible(finder, 240,
      scrollable: find.byType(Scrollable).first);
  await tester.pump(const Duration(milliseconds: 100));
  await tester.tap(finder);
  for (int i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  setUp(() {
    Store.set('log', []);
    Store.set('reduce', false);
  });

  testWidgets('clearing recent log offers an undo action', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tapTool(tester, '时间戳');
    await tester.tap(find.byKey(const ValueKey('tool-back')));
    for (int i = 0; i < 10; i++) { await tester.pump(const Duration(milliseconds: 100)); }
    expect(Store.get<dynamic>('log', []), isNotEmpty);

    await tester.tap(find.byKey(const ValueKey('nav-parent-search')));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const ValueKey('nav-parent-tools')));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const ValueKey('nav-child-recent')));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('最近使用'), findsOneWidget);

    await tester.tap(find.text('清除'));
    await tester.pump();
    expect(find.text('还没有使用记录'), findsOneWidget);
    expect(find.text('去逛逛工具'), findsOneWidget);
    expect(Store.get<dynamic>('log', []), isEmpty);

    await tester.tap(find.text('撤销'));
    await tester.pump();
    expect(find.text('还没有使用记录'), findsNothing);
    expect((Store.get<dynamic>('log', []) as List).isNotEmpty, true);
  });

  testWidgets('empty recent state guides back to tools', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('nav-parent-search')));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const ValueKey('nav-parent-tools')));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const ValueKey('nav-child-recent')));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('去逛逛工具'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('粘贴点什么'), findsOneWidget);
  });

  testWidgets('QToast with action stays long enough to tap', (tester) async {
    bool done = false;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: Stack(children: [
        QToast('已清除', p: QPalette.light, actionText: '撤销',
          onAction: () {}, onDone: () => done = true),
      ])),
    ));
    await tester.pump();
    expect(find.text('撤销'), findsOneWidget);
    final state = tester.state<State>(find.byType(QToast));
    expect((state as dynamic).displayDuration, const Duration(milliseconds: 4350));
    await tester.tap(find.text('撤销'));
    await tester.pump(const Duration(milliseconds: 250));
    expect(done, true);
  });

  testWidgets('update dialog notes can be selected and copied', (tester) async {
    final info = UpdateInfo(
      versionCode: 99, versionName: 'alpha 9.99', apk: 'x.apk',
      notes: '修复了若干问题并优化了体验',
    );
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: UpdateChoiceDialog(
        info: info, p: QPalette.light, onUpdate: () {}, onLater: () {},
      )),
    ));
    await tester.pump();
    expect(find.byType(SelectableText), findsWidgets);
    expect(find.text('修复了若干问题并优化了体验'), findsOneWidget);
  });
}

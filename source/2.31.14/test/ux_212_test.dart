import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/glass.dart';
import 'package:qinglight/main.dart';
import 'package:qinglight/theme.dart';
import 'package:qinglight/widgets.dart';

void main() {
  test('custom background keeps readable secondary text contrast', () {
    final dark = QPalette.fromColors(true, 0xFF101010, 0xFFFF9F4A);
    final light = QPalette.fromColors(false, 0xFFF5F5F7, 0xFFA84607);
    expect(dark.label2.opacity, greaterThanOrEqualTo(0.70));
    expect(dark.label3.opacity, greaterThanOrEqualTo(0.54));
    expect(light.label2.opacity, greaterThanOrEqualTo(0.70));
    expect(light.label3.opacity, greaterThanOrEqualTo(0.54));
  });

  testWidgets('FieldBox highlights its focused border', (tester) async {
    final p = QPalette.light;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: FieldBox(hint: '输入内容', p: p),
        ),
      ),
    ));
    await tester.pump();
    Color borderBefore() => tester
        .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
        .map((w) => (w.decoration as BoxDecoration?)?.border?.top.color)
        .whereType<Color>()
        .first;
    final before = borderBefore();
    await tester.tap(find.byType(TextField));
    await tester.pump(const Duration(milliseconds: 200));
    final after = borderBefore();
    expect(after, p.accentLine);
    expect(after, isNot(before));
  });

  testWidgets('OutputBox caps long output height and keeps it scrollable', (tester) async {
    final p = QPalette.light;
    final long = List.generate(120, (i) => '第 $i 行结果内容').join('\n');
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: Center(child: SizedBox(
        width: 300,
        child: OutputBox(long, p: p),
      ))),
    ));
    await tester.pump();
    expect(find.byType(SingleChildScrollView), findsOneWidget);
    expect(find.byType(SelectableText), findsOneWidget);
    expect(tester.getRect(find.byType(OutputBox)).height, lessThanOrEqualTo(281));
  });

  testWidgets('QToast distinguishes error semantics and stays readable longer', (tester) async {
    final p = QPalette.light;
    bool done = false;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Stack(children: [
          QToast('检查更新失败', p: p, icon: 'infoCircle',
            iconColor: p.destructive, onDone: () => done = true),
        ]),
      ),
    ));
    await tester.pump();
    expect(find.text('检查更新失败'), findsOneWidget);
    final state = tester.state<State>(find.byType(QToast));
    expect((state as dynamic).displayDuration, const Duration(milliseconds: 2200));
    await tester.pump(const Duration(milliseconds: 2300));
    expect(done, true);
  });

  testWidgets('submenu closes when tapping blank space around it', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('nav-parent-search')));
    await tester.pump(const Duration(milliseconds: 220));
    await tester.tap(find.byKey(const ValueKey('nav-parent-tools')));
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.byKey(const ValueKey('nav-child-recent')), findsOneWidget);
    // 点子菜单右侧空白即可收起，不触碰任何原有按钮
    final rect = tester.getRect(find.byKey(const ValueKey('nav-child-recent')));
    await tester.tapAt(Offset(rect.right + 60, rect.center.dy));
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.byKey(const ValueKey('nav-child-recent')), findsNothing);
  });

  testWidgets('search suggestion chip moves caret to end of keyword', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('nav-parent-search')));
    await tester.pump(const Duration(milliseconds: 220));
    await tester.tap(find.text('JSON').first);
    await tester.pump();
    final field = tester.widget<TextField>(find.byKey(const ValueKey('search-field')));
    expect(field.controller!.text, 'JSON');
    expect(field.controller!.selection.baseOffset, 4);
  });
}

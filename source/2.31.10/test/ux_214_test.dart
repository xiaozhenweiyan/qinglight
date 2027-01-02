import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/main.dart';
import 'package:qinglight/notes_editor.dart';
import 'package:qinglight/notes_store.dart';
import 'package:qinglight/registry.dart';
import 'package:qinglight/store.dart';
import 'package:qinglight/theme.dart';
import 'package:qinglight/tool_bundle.dart';

void main() {
  final repo = NotesRepository.instance;
  setUp(() {
    final w = TestWidgetsFlutterBinding.ensureInitialized();
    w.window.physicalSizeTestValue = const Size(390, 844);
    w.window.devicePixelRatioTestValue = 1.0;
    if (toolRegistry.all.isEmpty) registerBuiltInTools(toolRegistry);
    Store.set('notes', []);
    Store.set('log', []);
    repo.load();
    addTearDown(() {
      repo.flush();
      w.window.clearPhysicalSizeTestValue();
      w.window.clearDevicePixelRatioTestValue();
    });
  });

  testWidgets('390px wide pages switch without layout overflow', (tester) async {
    final overflows = <String>[];
    final prev = FlutterError.onError;
    FlutterError.onError = (details) {
      final s = details.exceptionAsString();
      if (s.contains('overflowed by')) overflows.add(s);
    };
    addTearDown(() => FlutterError.onError = prev);
    await tester.pumpWidget(const QingLightApp());
    await tester.pump(const Duration(milliseconds: 400));
    for (final key in ['nav-parent-search', 'nav-parent-surf', 'nav-parent-tools', 'nav-parent-settings', 'nav-parent-account']) {
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(overflows, isEmpty);
  });

  testWidgets('editor shows autosave state and renders preview on demand', (tester) async {
    final note = repo.createNote(title: '');
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: NotesEditor(
        note: note,
        p: QPalette.light,
        onToast: (_) {},
        onWikiTap: (_) {},
      )),
    ));
    await tester.pump();
    expect(find.text('已保存'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('note-source-field')), '# 标题一\n\n正文内容');
    await tester.pump();
    expect(find.text('保存中'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('已保存'), findsOneWidget);

    await tester.tap(find.byTooltip('预览 Markdown'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byWidgetPredicate((w) =>
        (w is Text && (w.data ?? '').contains('标题一')) ||
        (w is RichText && w.text.toPlainText().contains('标题一'))), findsWidgets);
    expect(find.byTooltip('返回编辑'), findsOneWidget);
  });
}

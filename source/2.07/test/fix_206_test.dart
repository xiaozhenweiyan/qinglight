import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/notes_editor.dart';
import 'package:qinglight/notes_markdown.dart';
import 'package:qinglight/notes_store.dart';
import 'package:qinglight/store.dart';
import 'package:qinglight/theme.dart';

/// 本轮（2.06）回归测试：
/// 编辑区是「整篇输入」的一个普通多行文本域，不再按行拆成一个个小块；
/// 写完点「预览 Markdown」才渲染。
void main() {
  final repo = NotesRepository.instance;

  setUp(() async {
    final w = TestWidgetsFlutterBinding.ensureInitialized();
    await Store.init();
    w.window.physicalSizeTestValue = const Size(390, 844);
    w.window.devicePixelRatioTestValue = 1.0;
    Store.set('notes', []);
    Store.set('notes_notebooks', []);
    Store.set('notes_tags', []);
    Store.set('notes_inbox', []);
    repo.load();
    addTearDown(() {
      repo.flush();
      w.window.clearPhysicalSizeTestValue();
      w.window.clearDevicePixelRatioTestValue();
    });
  });

  testWidgets('编辑区是单个整篇输入框，不再一行一个块', (tester) async {
    final n = repo.createNote(title: '整篇输入测试');
    n.blocks = [NoteBlock(text: '**粗体** 内容')];
    n.syncBody();
    repo.markChanged(immediate: true);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: NotesEditor(
          note: n,
          p: QPalette.light,
          onToast: (_) {},
          onWikiTap: (_) {},
        ),
      ),
    ));
    await tester.pumpAndSettle();

    // 整篇输入框存在，且没有块级 Tile（不再一行一个输入框 + 拖动手柄）
    expect(find.byKey(const ValueKey('note-source-field')), findsOneWidget);
    expect(find.byType(NoteBlockTile), findsNothing);

    // 输入多行 Markdown，仍然只有一个输入框，内容原样保留
    const md = '# 标题\n\n- 列表一\n- 列表二\n\n**粗体**与*斜体*';
    await tester.enterText(find.byKey(const ValueKey('note-source-field')), md);
    await tester.pump();

    expect(find.byKey(const ValueKey('note-source-field')), findsOneWidget);
    expect(find.byType(NoteBlockTile), findsNothing);
    expect(n.body, md);
    // 解析成块供预览与列表使用
    expect(n.blocks.length, greaterThanOrEqualTo(3));
    expect(n.blocks.first.type, 'heading');

    // 点「预览 Markdown」才渲染
    expect(find.byType(NoteMarkdownView), findsNothing);
    await tester.tap(find.byTooltip('预览 Markdown'));
    await tester.pumpAndSettle();
    expect(find.byType(NoteMarkdownView), findsOneWidget);
    expect(find.byTooltip('返回编辑'), findsOneWidget);

    repo.flush(); // 清掉防抖保存定时器
    await tester.pump();
  });

  testWidgets('工具栏按钮插入到整篇文本域光标处', (tester) async {
    final n = repo.createNote(title: '插入测试');
    n.blocks = [NoteBlock(text: '')];
    n.syncBody();
    repo.markChanged(immediate: true);

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: NotesEditor(
          note: n,
          p: QPalette.light,
          onToast: (_) {},
          onWikiTap: (_) {},
        ),
      ),
    ));
    await tester.pumpAndSettle();

    final field = find.byKey(const ValueKey('note-source-field'));
    await tester.enterText(field, '一段文字');
    await tester.pump();

    // 光标放到末尾后点「粗体」：应包裹选中/插入标记，而不是新建块
    final controller = tester.widget<TextField>(field).controller!;
    controller.selection = TextSelection.collapsed(offset: controller.text.length);
    await tester.pump();

    await tester.tap(find.byTooltip('粗体'));
    await tester.pumpAndSettle();
    expect(n.body.contains('**文本**'), true);
    expect(find.byType(NoteBlockTile), findsNothing);

    repo.flush(); // 清掉防抖保存定时器
    await tester.pump();
  });
}

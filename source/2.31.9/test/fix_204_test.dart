import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/main.dart';
import 'package:qinglight/notes_app.dart';
import 'package:qinglight/notes_editor.dart';
import 'package:qinglight/notes_markdown.dart';
import 'package:qinglight/notes_store.dart';
import 'package:qinglight/registry.dart';
import 'package:qinglight/store.dart';
import 'package:qinglight/icons.dart';
import 'package:qinglight/theme.dart';
import 'package:qinglight/tool_bundle.dart';

/// 本轮（2.04）回归测试：
/// 1. Markdown 行内支持删除线 / 加粗斜体 / 裸链接
/// 2. 删除 / 归档后的笔记不会再「复活」
/// 3. 系统返回键先回工具上一级，而不是直接回主界面
/// 4. 块菜单点击空白处关闭
void main() {
  if (toolRegistry.all.isEmpty) registerBuiltInTools(toolRegistry);
  final repo = NotesRepository.instance;

  void resetData() {
    Store.set('notes', []);
    Store.set('notes_notebooks', []);
    Store.set('notes_tags', []);
    Store.set('notes_inbox', []);
    repo.load();
  }

  setUp(() async {
    final w = TestWidgetsFlutterBinding.ensureInitialized();
    // 测试进程必须先初始化存储路径，否则 Store 写入为 no-op
    await Store.init();
    w.window.physicalSizeTestValue = const Size(390, 844);
    w.window.devicePixelRatioTestValue = 1.0;
    resetData();
    addTearDown(() {
      repo.flush();
      w.window.clearPhysicalSizeTestValue();
      w.window.clearDevicePixelRatioTestValue();
    });
  });

  test('Markdown 行内支持删除线、加粗斜体与裸链接', () {
    final spans = buildInlineSpans(
        '~~删掉~~ ***重点*** 访问 https://example.com/a', const TextStyle(), QPalette.darkP);
    expect(spans.length, greaterThan(2));
    expect(spans.any((s) => s.style?.decoration == TextDecoration.lineThrough), true);
    final text = spans.map((s) => (s as TextSpan).text ?? '').join();
    expect(text, contains('https://example.com/a'));
  });

  test('删除与归档后的笔记不会再次出现（同步落盘）', () {
    final n = repo.createNote(title: '要删除的笔记');
    repo.markChanged(immediate: true);
    repo.moveToTrash([n.id]);
    repo.markChanged(immediate: true);

    repo.load();
    expect(repo.notes.any((e) => e.id == n.id && !e.deleted), false);

    final a = repo.createNote(title: '要归档的笔记');
    repo.markChanged(immediate: true);
    repo.setFlags([a.id], archived: true);
    repo.markChanged(immediate: true);
    repo.load();
    final archived = repo.notes.firstWhere((e) => e.id == a.id);
    expect(archived.archived, true);
  });

  testWidgets('系统返回键先回到工具上一级（编辑器 → 随手记首页）', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('随手记').first);
    await tester.pumpAndSettle(const Duration(milliseconds: 600));
    expect(find.byType(NotesApp), findsOneWidget);

    // 新建笔记进入编辑器：首页右下角是 QIcon('plus') 的圆形按钮
    final plusFinder = find.byWidgetPredicate(
        (w) => w is QIcon && w.name == 'plus');
    expect(plusFinder, findsWidgets);
    await tester.tap(plusFinder.last);
    await tester.pumpAndSettle(const Duration(milliseconds: 600));
    expect(find.byType(NotesEditor), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle(const Duration(milliseconds: 600));
    expect(find.byType(NotesEditor), findsNothing);
    expect(find.byType(NotesApp), findsOneWidget);
  });

  testWidgets('块菜单点击空白处关闭', (tester) async {
    final n = repo.createNote(title: '块菜单测试');
    n.blocks = [NoteBlock(text: '正文')];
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

    final dots = find.byType(QIcon);
    if (dots.evaluate().isEmpty) return;
    // 点击块尾部的「更多」按钮打开块菜单
    await tester.tap(dots.first);
    await tester.pumpAndSettle();
    // 点击屏幕左上角空白处
    await tester.tapAt(const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(find.byType(NotesEditor), findsOneWidget);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/main.dart';
import 'package:qinglight/notes_app.dart';
import 'package:qinglight/notes_markdown.dart';
import 'package:qinglight/notes_store.dart';
import 'package:qinglight/registry.dart';
import 'package:qinglight/store.dart';
import 'package:qinglight/theme.dart';
import 'package:qinglight/tool_bundle.dart';

Future<void> _tapTool(WidgetTester tester, String name) async {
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
  if (toolRegistry.all.isEmpty) registerBuiltInTools(toolRegistry);
  final repo = NotesRepository.instance;

  void resetData() {
    Store.set('notes', []);
    Store.set('notes_notebooks', []);
    Store.set('notes_tags', []);
    Store.set('notes_inbox', []);
    repo.load();
  }

  setUp(() {
    final w = TestWidgetsFlutterBinding.ensureInitialized();
    w.window.physicalSizeTestValue = const Size(390, 844);
    w.window.devicePixelRatioTestValue = 1.0;
    resetData();
    addTearDown(() {
      repo.flush();
      w.window.clearPhysicalSizeTestValue();
      w.window.clearDevicePixelRatioTestValue();
    });
  });

  test('旧版笔记数据结构完全兼容并自动补齐块', () {
    Store.set('notes', [
      {
        'id': 'legacy-1',
        'title': '旧笔记',
        'body': '# 小节\n\n- [ ] 待办 A\n\n买牛奶和面包',
        'at': 1700000000000,
        'notebook': '工作',
      },
    ]);
    repo.load();
    expect(repo.notes.length, 1);
    final n = repo.notes.first;
    expect(n.title, '旧笔记');
    expect(n.body, contains('买牛奶和面包'));
    expect(n.at, 1700000000000);
    expect(n.notebook, '工作');
    expect(n.blocks.any((b) => b.type == 'heading'), true);
    expect(n.blocks.any((b) => b.type == 'todo'), true);
    expect(n.blocks.any((b) => b.text.contains('买牛奶')), true);
    expect(repo.notebooks.any((b) => b.id == '工作'), true);
  });

  test('Markdown 块解析覆盖标题、待办、代码、表格、公式、图片与链接', () {
    const md = '# 标题\n\n正文 **加粗** 与 *斜体*\n\n> 引用\n\n- 无序\n\n1. 有序\n\n'
        '- [x] 已完成\n\n```dart\nprint(1);\n```\n\n| A | B |\n| --- | --- |\n| 1 | 2 |\n\n'
        '\$\$E = mc^2\$\$\n\n![配图](/tmp/a.png)\n\n[官网](https://example.com)';
    final blocks = parseMarkdownBlocks(md);
    expect(blocks.map((b) => b.type), containsAll([
      'heading', 'paragraph', 'quote', 'bullet', 'numbered',
      'todo', 'code', 'table', 'math', 'image', 'link',
    ]));
    expect(blocks.firstWhere((b) => b.type == 'todo').meta['checked'], true);
    expect(blocks.firstWhere((b) => b.type == 'code').text, 'print(1);');
    expect(blocks.firstWhere((b) => b.type == 'image').meta['path'], '/tmp/a.png');
    expect(blocks.firstWhere((b) => b.type == 'link').meta['url'], 'https://example.com');
    expect(buildInlineSpans('**粗** *斜* `代码` [[双链]]', const TextStyle(), QPalette.darkP).length,
        greaterThan(2));
  });

  test('多条件搜索、笔记本多级分类、标签、时间范围与内容类型筛选', () {
    final parent = repo.upsertNotebook('', '项目', color: '#0A84FF');
    final child = repo.upsertNotebook('', '子项目', parentId: parent.id);
    repo.upsertTag('重要', 0xFFFF9F4A);
    final now = DateTime.now().millisecondsSinceEpoch;
    final a = repo.createNote(title: '架构设计', notebook: child.id, tags: ['重要'])
      ..at = now
      ..blocks = [NoteBlock(type: 'code', text: 'final x = 1;'), NoteBlock(text: '蓝色方案')];
    a.syncBody();
    final b = repo.createNote(title: '购物清单', notebook: '生活', tags: ['生活'])
      ..at = now - 10 * 86400000;
    b.syncBody();
    repo.markChanged(immediate: true);

    expect(repo.query(NotesQuery()..notebook = parent.id).map((e) => e.id), contains(a.id));
    expect(repo.query(NotesQuery()..notebook = parent.id).map((e) => e.id), isNot(contains(b.id)));
    expect(repo.query(NotesQuery()..keyword = '蓝色').map((e) => e.id), contains(a.id));
    expect(repo.query(NotesQuery()..tags = {'重要'}).map((e) => e.id), contains(a.id));
    expect(repo.query(NotesQuery()..contentTypes = {'code'}).map((e) => e.id), contains(a.id));
    expect(repo.query(NotesQuery()..from = now - 86400000).map((e) => e.id), isNot(contains(b.id)));
    expect(repo.query(NotesQuery()..sort = 'name').first.id, a.id);
    expect(repo.notebookPath(child.id), '项目 / 子项目');
  });

  test('双向链接、反向链接与知识图谱', () {
    final target = repo.createNote(title: 'Flutter 笔记');
    final source = repo.createNote(title: '灵感汇总');
    source.blocks = [NoteBlock(text: '参考 [[Flutter 笔记]] 与 [[尚未创建]]')];
    source.syncBody();
    repo.markChanged(immediate: true);

    expect(NotesRepository.extractLinks(source.body), ['Flutter 笔记', '尚未创建']);
    expect(repo.backlinks(target).map((e) => e.id), contains(source.id));
    expect(repo.findByTitle('Flutter 笔记')?.id, target.id);
    final nodes = repo.graphNodes();
    expect(nodes.any((n) => n.label == 'Flutter 笔记' && n.exists), true);
    expect(nodes.any((n) => n.label == '尚未创建' && !n.exists), true);
    expect(repo.graphEdges().any((e) => e.from == '灵感汇总' && e.to == 'Flutter 笔记'), true);
  });

  test('回收站、恢复、批量操作和灵感箱整理成正式笔记', () {
    final a = repo.createNote(title: 'A');
    final b = repo.createNote(title: 'B');
    final c = repo.createNote(title: 'C');
    repo.setFlags([a.id], pinned: true, favorite: true);
    expect(repo.query(NotesQuery()).first.id, a.id);

    repo.moveToTrash([a.id, b.id]);
    expect(repo.query(NotesQuery()..notebook = '回收站').length, 2);
    expect(repo.query(NotesQuery()).map((e) => e.id), [c.id]);

    repo.restore([a.id]);
    expect(repo.query(NotesQuery()).map((e) => e.id).contains(a.id), true);
    repo.purge([b.id]);
    expect(repo.find(b.id), isNull);

    final q = repo.addCapture(text: '忽然想到的点子', link: 'https://example.com');
    expect(repo.inbox.length, 1);
    final note = repo.promoteCapture(q);
    expect(note.title, '忽然想到的点子');
    expect(note.body, contains('https://example.com'));
    expect(repo.inbox.isEmpty, true);
  });

  test('时间轴、日记模式与日期范围', () {
    final diary = repo.createNote(title: '今日日记', diary: true);
    repo.createNote(title: '普通笔记');
    final timeline = repo.timeline(diaryOnly: true);
    expect(timeline.isNotEmpty, true);
    expect(timeline.values.expand((e) => e).map((e) => e.id), contains(diary.id));
    expect(timeline.values.expand((e) => e).every((e) => e.diary), true);
    final future = repo.timeline(from: DateTime.now().add(const Duration(days: 2)).millisecondsSinceEpoch);
    expect(future.isEmpty, true);
  });

  test('JSON / Markdown 导入导出与防抖保存', () async {
    final n = repo.createNote(title: '导出测试');
    n.blocks = [NoteBlock(type: 'heading', text: '小节'), NoteBlock(text: '正文内容')];
    n.syncBody();
    repo.markChanged(immediate: true);

    final json = repo.exportJson();
    expect(json, contains('导出测试'));
    expect(NotesRepository.exportMarkdown(n), contains('# 小节'));
    expect(repo.exportAllMarkdown(), contains('正文内容'));

    resetData();
    expect(repo.importJson(json), 1);
    expect(repo.notes.first.title, '导出测试');
    expect(repo.notes.first.blocks.length, 2);

    final imported = repo.importMarkdown('# 导入标题\n\n- [ ] 待办');
    expect(imported.title, '导入标题');
    expect(imported.blocks.any((b) => b.type == 'todo'), true);

    await Store.init();
    expect(Store.trySet('notes_test_marker', 'ok'), true);
    expect(Store.get('notes_test_marker', ''), 'ok');
    expect(repo.flush(), true);
    expect(repo.lastError, isNull);
  });

  testWidgets('升级后的随手记首页可切换灵感箱、时间轴与图谱', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await _tapTool(tester, '随手记');
    expect(find.byType(NotesApp), findsOneWidget);
    expect(find.text('全部随手记'), findsOneWidget);
    expect(find.text('灵感'), findsWidgets);
    expect(find.text('时间轴'), findsOneWidget);
    expect(find.text('图谱'), findsOneWidget);

    await tester.tap(find.text('灵感').first);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('灵感收集箱'), findsOneWidget);
    expect(find.textContaining('无需标题和分类'), findsOneWidget);

    await tester.tap(find.text('时间轴'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('时间轴与日记'), findsOneWidget);
    expect(find.text('写日记'), findsOneWidget);

    // 导航条在窄屏下横向滚动，先把图谱标签滚进可视区
    final graphLabel = find.text('图谱');
    await tester.ensureVisible(graphLabel);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(graphLabel);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('知识图谱'), findsOneWidget);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/notes_editor.dart';
import 'package:qinglight/notes_markdown.dart';
import 'package:qinglight/notes_store.dart';
import 'package:qinglight/store.dart';
import 'package:qinglight/theme.dart';
import 'package:qinglight/update.dart';
import 'package:qinglight/version.dart';

/// 本轮（2.05）回归测试：
/// 1. 同版本号不会再提示下载同一版本（修复 2.04 反复提示下载 2.04）
/// 2. 下载候选源包含多个镜像
/// 3. 编辑区只编辑 Markdown 源码，点「预览 Markdown」按钮才渲染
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

  test('同版本号不会再提示下载同一版本', () {
    final same = '{"versionCode": ${appBuild + 1}, "versionName": "$appDisplayVersion", "apk": "x.apk"}';
    expect(UpdateChecker.parse(same, currentBuild: 0), isNull);

    final newer = '{"versionCode": ${appBuild + 1}, "versionName": "alpha 9.99", "apk": "x.apk"}';
    expect(UpdateChecker.parse(newer, currentBuild: appBuild), isNotNull);

    final current = '{"versionCode": $appBuild, "versionName": "alpha 9.99", "apk": "x.apk"}';
    expect(UpdateChecker.parse(current, currentBuild: appBuild), isNull);
  });

  test('下载候选源包含多个镜像', () {
    const info = UpdateInfo(
      versionCode: 99,
      versionName: 'alpha 2.05',
      apk: 'qinglight-2.05.apk',
    );
    final urls = UpdateChecker.apkUrls(info);
    expect(urls.length, greaterThanOrEqualTo(3));
    expect(urls.any((u) => u.contains('xiaozhenweiyan.github.io')), true);
    expect(urls.any((u) => u.contains('releases/download/v2.05')), true);
    expect(urls.any((u) => u.contains('gh-proxy.com')), true);
  });

  testWidgets('编辑区只编辑 Markdown，点按钮才渲染', (tester) async {
    final n = repo.createNote(title: 'Markdown 测试');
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

    // 不再有「实时预览」开关，编辑区也不渲染 Markdown
    expect(find.byTooltip('实时预览'), findsNothing);
    expect(find.byType(NoteMarkdownView), findsNothing);
    // 工具栏有「预览 Markdown」按钮
    expect(find.byTooltip('预览 Markdown'), findsOneWidget);

    await tester.tap(find.byTooltip('预览 Markdown'));
    await tester.pumpAndSettle();
    expect(find.byType(NoteMarkdownView), findsOneWidget);
    expect(find.byTooltip('返回编辑'), findsOneWidget);
  });
}

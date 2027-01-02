import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/layout.dart';
import 'package:qinglight/main.dart';
import 'package:qinglight/panels.dart';
import 'package:qinglight/registry.dart';
import 'package:qinglight/settings_page.dart';
import 'package:qinglight/store.dart';
import 'package:qinglight/tools.dart';
import 'package:qinglight/version.dart';

/// 2.31.11：快捷目录、网格居中与可设对齐、计算器结果上移、
/// 设置页背景加蒙版与「关于」/反馈邮箱、文本工具完善、
/// 分类内长按拖动、「更多」复用当前排列方式。
void main() {
  Future<void> setup(WidgetTester tester) async {
    tester.binding.window.physicalSizeTestValue = const Size(390, 844);
    tester.binding.window.devicePixelRatioTestValue = 1.0;
    addTearDown(() {
      tester.binding.window.clearPhysicalSizeTestValue();
      tester.binding.window.clearDevicePixelRatioTestValue();
    });
    Store.set('layout', layoutGrid);
    Store.set('gridAlign', gridAlignCenter);
    Store.set('toolOrder', []);
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
  }

  Future<void> tapNav(WidgetTester tester, String label) async {
    final keys = <String, String>{
      '搜索': 'nav-parent-search', '冲浪': 'nav-parent-surf',
      '工具': 'nav-parent-tools', '设置': 'nav-parent-settings',
      '个人': 'nav-parent-account',
    };
    await tester.tap(find.byKey(ValueKey(keys[label]!)));
    await tester.pump(const Duration(milliseconds: 420));
  }

  test('版本号按第三位递增', () {
    expect(appVersion, '2.31.15');
    expect(appBuild, 73);
    expect(appDisplayVersion, 'alpha 2.31.15');
  });

  testWidgets('首页提供快捷目录条与全量索引弹层，不打字也能一键定位', (tester) async {
    await setup(tester);
    expect(find.byKey(const ValueKey('quick-catalog-strip')), findsOneWidget);
    final strip = find.byKey(const ValueKey('quick-catalog-strip'));
    expect(find.descendant(of: strip, matching: find.text('目录')), findsOneWidget);
    // 横向列表按视口懒加载，验证首屏可见的前几个分类胶囊
    for (final g in toolRegistry.groups.take(4)) {
      expect(find.descendant(of: strip, matching: find.text(g)),
          findsOneWidget, reason: '快捷目录应包含分类「$g」');
    }
    // 点「目录」打开全量索引：含全部分类与所有工具，且复用当前网格排列
    await tester.tap(find.descendant(
      of: find.byKey(const ValueKey('quick-catalog-strip')),
      matching: find.text('目录'),
    ));
    await tester.pump();
    expect(find.byKey(const ValueKey('quick-catalog-card')), findsOneWidget);
    expect(find.descendant(
      of: find.byKey(const ValueKey('quick-catalog-card')),
      matching: find.byWidgetPredicate((w) => w.runtimeType.toString() == '_GridTile'),
    ), findsNWidgets(toolRegistry.all.length));
    // 弹层内点工具直接打开
    await tester.tap(find.descendant(
      of: find.byKey(const ValueKey('quick-catalog-card')),
      matching: find.text('文本替换'),
    ));
    await tester.pump();
    expect(find.byType(ToolSheet), findsOneWidget);

    // 点击吸顶分类胶囊定位到对应分组，无异常
    await tester.tap(find.descendant(
      of: find.byKey(const ValueKey('quick-catalog-strip')),
      matching: find.text('文本'),
    ));
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
  });

  testWidgets('网格默认统一居中，并可切换居中 / 左对齐 / 右对齐', (tester) async {
    await setup(tester);
    Finder gridTiles() => find.byWidgetPredicate(
          (w) => w.runtimeType.toString() == '_GridTile');
    expect(gridTiles(), findsNWidgets(toolRegistry.all.length));
    // 分类标题默认居中（与网格同轴），不再「居中加向左对齐」
    final heads = tester.widgetList<Text>(find.descendant(
          of: find.byType(ToolCatalog), matching: find.byType(Text)))
        .where((t) => toolRegistry.groups.contains(t.data)).toList();
    expect(heads.isNotEmpty, true);
    for (final h in heads) {
      expect(h.textAlign, TextAlign.center, reason: '默认网格标题应居中：${h.data}');
    }
    // 打开排列弹层，新增对齐方式选项
    await tester.tap(find.descendant(
      of: find.byKey(const ValueKey('catalog-switch-bar')),
      matching: find.text('网格'),
    ));
    await tester.pump();
    expect(find.text('网格对齐方式'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('grid-align-left')));
    await tester.pump();
    expect(Store.get('gridAlign', gridAlignCenter), gridAlignLeft);
    await tester.tap(find.text('完成'));
    await tester.pump(const Duration(milliseconds: 300));
    final leftHeads = tester.widgetList<Text>(find.descendant(
          of: find.byType(ToolCatalog), matching: find.byType(Text)))
        .where((t) => toolRegistry.groups.contains(t.data)).toList();
    expect(leftHeads.any((t) => t.textAlign == TextAlign.left), true,
        reason: '切到左对齐后分类标题应左对齐');
    await tapNav(tester, '设置');
    expect(find.text('网格 · 左对齐'), findsWidgets);
  });

  testWidgets('计算器输出框上移到按键区上方', (tester) async {
    await setup(tester);
    final calcTile = find.descendant(
      of: find.byType(ToolCatalog), matching: find.text('计算器'));
    await tester.ensureVisible(calcTile);
    await tester.pump();
    await tester.tap(calcTile);
    await tester.pump();
    final resultRect = tester.getRect(find.byKey(const ValueKey('calc-result-card')));
    final keyRect = tester.getRect(find.byKey(const ValueKey('calc-key-7')));
    expect(resultRect.top, lessThan(keyRect.top),
        reason: '结果输出框应位于按键区上方');
    final inputRect = tester.getRect(find.byKey(const ValueKey('calc-expr-input')));
    expect(resultRect.top, greaterThan(inputRect.bottom),
        reason: '结果输出框应紧跟算式输入框下方');
    await tester.enterText(find.byKey(const ValueKey('calc-expr-input')), '(12 + 8) * 3 / 4');
    await tester.pump();
    expect(find.text('15'), findsWidgets);
  });

  testWidgets('设置页背景加蒙版，不使用模糊，且含「关于」与反馈邮箱', (tester) async {
    await setup(tester);
    await tapNav(tester, '设置');
    expect(find.byKey(const ValueKey('settings-backdrop-image')), findsOneWidget);
    expect(find.byKey(const ValueKey('settings-backdrop-veil')), findsOneWidget);
    expect(find.descendant(
      of: find.byType(SettingsPage),
      matching: find.byType(BackdropFilter),
    ), findsNothing, reason: '设置页绝不模糊 UI，只对背景加蒙版');
    expect(find.byKey(const ValueKey('settings-about')), findsOneWidget);
    expect(find.text('xiaozhen.weiyan@gmail.com'), findsOneWidget);

    await tester.ensureVisible(find.byKey(const ValueKey('settings-about')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('settings-about')));
    await tester.pump();
    expect(find.byKey(const ValueKey('settings-about-card')), findsOneWidget);
    expect(find.descendant(
      of: find.byKey(const ValueKey('settings-about-card')),
      matching: find.text('xiaozhen.weiyan@gmail.com'),
    ), findsOneWidget);
    expect(find.textContaining(appVersion), findsWidgets);
  });

  testWidgets('「更多」弹层严格复用当前工具排列方式', (tester) async {
    await setup(tester);
    Future<void> openMore() async {
      await tester.ensureVisible(find.text('更多').first);
      await tester.tap(find.text('更多').first);
      await tester.pump();
    }
    Future<void> closeMore() async {
      await tester.tapAt(const Offset(200, 60));
      await tester.pump();
    }
    // 网格模式 -> 更多里是网格
    await openMore();
    expect(find.descendant(
      of: find.byKey(const ValueKey('group-sheet-card')),
      matching: find.byWidgetPredicate((w) => w.runtimeType.toString() == '_GridTile'),
    ), findsWidgets);
    await closeMore();

    Future<void> pickLayout(String label) async {
      await tester.tap(find.descendant(
        of: find.byKey(const ValueKey('catalog-switch-bar')),
        matching: find.byWidgetPredicate((w) =>
            w is Text && ['网格', '胶囊', '双列'].contains(w.data)),
      ));
      await tester.pump();
      await tester.tap(find.descendant(
        of: find.byType(LayoutPickerSheet), matching: find.text(label)));
      await tester.pump();
      await tester.tap(find.descendant(
        of: find.byType(LayoutPickerSheet), matching: find.text('完成')));
      await tester.pump(const Duration(milliseconds: 300));
    }

    // 胶囊模式 -> 更多里是胶囊行
    await pickLayout('胶囊');
    await openMore();
    expect(find.descendant(
      of: find.byKey(const ValueKey('group-sheet-card')),
      matching: find.byType(CapsuleButton),
    ), findsWidgets);
    await closeMore();

    // 双列模式 -> 更多里是双列卡片
    await pickLayout('双列');
    await openMore();
    expect(find.descendant(
      of: find.byKey(const ValueKey('group-sheet-card')),
      matching: find.byWidgetPredicate((w) => w.runtimeType.toString() == '_TwoColTile'),
    ), findsWidgets);
  });

  testWidgets('文本类工具全部增强：明细、替换、行号与查重', (tester) async {
    await setup(tester);
    // 纯函数覆盖
    expect(countDetails('你好 hello\n\n第二行').length, 8);
    expect(snakeCase('helloWorld 测试'), 'hello_world_测试');
    expect(camelCase('hello_world 测试'), 'helloWorld测试');
    expect(reverseEachLine('ab\ncd'), 'ba\ndc');
    expect(reverseWords('a b c'), 'c b a');
    expect(squeezeSpaces('a  \t  b'), 'a b');
    expect(dedupeLinesIgnoreCase('Foo\nfoo\nBAR'), 'Foo\nBAR');
    expect(duplicateLines('a\na\nb'), 'a ×2');
    expect(numberLines('a\n\nb'), '1. a\n\n2. b');
    expect(jsonStats('{"a":1,"b":[2,3]}').text, '对象 1 · 数组 1 · 键 2 · 值 3');

    // 新工具已注册并进入目录
    expect(toolRegistry.byId('replace').name, '文本替换');
    expect(toolRegistry.byId('numberLines').name, '行号标注');
    await tester.tap(find.descendant(
      of: find.byType(ToolCatalog),
      matching: find.text('文本替换'),
    ));
    await tester.pump();
    await tester.enterText(find.byKey(const ValueKey('replace-input')), 'Hi Hello hello');
    await tester.pump();
    await tester.enterText(find.byKey(const ValueKey('replace-from')), 'hello');
    await tester.pump();
    await tester.enterText(find.byKey(const ValueKey('replace-to')), '世界');
    await tester.pump();
    final out = tester.widget<SelectableText>(find.descendant(
      of: find.byKey(const ValueKey('replace-result')),
      matching: find.byType(SelectableText),
    ));
    expect(out.data, 'Hi 世界 世界');
    expect(find.textContaining('命中 2 处'), findsOneWidget);
  });

  testWidgets('长按某一类工具可在该分类内拖动排序并持久化', (tester) async {
    await setup(tester);
    final tiles = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_GridTile');
    final before = tester.widgetList(tiles).map((e) {
      // _GridTile 的 tool 是私有字段，通过文本找到其显示名
      return e;
    }).length;
    expect(before, toolRegistry.all.length);

    // 定位「文本」分类里的第一个工具「JSON 格式化」与第二个「字数统计」
    final firstTile = find.descendant(
      of: find.byType(ToolCatalog),
      matching: find.text('JSON 格式化'),
    );
    await tester.ensureVisible(firstTile);
    await tester.pump(const Duration(milliseconds: 600));
    final firstCenter = tester.getCenter(firstTile);
    final gesture = await tester.startGesture(firstCenter);
    await tester.pump(const Duration(milliseconds: 650)); // 触发长按
    await gesture.moveBy(const Offset(90, 0));
    await tester.pump();
    await gesture.up();
    await tester.pump();
    final saved = Store.get<dynamic>('toolOrder', []);
    expect(saved, isA<List>());
    expect((saved as List).isNotEmpty, true, reason: '拖动排序后应持久化自定义顺序');
    expect(tester.takeException(), isNull);
    // 避免本次拖动写入的顺序污染同一测试进程里的后续用例
    addTearDown(() => Store.set('toolOrder', null));
  });
}

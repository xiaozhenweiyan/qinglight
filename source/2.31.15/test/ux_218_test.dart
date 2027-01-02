import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/main.dart';
import 'package:qinglight/panels.dart';
import 'package:qinglight/glass.dart';
import 'package:qinglight/icons.dart';
import 'package:qinglight/registry.dart';
import 'package:qinglight/store.dart';
import 'package:qinglight/theme.dart';
import 'package:qinglight/widgets.dart';
import 'package:qinglight/tool_bundle.dart';

Future<void> _tapTool(WidgetTester tester, String name) async {
  final finder = find.text(name).first;
  final tile = find.ancestor(of: finder, matching: find.byType(QPressable)).first;
  // 把工具格直接定位到视口中部，避免滚动落点贴在顶部/底部悬浮层边缘
  final state = Scrollable.of(tester.element(finder))!;
  for (int attempt = 0; attempt < 6; attempt++) {
    final tileBox = tester.renderObject<RenderBox>(tile);
    final tileCenter = tileBox.localToGlobal(tileBox.size.center(Offset.zero));
    final viewportTop = tester.getRect(find.byWidget(state.widget)).top;
    final viewportCenter = viewportTop + state.position.viewportDimension / 2;
    state.position.jumpTo(state.position.pixels + tileCenter.dy - viewportCenter);
    if (state.position is ScrollPositionWithSingleContext) {
      (state.position as ScrollPositionWithSingleContext).goIdle();
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    final hit = tester.hitTestOnBinding(tester.getCenter(finder)).path;
    if (hit.any((e) => e.target == tester.renderObject<RenderBox>(finder))) break;
  }
  await tester.tap(tile);
  for (int i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _back(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('tool-back')));
  for (int i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  if (toolRegistry.all.isEmpty) registerBuiltInTools(toolRegistry);

  setUp(() {
    Store.set('log', []);
    Store.set('darkMode', 1);
    Store.set('bgColor', null);
    Store.set('accent', 'orange');
    Store.set('buttonColor', 0xFFFF9F4A);
    Store.set('chrono_state', null);
  });

  testWidgets('每一个声明式表单工具都有可见结果区', (tester) async {
    int checked = 0;
    for (final tool in toolRegistry.all) {
      final form = tool.form;
      if (form == null) continue;
      checked++;
      final ctx = ToolContext(
        p: QPalette.darkP,
        seed: '',
        onToast: (_) {},
        close: () {},
      );
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: ToolFormView(form: form, ctx: ctx))),
      ));
      expect(find.byType(QResultCard), findsOneWidget,
          reason: '${tool.name} 点击动作后必须能看到结果');
    }
    expect(checked, greaterThanOrEqualTo(10));
  });

  testWidgets('表单动作结果可见且可复制', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();

    await _tapTool(tester, '大小写转换');
    await tester.enterText(find.byType(TextField).first, 'hello');
    await tester.tap(find.text('大写'));
    await tester.pump();
    expect(find.text('HELLO'), findsWidgets);
    expect(find.text('大写结果'), findsOneWidget);
    await _back(tester);

    await _tapTool(tester, 'Base64');
    await tester.enterText(find.byType(TextField).first, 'hi');
    await tester.tap(find.descendant(of: find.byType(ButtonRow), matching: find.text('编码')));
    await tester.pump();
    expect(find.text('aGk='), findsWidgets);
    await _back(tester);

    await _tapTool(tester, '文本反转');
    await tester.enterText(find.byType(TextField).first, 'abc');
    await tester.tap(find.text('反转'));
    await tester.pump();
    expect(find.text('cba'), findsWidgets);
  });

  testWidgets('颜色调色台：HEX / RGB 直接调色与互补色、灰度色一体', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();

    await _tapTool(tester, '颜色调色台');
    expect(find.byKey(const ValueKey('color-hex-input')), findsOneWidget);
    expect(find.byKey(const ValueKey('color-r-input')), findsOneWidget);
    expect(find.byKey(const ValueKey('color-g-input')), findsOneWidget);
    expect(find.byKey(const ValueKey('color-b-input')), findsOneWidget);
    expect(find.byKey(const ValueKey('color-tool-wheel')), findsOneWidget);

    // 直接输入 HEX 色号，立即看到颜色与 RGB 数值
    await tester.enterText(find.byKey(const ValueKey('color-hex-input')), '#F97316');
    await tester.pump();
    expect(find.text('#F97316'), findsWidgets);
    expect(find.textContaining('rgb(249, 115, 22)'), findsWidgets);
    // #F97316 的互补色为 #068CE9
    expect(find.text('#068CE9'), findsWidgets);
    expect(find.byKey(const ValueKey('complement-card-gray')), findsOneWidget);

    // RGB 输入反向联动色号与预览
    await tester.enterText(find.byKey(const ValueKey('color-r-input')), '6');
    await tester.enterText(find.byKey(const ValueKey('color-g-input')), '182');
    await tester.enterText(find.byKey(const ValueKey('color-b-input')), '212');
    await tester.pump();
    expect(find.text('#06B6D4'), findsWidgets);
    expect(find.textContaining('rgb(6, 182, 212)'), findsWidgets);

    // 点色轮预设色同样实时联动
    final swatch = find.byKey(const ValueKey('color-swatch-0'));
    await tester.scrollUntilVisible(swatch, 220,
        scrollable: find.descendant(of: find.byType(ToolSheet), matching: find.byType(Scrollable)).first);
    await tester.tap(swatch);
    await tester.pump();

    // 点色卡复制后给出明确反馈
    final inverseCard = find.byKey(const ValueKey('complement-card-inverse'));
    await tester.scrollUntilVisible(inverseCard, 220,
        scrollable: find.descendant(of: find.byType(ToolSheet), matching: find.byType(Scrollable)).first);
    await tester.tap(inverseCard);
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.descendant(
      of: find.byKey(const ValueKey('complement-card-inverse')),
      matching: find.byWidgetPredicate((w) => w is QIcon && w.name == 'checkmark')), findsOneWidget);
  });

  testWidgets('时间戳、金额大写与计算器全部可点可选', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();

    await _tapTool(tester, '时间戳');
    expect(find.descendant(of: find.byType(ToolSheet), matching: find.byType(TextField)), findsNothing);
    expect(find.byKey(const ValueKey('timestamp-wheel')), findsOneWidget);
    expect(find.text('设为现在'), findsOneWidget);
    final secondsCard = find.textContaining(' 秒');
    expect(secondsCard, findsWidgets);
    await tester.tap(find.text('毫秒'));
    await tester.pump();
    expect(find.textContaining(' 毫秒'), findsWidgets);
    await _back(tester);

    await _tapTool(tester, '金额大写');
    await tester.tap(find.text('1234.56'));
    await tester.pump();
    expect(find.text('壹仟贰佰叁拾肆元伍角陆分'), findsWidgets);
    await _back(tester);

    await _tapTool(tester, '计算器');
    for (final key in ['7', '+', '8', '=']) {
      await tester.tap(find.byKey(ValueKey('calc-key-$key')));
      await tester.pump();
    }
    expect(find.text('15'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('calc-key-C')));
    await tester.pump();
    expect(find.text('点按键或输入算式后自动计算'), findsOneWidget);
  });

  testWidgets('新增面板在 390px 窄屏与深浅色下无溢出', (tester) async {
    tester.binding.window.physicalSizeTestValue = const Size(390, 844);
    tester.binding.window.devicePixelRatioTestValue = 1.0;
    addTearDown(() {
      tester.binding.window.clearPhysicalSizeTestValue();
      tester.binding.window.clearDevicePixelRatioTestValue();
    });
    for (final mode in [1, 2]) {
      Store.set('darkMode', mode);
      await tester.pumpWidget(const QingLightApp());
      await tester.pump();
      for (final name in ['颜色调色台', '像素转化', '拼豆转化', '时间戳', '金额大写', '计算器']) {
        await _tapTool(tester, name);
        await tester.pump(const Duration(milliseconds: 200));
        expect(tester.takeException(), isNull, reason: '$name 在模式 $mode 不应溢出');
        await _back(tester);
      }
    }
  });
}

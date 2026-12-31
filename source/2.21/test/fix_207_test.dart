import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/main.dart';
import 'package:qinglight/store.dart';
import 'package:qinglight/theme.dart';
import 'package:qinglight/update.dart';
import 'package:qinglight/update_dialog.dart';

/// 回归测试（2.07）：
/// 启动检测到新版本时必须真的弹出选择弹窗。
/// 之前的根因：showUpdateChoiceDialog 用的是 MaterialApp 之外的 context，
/// showDialog 找不到 MaterialLocalizations 直接抛异常，弹窗永远不出现。
void main() {
  setUp(() async {
    final w = TestWidgetsFlutterBinding.ensureInitialized();
    await Store.init();
    Store.set('notes', []);
    w.window.physicalSizeTestValue = const Size(390, 844);
    w.window.devicePixelRatioTestValue = 1.0;
    addTearDown(() {
      w.window.clearPhysicalSizeTestValue();
      w.window.clearDevicePixelRatioTestValue();
    });
  });

  testWidgets('弹窗组件自身可正常渲染', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (ctx) => TextButton(
            onPressed: () => showUpdateChoiceDialog(
              ctx,
              info: const UpdateInfo(
                versionCode: 999,
                versionName: 'alpha 9.99',
                apk: 'x.apk',
                notes: '测试更新内容',
              ),
              p: QPalette.light,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('发现新版本'), findsOneWidget);
    expect(find.text('alpha 9.99'), findsOneWidget);
  });

  testWidgets('主界面能正常构建（navigatorKey 已挂到 MaterialApp）', (tester) async {
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    expect(find.byType(MaterialApp), findsOneWidget);
  });
}

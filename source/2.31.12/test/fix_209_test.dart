import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/main.dart';
import 'package:qinglight/store.dart';
import 'package:qinglight/update.dart';

/// 回归测试（2.09）：
/// 1. 一进入软件就自动弹出更新弹窗，不需要先去点「设置」；
/// 2. 首次检测失败（冷启动网络没就绪）会自动重试，成功后照样弹窗；
/// 3. 下载候选源以 GitHub Pages 为首，不再包含会返回 403 的 jsDelivr。
void main() {
  const newer = UpdateInfo(
    versionCode: 999,
    versionName: 'alpha 9.99',
    apk: 'qinglight-9.99.apk',
    notes: '测试更新内容',
  );

  setUp(() async {
    final w = TestWidgetsFlutterBinding.ensureInitialized();
    await Store.init();
    Store.set('notes', []);
    w.window.physicalSizeTestValue = const Size(390, 844);
    w.window.devicePixelRatioTestValue = 1.0;
    addTearDown(() {
      UpdateChecker.debugCheck = null;
      w.window.clearPhysicalSizeTestValue();
      w.window.clearDevicePixelRatioTestValue();
    });
  });

  testWidgets('启动后自动弹出更新弹窗（不用点设置）', (tester) async {
    UpdateChecker.debugCheck = () async => const UpdateCheckResult(info: newer);
    await tester.pumpWidget(const QingLightApp());
    await tester.pump(); // 触发 postFrame 回调
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('发现新版本'), findsOneWidget);
    expect(find.text('alpha 9.99'), findsOneWidget);
    expect(find.text('立即更新'), findsOneWidget);
    expect(find.text('稍后更新'), findsOneWidget);
  });

  testWidgets('首次检测失败会自动重试，成功后仍然弹窗', (tester) async {
    var calls = 0;
    UpdateChecker.debugCheck = () async {
      calls++;
      if (calls == 1) return const UpdateCheckResult(error: '无法连接更新服务器');
      return const UpdateCheckResult(info: newer);
    };
    await tester.pumpWidget(const QingLightApp());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1200)); // 等第 2 轮重试
    await tester.pumpAndSettle();
    expect(calls, greaterThan(1));
    expect(find.text('发现新版本'), findsOneWidget);
  });

  test('下载候选源全部保留，双高速源优先、Pages 兜底且不含会 403 的 cdn.jsdelivr.net', () {
    final urls = UpdateChecker.apkUrls(newer);
    expect(urls.first.contains('fastly.jsdelivr.net'), true);
    expect(urls[1].contains('cdn.gh-proxy.org'), true);
    expect(urls.last, 'https://xiaozhenweiyan.github.io/qinglight/qinglight-9.99.apk');
    expect(urls.any((u) => u.contains('gh-proxy.org')), true);
    expect(urls.any((u) => u.contains('gh-proxy.com')), true);
    expect(urls.any((u) => u.contains('ghproxy.net')), true);
    expect(urls.any((u) => u.contains('releases/download')), true);
    expect(urls.any((u) => u.contains('cdn.jsdelivr.net')), false);
    expect(urls.length, 7);
  });
}

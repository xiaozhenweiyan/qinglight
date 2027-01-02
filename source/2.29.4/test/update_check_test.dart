import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/update.dart';
import 'package:qinglight/version.dart';

void main() {
  late HttpServer server;
  late int port;

  setUp(() async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    port = server.port;
    server.listen((req) {
      if (req.uri.path == '/version.json') {
        req.response
          ..statusCode = 200
          ..headers.contentType = ContentType.json
          ..write('{"versionCode":${appBuild + 1},"versionName":"alpha 9.99","apk":"qinglight-9.99.apk","notes":"测试更新"}');
        req.response.close();
      } else {
        req.response.statusCode = 404;
        req.response.close();
      }
    });
  });

  tearDown(() async {
    await server.close(force: true);
  });

  test('checkDetailed 发现新版本并带回更新内容', () async {
    final res = await UpdateChecker.checkDetailed(url: 'http://127.0.0.1:$port/version.json');
    expect(res.failed, isFalse);
    expect(res.hasUpdate, isTrue);
    expect(res.info!.versionName, 'alpha 9.99');
    expect(res.info!.notes, '测试更新');
  });

  test('checkDetailed 对不可达地址返回明确错误而不是“已是最新”', () async {
    // 关闭服务模拟网络不可用
    await server.close(force: true);
    final res = await UpdateChecker.checkDetailed(
      url: 'http://127.0.0.1:$port/version.json',
      retries: 0,
    );
    expect(res.failed, isTrue);
    expect(res.hasUpdate, isFalse);
    expect(res.error, isNotNull);
  });

  test('metaUrl 与 apkUrl 指向 GitHub Pages 且不带 sharecode', () {
    expect(UpdateChecker.metaUrl(), 'https://xiaozhenweiyan.github.io/qinglight/version.json');
    expect(UpdateChecker.apkUrl('qinglight-2.02.apk'),
        'https://xiaozhenweiyan.github.io/qinglight/qinglight-2.02.apk');
  });
}

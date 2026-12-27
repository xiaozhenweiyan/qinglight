import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'version.dart';

class UpdateInfo {
  final int versionCode;
  final String versionName;
  final String apk;
  final String notes;
  const UpdateInfo({
    required this.versionCode,
    required this.versionName,
    required this.apk,
    this.notes = '',
  });
}

/// 访问发布站点 version.json 比对版本，发现新版本后由原生层下载并拉起安装。
class UpdateChecker {
  static const String base = 'https://a748d687ffd8904e8.app.workbuddy.host';
  static const String shareCode = 'DRBVGZ7POL';
  static const MethodChannel _channel = MethodChannel('com.qinglight.qinglight/update');
  static const MethodChannel _events = MethodChannel('com.qinglight.qinglight/updateEvents');

  static String metaUrl() => '$base/version.json?sharecode=$shareCode';

  static String apkUrl(String apk) => '$base/$apk?sharecode=$shareCode';

  /// 解析站点 version.json；返回 null 表示当前已是最新版本。
  static UpdateInfo? parse(String body, {int? currentBuild}) {
    try {
      final data = jsonDecode(body);
      if (data is! Map<String, dynamic>) return null;
      final code = (data['versionCode'] as num?)?.toInt() ?? 0;
      if (code <= (currentBuild ?? appBuild)) return null;
      return UpdateInfo(
        versionCode: code,
        versionName: (data['versionName'] as String?) ?? '',
        apk: (data['apk'] as String?) ?? 'qinglight-$appVersion.apk',
        notes: (data['notes'] as String?) ?? '',
      );
    } catch (_) {
      return null;
    }
  }

  /// 返回 null 表示当前已是最新版本。
  static Future<UpdateInfo?> check({String? url, int? currentBuild}) async {
    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.getUrl(Uri.parse(url ?? metaUrl()));
      final res = await req.close().timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) return null;
      final body = await utf8.decoder.bind(res).join();
      return parse(body, currentBuild: currentBuild);
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }

  /// 由原生层下载 APK 到应用私有目录，回调 0~1 的进度，返回本地文件路径。
  static Future<String?> download(
    UpdateInfo info, {
    void Function(double progress)? onProgress,
  }) async {
    _events.setMethodCallHandler((call) async {
      if (call.method == 'progress' && onProgress != null && call.arguments is Map) {
        final v = (call.arguments as Map)['progress'];
        if (v is num) onProgress(v.toDouble());
      }
    });
    try {
      return await _channel.invokeMethod<String>('downloadApk', {
        'url': apkUrl(info.apk),
        'fileName': info.apk,
      });
    } catch (_) {
      return null;
    } finally {
      _events.setMethodCallHandler(null);
    }
  }

  static Future<bool> install(String path) async {
    try {
      final ok = await _channel.invokeMethod<bool>('installApk', {'path': path});
      return ok == true;
    } catch (_) {
      return false;
    }
  }
}

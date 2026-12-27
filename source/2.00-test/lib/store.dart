import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';

/// 本地持久化：通过原生 MethodChannel 拿到应用私有 filesDir，直接写 JSON 文件。
/// 无任何第三方依赖，也不使用 WebView / localStorage。
class Store {
  static const _channel = MethodChannel('com.qinglight.qinglight/storage');
  static Map<String, dynamic> _data = {};
  static String _path = '';

  static Future<void> init() async {
    try {
      final dir = await _channel.invokeMethod<String>('filesDir');
      _path = '${dir ?? Directory.systemTemp.path}/qinglight.json';
      final f = File(_path);
      if (await f.exists()) {
        final decoded = jsonDecode(await f.readAsString());
        if (decoded is Map<String, dynamic>) _data = decoded;
      }
    } catch (_) {
      _path = '${Directory.systemTemp.path}/qinglight.json';
      try {
        final f = File(_path);
        if (await f.exists()) {
          final decoded = jsonDecode(await f.readAsString());
          if (decoded is Map<String, dynamic>) _data = decoded;
        }
      } catch (_) {}
    }
  }

  /// 应用私有文件目录，用于保存头像图片等本地资源。
  static String get dir => _path.isEmpty
      ? Directory.systemTemp.path
      : Directory(_path).parent.path;

  static T get<T>(String key, T fallback) {
    final v = _data[key];
    return v is T ? v : fallback;
  }

  static void set(String key, dynamic value) {
    _data[key] = value;
    if (_path.isEmpty) return;
    try {
      // 写盘失败不应影响内存状态或抛出未捕获的异步异常
      File(_path).writeAsString(jsonEncode(_data)).catchError((_) {});
    } catch (_) {}
  }
}

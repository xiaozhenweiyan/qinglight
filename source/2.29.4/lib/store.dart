import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';

/// 本地持久化：通过原生 MethodChannel 拿到应用私有 filesDir，直接写 JSON 文件。
/// 无任何第三方依赖，也不使用 WebView / localStorage。
class Store {
  static const _channel = MethodChannel('com.qinglight.qinglight/storage');
  static Map<String, dynamic> _data = {};
  static String _path = '';
  static int _tmpSeq = 0;

  /// 每次写入使用独立临时文件，避免并发写盘时互相覆盖 .tmp。
  static String _nextTmp() =>
      '${_path}.${DateTime.now().microsecondsSinceEpoch}.${_tmpSeq++}.tmp';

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
      // 必须同步写入：异步写盘会与 trySet 的同步写入交错，
      // 导致“旧快照覆盖新数据”（删除/归档后笔记又出现）。
      final tmpPath = _nextTmp();
      final tmp = File(tmpPath);
      tmp.writeAsStringSync(jsonEncode(_data), flush: true);
      tmp.renameSync(_path);
    } catch (_) {}
  }

  /// 同步写盘并返回是否成功；用于随手记这类需要明确感知保存失败的模块。
  /// 写入顺序：先写同目录临时文件再原子替换，避免异常中断导致整份数据损坏。
  static bool trySet(String key, dynamic value) {
    _data[key] = value;
    if (_path.isEmpty) return false;
    try {
      final encoded = jsonEncode(_data);
      final target = File(_path);
      final tmp = File(_nextTmp());
      tmp.writeAsStringSync(encoded, flush: true);
      tmp.renameSync(_path);
      return target.existsSync();
    } catch (_) {
      return false;
    }
  }
}

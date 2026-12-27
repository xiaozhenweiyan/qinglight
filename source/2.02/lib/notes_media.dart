import 'dart:typed_data';
import 'package:flutter/services.dart';

/// 随手记多媒体与文件读写通道；所有平台调用在做测试环境下安全降级。
class NotesMedia {
  static const _channel = MethodChannel('com.qinglight.qinglight/notesMedia');
  static const _avatar = MethodChannel('com.qinglight.qinglight/avatar');

  static Future<Map<String, dynamic>?> pickImage() => _map('pickImage');
  static Future<Map<String, dynamic>?> pickCover() => _map('pickCover');

  static Future<List<Map<String, dynamic>>> pickFiles() async {
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>('pickFiles');
      if (raw == null) return [];
      return raw
          .whereType<Map>()
          .map((e) => e.map((k, v) => MapEntry('$k', v)))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<Map<String, dynamic>?> readText() => _map('readText');

  static Future<bool> exportText(String content, String name) async {
    try {
      final ok = await _channel.invokeMethod<bool>('exportText', {
        'content': content,
        'name': name,
      });
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> openFile(String path) async {
    try {
      final ok = await _channel.invokeMethod<bool>('openFile', {'path': path});
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> openUrl(String url) async {
    try {
      final ok = await _channel.invokeMethod<bool>('openUrl', {'url': url});
      return ok == true;
    } catch (_) {
      return false;
    }
  }

  /// 头像压缩图（保留旧通道，供用户头像等场景继续复用）。
  static Future<Uint8List?> pickAvatarBytes() async {
    try {
      return await _avatar.invokeMethod<Uint8List>('pickImage');
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>?> _map(String method) async {
    try {
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(method);
      if (raw == null) return null;
      return raw.map((k, v) => MapEntry('$k', v));
    } catch (_) {
      return null;
    }
  }
}

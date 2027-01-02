import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'store.dart';

/// 头像图片：从系统相册选取，缩放到 320px 以内后保存到应用私有目录。
class QAvatarImage {
  static const _channel = MethodChannel('com.qinglight.qinglight/avatar');

  /// 调起系统相册；取消或不可用时返回 null。
  static Future<Uint8List?> pick() async {
    try {
      final bytes = await _channel.invokeMethod<Uint8List>('pickImage');
      return bytes;
    } catch (_) {
      return null;
    }
  }

  /// 保存图片并返回文件名，账号资料中只需保存文件名。
  static Future<String?> save(Uint8List bytes) async {
    try {
      final dir = Directory('${Store.dir}/avatars')..createSync(recursive: true);
      final name = 'avatar_${DateTime.now().microsecondsSinceEpoch}.png';
      await File('${dir.path}/$name').writeAsBytes(bytes);
      return name;
    } catch (_) {
      return null;
    }
  }

  static File? file(String? name) {
    if (name == null || name.isEmpty) return null;
    final f = File('${Store.dir}/avatars/$name');
    try {
      return f.existsSync() ? f : null;
    } catch (_) {
      return null;
    }
  }

  /// 圆形头像：有上传图片则显示图片，否则回退到 SVG 图标。
  static Widget circle(String? name, {required double size, required Widget fallback}) {
    final f = file(name);
    if (f == null) return fallback;
    return ClipOval(
      child: Image.file(
        f, width: size, height: size, fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback,
      ),
    );
  }
}

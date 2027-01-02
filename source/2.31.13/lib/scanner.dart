import 'package:flutter/services.dart';

/// 摄像头扫码（二维码 / 常见一维码）：由原生 ZXing 扫码界面完成，
/// 返回识别到的文本；用户取消、拒绝相机权限或设备不支持时返回 null。
class QScanner {
  static const MethodChannel _channel = MethodChannel('com.qinglight.qinglight/scanner');

  static Future<String?> scan() async {
    try {
      final value = await _channel.invokeMethod<String>('openScanner');
      final text = value?.trim() ?? '';
      return text.isEmpty ? null : text;
    } catch (_) {
      return null;
    }
  }
}

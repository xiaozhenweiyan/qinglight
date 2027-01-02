import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'store.dart';

/// ============================================================
/// 双向沙漏 · 应用级计时服务
///
/// 计时不再绑定在工具页的 State 上：
/// 退出工具、切到首页 / 设置 / 冲浪，甚至杀掉进程重开，
/// 都会以绝对时间戳（endAtMs / swStartMs）为准自动续上。
/// 状态同步落在 Store，UI 只订阅 revision 刷新。
/// ============================================================

const String _stateKey = 'chrono_state';

/// 原生辅助：屏幕常亮、后台通知、结束震动。
/// 测试环境或不支持时静默降级，不影响计时本身。
class ChronoBridge {
  static const MethodChannel _channel = MethodChannel('com.qinglight.qinglight/chrono');

  static Future<void> setKeepScreenOn(bool on) async {
    try {
      await _channel.invokeMethod('keepScreenOn', {'on': on});
    } catch (_) {}
  }

  static Future<void> notifyRunning(String label, String clock) async {
    try {
      await _channel.invokeMethod('notifyRunning', {'label': label, 'clock': clock});
    } catch (_) {}
  }

  static Future<void> notifyFinish(String label) async {
    try {
      await _channel.invokeMethod('notifyFinish', {'label': label});
    } catch (_) {}
  }

  static Future<void> notifyStop() async {
    try {
      await _channel.invokeMethod('notifyStop');
    } catch (_) {}
  }

  /// Android 13+ 首次开启结束提醒时请求通知权限。
  static Future<bool> requestNotificationPermission() async {
    try {
      return await _channel.invokeMethod<bool>('requestPermission') ?? true;
    } catch (_) {
      return true;
    }
  }
}

class ChronoService {
  static final ChronoService instance = ChronoService._();
  ChronoService._();

  /// 每次状态变化自增，供沙漏面板刷新（毫秒级）。
  final ValueNotifier<int> revision = ValueNotifier<int>(0);
  /// 低频通知（约 0.4 秒 / 关键状态变化），供首页状态条等轻量视图订阅，
  /// 避免每帧重建整个主界面。
  final ValueNotifier<int> coarseRevision = ValueNotifier<int>(0);

  /// 由主界面注册：即使不在沙漏页，倒计时结束也能给出应用内提示。
  void Function(String message)? onMessage;

  Timer? _timer;
  bool _initialized = false;
  bool _permissionAsked = false;
  int _lastPersist = 0;
  int _lastCoarse = 0;

  // 模式：0 倒计时 / 1 秒表
  int mode = 0;

  // 倒计时
  int durationMs = 25 * 60 * 1000;
  int remainingMs = 25 * 60 * 1000;
  int? endAtMs;
  String label = '25 分';
  bool finished = false;
  /// false 表示有一次「时间到」尚未被用户确认（用于持续提醒 / 首页角标）
  bool finishHandled = true;

  // 秒表
  int? swStartMs;
  int swElapsedMs = 0;
  List<int> laps = [];

  // 用户偏好与自定义常用时长
  List<String> favorites = [];
  bool keepScreenOn = true;
  bool notifyOnFinish = true;

  bool get countdownRunning => endAtMs != null;
  bool get stopwatchRunning => swStartMs != null;
  bool get running => mode == 0 ? countdownRunning : stopwatchRunning;
  /// 首页可否显示「后台计时中」状态条
  bool get hasActiveTimer => endAtMs != null || swStartMs != null || !finishHandled;

  void init() {
    if (_initialized) return;
    _initialized = true;
    final raw = Store.get<dynamic>(_stateKey, null);
    if (raw is Map) {
      mode = (raw['mode'] as num?)?.toInt() ?? 0;
      durationMs = (raw['durationMs'] as num?)?.toInt() ?? durationMs;
      remainingMs = (raw['remainingMs'] as num?)?.toInt() ?? remainingMs;
      endAtMs = (raw['endAtMs'] as num?)?.toInt();
      label = raw['label'] as String? ?? label;
      finished = raw['finished'] as bool? ?? false;
      finishHandled = raw['finishHandled'] as bool? ?? true;
      swStartMs = (raw['swStartMs'] as num?)?.toInt();
      swElapsedMs = (raw['swElapsedMs'] as num?)?.toInt() ?? 0;
      laps = (raw['laps'] as List?)
              ?.map((e) => (e as num).toInt())
              .toList() ?? [];
      favorites = (raw['favorites'] as List?)
              ?.map((e) => e.toString())
              .toList() ?? [];
      keepScreenOn = raw['keepScreenOn'] as bool? ?? true;
      notifyOnFinish = raw['notifyOnFinish'] as bool? ?? true;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    if (endAtMs != null) {
      final left = endAtMs! - now;
      if (left <= 0) {
        endAtMs = null;
        remainingMs = 0;
        finished = true;
        if (finishHandled) finishHandled = false;
      } else {
        remainingMs = left;
      }
    }
    if (swStartMs != null) {
      swElapsedMs = now - swStartMs!;
    }
    if (hasActiveTimer) {
      _startTicker();
      if (keepScreenOn) ChronoBridge.setKeepScreenOn(true);
    }
    // init 可能发生在子面板 build / initState 期间，此处只落盘校准后的状态，
    // 不发通知，避免 "setState during build"；调用方本身就会构建首帧。
    _persist();
  }

  void _startTicker() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 33), (_) => _tick());
  }

  void _stopTicker() {
    _timer?.cancel();
    _timer = null;
  }

  void _tick() {
    final now = DateTime.now().millisecondsSinceEpoch;
    var changed = false;
    var done = false;
    if (endAtMs != null) {
      final left = endAtMs! - now;
      if (left <= 0) {
        endAtMs = null;
        remainingMs = 0;
        finished = true;
        if (finishHandled) {
          finishHandled = false;
          done = true;
        }
        _stopTicker();
        if (keepScreenOn) ChronoBridge.setKeepScreenOn(false);
        changed = true;
      } else if (left != remainingMs) {
        remainingMs = left;
        changed = true;
      }
    } else if (swStartMs != null) {
      final elapsed = now - swStartMs!;
      if (elapsed != swElapsedMs) {
        swElapsedMs = elapsed;
        changed = true;
      }
    }
    if (!changed) return;
    if (done && !finishHandled) {
      try {
        HapticFeedback.mediumImpact();
      } catch (_) {}
      if (notifyOnFinish) ChronoBridge.notifyFinish(label);
      onMessage?.call('时间到 · $label');
    }
    _notify();
  }

  void _notify({bool force = false}) {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (force || now - _lastPersist > 900) {
      _persist();
      _lastPersist = now;
    }
    revision.value++;
    if (force || now - _lastCoarse > 400) {
      _lastCoarse = now;
      coarseRevision.value++;
    }
  }

  void _persist() {
    Store.set(_stateKey, {
      'mode': mode,
      'durationMs': durationMs,
      'remainingMs': remainingMs,
      'endAtMs': endAtMs,
      'label': label,
      'finished': finished,
      'finishHandled': finishHandled,
      'swStartMs': swStartMs,
      'swElapsedMs': swElapsedMs,
      'laps': laps,
      'favorites': favorites,
      'keepScreenOn': keepScreenOn,
      'notifyOnFinish': notifyOnFinish,
    });
  }

  /// 切模式：暂停另一边，保留它的进度；若另一边正在跑，顺带收起常亮与通知。
  void switchMode(int next) {
    if (mode == next) return;
    if (mode == 0 && endAtMs != null) {
      remainingMs = (endAtMs! - DateTime.now().millisecondsSinceEpoch).clamp(0, durationMs);
      endAtMs = null;
    }
    if (mode == 1 && swStartMs != null) {
      swElapsedMs = DateTime.now().millisecondsSinceEpoch - swStartMs!;
      swStartMs = null;
    }
    mode = next;
    // 两边都暂停时必须停掉 ticker，否则切换模式后定时器会一直空转
    if (!countdownRunning && !stopwatchRunning) _stopTicker();
    _syncSystemFlags();
    _notify(force: true);
  }

  void setDuration(int ms, String name) {
    endAtMs = null;
    durationMs = ms;
    remainingMs = ms;
    label = name;
    finished = false;
    finishHandled = true;
    _syncSystemFlags();
    _notify(force: true);
  }

  void toggleCountdown() {
    if (endAtMs != null) {
      final left = endAtMs! - DateTime.now().millisecondsSinceEpoch;
      remainingMs = left > 0 ? left : 0;
      endAtMs = null;
      _syncSystemFlags();
      _notify(force: true);
      return;
    }
    if (finished || remainingMs <= 0) {
      remainingMs = durationMs;
      finished = false;
      finishHandled = true;
    }
    endAtMs = DateTime.now().millisecondsSinceEpoch + remainingMs;
    _startTicker();
    if (notifyOnFinish && !_permissionAsked) {
      _permissionAsked = true;
      ChronoBridge.requestNotificationPermission();
    }
    _syncSystemFlags();
    _notify(force: true);
  }

  /// 时间到后按原设定重新开始一轮，不清空常用/收藏。
  void restartCountdown() {
    endAtMs = null;
    remainingMs = durationMs;
    finished = false;
    finishHandled = true;
    toggleCountdown();
  }

  /// 运行中加减时长（+1 分 / +5 分 / -1 分），不用停表重设。
  void adjustCountdown(int deltaMs) {
    final next = remainingMs + deltaMs;
    if (next <= 0) {
      remainingMs = 0;
      endAtMs = null;
      finished = true;
      if (finishHandled) {
        finishHandled = false;
        if (notifyOnFinish) ChronoBridge.notifyFinish(label);
        onMessage?.call('时间到 · $label');
      }
      _stopTicker();
      _syncSystemFlags();
      _notify(force: true);
      return;
    }
    remainingMs = next;
    if (endAtMs != null) endAtMs = endAtMs! + deltaMs;
    if (remainingMs > durationMs) durationMs = remainingMs;
    finished = false;
    finishHandled = true;
    if (endAtMs != null) _startTicker();
    _syncSystemFlags();
    _notify(force: true);
  }

  /// 贪睡：时间到后再续一段（默认 5 分钟），不清空本次设定。
  void snooze(int minutes) {
    final ms = minutes * 60 * 1000;
    durationMs = ms;
    remainingMs = ms;
    label = '$minutes 分（加时）';
    finished = false;
    finishHandled = true;
    endAtMs = DateTime.now().millisecondsSinceEpoch + ms;
    _startTicker();
    _syncSystemFlags();
    _notify(force: true);
  }

  /// 用户确认了「时间到」，停止提醒。
  void acknowledgeFinish() {
    finishHandled = true;
    _syncSystemFlags();
    _notify(force: true);
  }

  void toggleStopwatch() {
    if (swStartMs != null) {
      swElapsedMs = DateTime.now().millisecondsSinceEpoch - swStartMs!;
      swStartMs = null;
      _syncSystemFlags();
      _notify(force: true);
    } else {
      swStartMs = DateTime.now().millisecondsSinceEpoch - swElapsedMs;
      _startTicker();
      _syncSystemFlags();
      _notify(force: true);
    }
  }

  void lap() {
    laps.insert(0, swElapsedMs);
    _notify(force: true);
  }

  void resetCurrent() {
    if (mode == 0) {
      endAtMs = null;
      remainingMs = durationMs;
      finished = false;
      finishHandled = true;
    } else {
      swStartMs = null;
      swElapsedMs = 0;
      laps.clear();
    }
    _stopTicker();
    _syncSystemFlags();
    _notify(force: true);
  }

  void addFavorite(String name) {
    final v = name.trim();
    if (v.isEmpty || favorites.contains(v) || favorites.length >= 8) return;
    favorites.add(v);
    _notify(force: true);
  }

  void removeFavorite(String name) {
    if (!favorites.contains(name)) return;
    favorites.remove(name);
    _notify(force: true);
  }

  void setKeepScreenOn(bool on) {
    keepScreenOn = on;
    _syncSystemFlags();
    _notify(force: true);
  }

  void setNotifyOnFinish(bool on) {
    notifyOnFinish = on;
    _notify(force: true);
  }

  void _syncSystemFlags() {
    final active = hasActiveTimer;
    if (keepScreenOn) {
      ChronoBridge.setKeepScreenOn(active || running);
    } else {
      ChronoBridge.setKeepScreenOn(false);
    }
    if (active && notifyOnFinish && mode == 0 && endAtMs != null) {
      ChronoBridge.notifyRunning(label, '');
    } else {
      ChronoBridge.notifyStop();
    }
  }

  /// 仅供测试：模拟冷启动，从 Store 重新读取状态。
  void reloadForTest() {
    _stopTicker();
    resetForTest(notify: false);
    _initialized = false;
    init();
  }

  /// 仅供测试：清理全部状态与定时器。
  void resetForTest({bool notify = true}) {
    _stopTicker();
    _permissionAsked = false;
    mode = 0;
    durationMs = 25 * 60 * 1000;
    remainingMs = durationMs;
    endAtMs = null;
    label = '25 分';
    finished = false;
    finishHandled = true;
    swStartMs = null;
    swElapsedMs = 0;
    laps = [];
    favorites = [];
    keepScreenOn = true;
    notifyOnFinish = true;
    _initialized = true;
    if (notify) _notify(force: true);
  }
}

String _p2(int v) => v.toString().padLeft(2, '0');

String formatCountdownClock(Duration d) {
  final total = d.inSeconds;
  if (total <= 0) return '00:00';
  final days = total ~/ 86400;
  final h = (total ~/ 3600) % 24;
  final m = (total ~/ 60) % 60;
  final s = total % 60;
  if (days > 0) return '$days天 ${_p2(h)}:${_p2(m)}:${_p2(s)}';
  if (h > 0) return '${_p2(h)}:${_p2(m)}:${_p2(s)}';
  return '${_p2(m)}:${_p2(s)}';
}

String formatStopwatchClock(Duration d) {
  final ms = d.inMilliseconds < 0 ? 0 : d.inMilliseconds;
  final h = ms ~/ 3600000;
  final m = (ms ~/ 60000) % 60;
  final s = (ms ~/ 1000) % 60;
  final c = (ms ~/ 10) % 100;
  final base = '${_p2(m)}:${_p2(s)}.${_p2(c)}';
  return h > 0 ? '${_p2(h)}:$base' : base;
}

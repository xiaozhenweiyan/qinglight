import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'chrono_service.dart';
import 'glass.dart';
import 'icons.dart';
import 'pickers.dart';
import 'registry.dart';
import 'store.dart';
import 'theme.dart';
import 'widgets.dart';

/// ============================================================
/// 番茄钟：专注 / 短休 / 长休，独立后台计时
///
/// 视觉是机械厨房定时器表盘：60 分钟刻度、回转指针、实色剩余扇区，
/// 加一排番茄豆记录轮次；不用圆环进度条，也不套沙漏。
/// 计时以绝对时间戳持久化，退出工具或重启应用都会自动续上。
/// ============================================================

const String _pomodoroStateKey = 'pomodoro_state';

const List<int> _focusPresets = [15, 25, 45, 60];
const List<int> _shortPresets = [5, 10];
const List<int> _longPresets = [15, 30];
const List<String> _phaseNames = ['专注', '短休', '长休'];

class PomodoroService {
  static final PomodoroService instance = PomodoroService._();
  PomodoroService._();

  final ValueNotifier<int> revision = ValueNotifier<int>(0);
  /// 低频通知（约 0.4 秒），供首页计时提示条订阅，避免每帧重建主界面。
  final ValueNotifier<int> coarseRevision = ValueNotifier<int>(0);
  void Function(String message)? onMessage;

  Timer? _timer;
  bool _initialized = false;
  int _lastPersist = 0;
  int _lastCoarse = 0;

  int phase = 0; // 0 专注 / 1 短休 / 2 长休
  int focusMin = 25;
  int shortMin = 5;
  int longMin = 15;
  int durationMs = 25 * 60 * 1000;
  int remainingMs = 25 * 60 * 1000;
  int? endAtMs;
  int completed = 0; // 累计完成的番茄数
  int cycle = 0; // 本轮已完成的专注数（0..3），满 4 次后长休
  bool autoNext = false;
  bool keepScreenOn = true;
  bool notifyOnFinish = true;
  bool finished = false;
  bool finishHandled = true;

  bool get running => endAtMs != null;
  bool get hasActiveTimer => endAtMs != null || !finishHandled;
  String get phaseName => _phaseNames[phase];
  int get phaseMinutes => phase == 0 ? focusMin : (phase == 1 ? shortMin : longMin);

  void init() {
    if (_initialized) return;
    _initialized = true;
    final raw = Store.get<dynamic>(_pomodoroStateKey, null);
    if (raw is Map) {
      phase = ((raw['phase'] as num?)?.toInt() ?? 0).clamp(0, 2);
      focusMin = (raw['focusMin'] as num?)?.toInt() ?? 25;
      shortMin = (raw['shortMin'] as num?)?.toInt() ?? 5;
      longMin = (raw['longMin'] as num?)?.toInt() ?? 15;
      durationMs = (raw['durationMs'] as num?)?.toInt() ?? durationMs;
      remainingMs = (raw['remainingMs'] as num?)?.toInt() ?? remainingMs;
      endAtMs = (raw['endAtMs'] as num?)?.toInt();
      completed = (raw['completed'] as num?)?.toInt() ?? 0;
      cycle = (raw['cycle'] as num?)?.toInt() ?? 0;
      autoNext = raw['autoNext'] as bool? ?? false;
      keepScreenOn = raw['keepScreenOn'] as bool? ?? true;
      notifyOnFinish = raw['notifyOnFinish'] as bool? ?? true;
      finished = raw['finished'] as bool? ?? false;
      finishHandled = raw['finishHandled'] as bool? ?? true;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    if (endAtMs != null) {
      final left = endAtMs! - now;
      if (left <= 0) {
        completeNow(silent: true);
      } else {
        remainingMs = left;
        _startTicker();
        if (keepScreenOn) ChronoBridge.setKeepScreenOn(true);
      }
    }
    _persist();
  }

  void _startTicker() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 100), (_) => _tick());
  }

  void _stopTicker() {
    _timer?.cancel();
    _timer = null;
  }

  void _tick() {
    if (endAtMs == null) return;
    final left = endAtMs! - DateTime.now().millisecondsSinceEpoch;
    if (left <= 0) {
      completeNow();
    } else {
      remainingMs = left;
      _notify();
    }
  }

  void completeNow({bool silent = false}) {
    endAtMs = null;
    remainingMs = 0;
    finished = true;
    _stopTicker();
    if (keepScreenOn) ChronoBridge.setKeepScreenOn(false);

    var nextPhase = phase;
    if (phase == 0) {
      completed++;
      cycle++;
      if (cycle >= 4) {
        nextPhase = 2;
      } else {
        nextPhase = 1;
      }
    } else {
      nextPhase = 0;
    }

    if (!silent) {
      try {
        HapticFeedback.mediumImpact();
      } catch (_) {}
      if (notifyOnFinish) {
        ChronoBridge.notifyFinish(
          phase == 0 ? '专注完成，休息一下' : '休息结束，开始专注',
        );
      }
      onMessage?.call(phase == 0
          ? '番茄钟 · 专注完成，休息一下'
          : '番茄钟 · 休息结束，开始专注');
    }

    if (autoNext) {
      finishHandled = true;
      _enter(nextPhase, start: true);
    } else {
      finishHandled = false;
      _pendingPhase = nextPhase;
      _notify(force: true);
    }
  }

  int _pendingPhase = 0;
  int get pendingPhase => _pendingPhase;

  /// 确认「本段完成」并进入下一段（待开始）
  void acknowledgeFinish() {
    finishHandled = true;
    _enter(_pendingPhase, start: false);
  }

  /// 立即开始下一段（专注完成后跳到休息，休息完成后跳到专注）
  void startNext() {
    finishHandled = true;
    _enter(_pendingPhase, start: true);
  }

  void _enter(int next, {required bool start}) {
    // 长休结束或手动回到专注时，若本轮四颗番茄已满则清零，
    // 否则第 5 次专注完成会再次误判为「四轮结束」。
    if (next == 0 && (phase == 2 || cycle >= 4)) cycle = 0;
    phase = next.clamp(0, 2);
    if (phase == 0) {
      durationMs = focusMin * 60 * 1000;
    } else if (phase == 1) {
      durationMs = shortMin * 60 * 1000;
    } else {
      durationMs = longMin * 60 * 1000;
    }
    remainingMs = durationMs;
    finished = false;
    finishHandled = true;
    endAtMs = start ? DateTime.now().millisecondsSinceEpoch + durationMs : null;
    if (start) _startTicker();
    _syncFlags();
    _notify(force: true);
  }

  void setPhase(int next) {
    if (next == phase && !finished) return;
    _stopTicker();
    if (next == 2) cycle = 0;
    _enter(next, start: false);
  }

  void setMinutes(int minutes, {int? targetPhase}) {
    final m = minutes.clamp(1, 90);
    final p = targetPhase ?? phase;
    if (p == 0) focusMin = m;
    else if (p == 1) shortMin = m;
    else longMin = m;
    if (p == phase && endAtMs == null) {
      durationMs = m * 60 * 1000;
      remainingMs = durationMs;
      finished = false;
      finishHandled = true;
      _pendingPhase = phase;
    }
    _notify(force: true);
  }

  void toggle() {
    if (endAtMs != null) {
      remainingMs = (endAtMs! - DateTime.now().millisecondsSinceEpoch).clamp(0, durationMs);
      endAtMs = null;
      _stopTicker();
    } else {
      if (finished || remainingMs <= 0) {
        remainingMs = durationMs;
        finished = false;
        finishHandled = true;
      }
      try {
        HapticFeedback.selectionClick();
      } catch (_) {}
      endAtMs = DateTime.now().millisecondsSinceEpoch + remainingMs;
      _startTicker();
    }
    _syncFlags();
    _notify(force: true);
  }

  void reset() {
    endAtMs = null;
    _stopTicker();
    if (cycle >= 4) cycle = 0;
    durationMs = phaseMinutes * 60 * 1000;
    remainingMs = durationMs;
    finished = false;
    finishHandled = true;
    _pendingPhase = phase;
    _syncFlags();
    _notify(force: true);
  }

  /// 跳过当前段：不计入完成数，直接进入下一段待开始
  void skip() {
    _stopTicker();
    finishHandled = true;
    _enter(phase == 0 ? (cycle >= 3 ? 2 : 1) : 0, start: false);
  }

  void setAutoNext(bool on) {
    autoNext = on;
    _notify(force: true);
  }

  void setKeepScreenOn(bool on) {
    keepScreenOn = on;
    _syncFlags();
    _notify(force: true);
  }

  void setNotifyOnFinish(bool on) {
    notifyOnFinish = on;
    _notify(force: true);
  }

  void _syncFlags() {
    ChronoBridge.setKeepScreenOn(keepScreenOn && hasActiveTimer);
    if (running && notifyOnFinish) {
      ChronoBridge.notifyRunning('番茄钟 · $phaseName', '');
    } else {
      ChronoBridge.notifyStop();
    }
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
    Store.set(_pomodoroStateKey, {
      'phase': phase,
      'focusMin': focusMin,
      'shortMin': shortMin,
      'longMin': longMin,
      'durationMs': durationMs,
      'remainingMs': remainingMs,
      'endAtMs': endAtMs,
      'completed': completed,
      'cycle': cycle,
      'autoNext': autoNext,
      'keepScreenOn': keepScreenOn,
      'notifyOnFinish': notifyOnFinish,
      'finished': finished,
      'finishHandled': finishHandled,
    });
  }

  /// 仅供测试：模拟冷启动，从 Store 重新读取状态。
  void reloadForTest() {
    _stopTicker();
    _initialized = false;
    init();
    revision.value++;
  }

  /// 仅供测试：清理状态与定时器。
  void resetForTest({bool notify = true}) {
    _stopTicker();
    phase = 0;
    focusMin = 25;
    shortMin = 5;
    longMin = 15;
    durationMs = 25 * 60 * 1000;
    remainingMs = durationMs;
    endAtMs = null;
    completed = 0;
    cycle = 0;
    autoNext = false;
    keepScreenOn = true;
    notifyOnFinish = true;
    finished = false;
    finishHandled = true;
    _pendingPhase = 0;
    _initialized = true;
    if (notify) _notify(force: true);
  }
}

String _p2(int v) => v.toString().padLeft(2, '0');

String formatPomodoroClock(Duration d) {
  final s = math.max(0, d.inSeconds);
  return '${_p2(s ~/ 60)}:${_p2(s % 60)}';
}

/// 机械厨房定时器表盘：60 分钟刻度、回转指针、实色剩余扇区。
class _PomodoroDialPainter extends CustomPainter {
  final double progress; // 剩余比例 0..1
  final Color accent;
  final Color outline;
  final bool running;
  final bool dark;

  const _PomodoroDialPainter({
    required this.progress,
    required this.accent,
    required this.outline,
    required this.running,
    required this.dark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final r = math.min(cx - 4, size.height / 2 - 4);
    if (r <= 10) return;

    // 顶部旋钮：机械定时器的实体感，与秒表表冠同口径加粗
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(cx - 12, 0, 24, 9), const Radius.circular(3)),
      Paint()..style = PaintingStyle.stroke..color = outline..strokeWidth = 1.9,
    );
    for (var i = -1; i <= 1; i++) {
      canvas.drawLine(
        Offset(cx + i * 4, 2), Offset(cx + i * 4, 7),
        Paint()..color = outline.withOpacity(0.55)..strokeWidth = 0.8,
      );
    }

    canvas.drawCircle(Offset(cx, cy), r, Paint()
      ..color = dark ? const Color(0xFF25262C) : const Color(0xFFFAF6EC));
    canvas.drawCircle(Offset(cx, cy), r, Paint()
      ..style = PaintingStyle.stroke
      ..color = outline
      ..strokeWidth = 2.1);
    canvas.drawCircle(Offset(cx, cy), r - 4.2, Paint()
      ..style = PaintingStyle.stroke
      ..color = outline.withOpacity(0.55)
      ..strokeWidth = 0.85);

    final v = progress.clamp(0.0, 1.0);
    // 剩余扇区：从 12 点逆时针走，实色轻透明，不使用渐变
    if (v > 0.002) {
      canvas.drawArc(
        Rect.fromCircle(center: Offset(cx, cy), radius: r - 9),
        -math.pi / 2 - v * (2 * math.pi), v * (2 * math.pi), false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5.0
          ..strokeCap = StrokeCap.round
          ..color = accent.withOpacity(dark ? 0.34 : 0.46),
      );
    }

    for (int i = 0; i < 60; i++) {
      final a = -math.pi / 2 + i * (2 * math.pi) / 60;
      final major = i % 5 == 0;
      final quarter = i % 15 == 0;
      final r0 = r - (quarter ? 13 : (major ? 10.5 : 7));
      final r1 = r - 5.5;
      canvas.drawLine(
        Offset(cx + math.cos(a) * r0, cy + math.sin(a) * r0),
        Offset(cx + math.cos(a) * r1, cy + math.sin(a) * r1),
        Paint()
          ..color = quarter ? accent : outline.withOpacity(major ? 0.85 : 0.48)
          ..strokeWidth = quarter ? 2.2 : (major ? 1.5 : 0.8)
          ..strokeCap = StrokeCap.round,
      );
      if (major) {
        final dotR = r - 16;
        canvas.drawCircle(
          Offset(cx + math.cos(a) * dotR, cy + math.sin(a) * dotR),
          quarter ? 1.7 : 1.15,
          Paint()..color = quarter ? accent : outline.withOpacity(0.65),
        );
      }
    }

    // 指针指向剩余刻度：剩余越多越靠近 12 点顺时针
    final angle = -math.pi / 2 + v * (2 * math.pi);
    canvas.drawLine(
      Offset(cx - math.cos(angle) * 7, cy - math.sin(angle) * 7),
      Offset(cx + math.cos(angle) * (r - 18), cy + math.sin(angle) * (r - 18)),
      Paint()
        ..color = running ? accent : outline
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(Offset(cx, cy), 3.6, Paint()..color = outline.withOpacity(0.75));
    canvas.drawCircle(Offset(cx, cy), 2.5, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(covariant _PomodoroDialPainter old) =>
      old.progress != progress || old.accent != accent ||
      old.outline != outline || old.running != running || old.dark != dark;
}

class PomodoroPanel extends StatefulWidget {
  final ToolContext ctx;
  const PomodoroPanel({Key? key, required this.ctx}) : super(key: key);
  @override
  State<PomodoroPanel> createState() => _PomodoroPanelState();
}

class _PomodoroPanelState extends State<PomodoroPanel> {
  PomodoroService get svc => PomodoroService.instance;
  QPalette get p => widget.ctx.p;

  @override
  void initState() {
    super.initState();
    svc.init();
    svc.revision.addListener(_onChanged);
  }

  @override
  void dispose() {
    svc.revision.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Color get _phaseColor {
    if (svc.phase == 0) return p.accent;
    final calm = const Color(0xFF7DC4AE);
    return p.dark ? calm : Color.lerp(calm, Colors.black, 0.30)!;
  }

  @override
  Widget build(BuildContext context) {
    final running = svc.running;
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _phaseBar(),
        const SizedBox(height: 16),
        _dial(),
        _primaryActions(),
        if (svc.finished && !svc.finishHandled) ...[
          const SizedBox(height: 8),
          _finishCard(),
        ],
        if (!running && !svc.finished) ...[
          const SizedBox(height: 14),
          _setupCard(),
        ],
        const SizedBox(height: 14),
        _optionsCard(),
        const SizedBox(height: 12),
        _beansRow(),
      ]),
    );
  }

  Widget _phaseBar() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: p.field, borderRadius: BorderRadius.circular(999)),
      child: Row(children: [
        for (int i = 0; i < 3; i++)
          Expanded(child: QPressable(
            key: ValueKey('pomodoro-phase-$i'),
            p: p,
            onTap: () => svc.setPhase(i),
            borderRadius: BorderRadius.circular(999),
            child: Semantics(
              selected: svc.phase == i,
              child: Container(
                height: 42,
                decoration: BoxDecoration(
                  color: svc.phase == i ? p.accentFill : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Center(child: Text(
                  _phaseNames[i],
                  style: QType.subBold.copyWith(
                    color: svc.phase == i ? p.accentOnFill : p.label2),
                )),
              ),
            ),
          )),
      ]),
    );
  }

  Widget _dial() {
    final progress = svc.durationMs > 0
        ? (svc.remainingMs / svc.durationMs).clamp(0.0, 1.0)
        : 0.0;
    final clock = svc.finished
        ? '00:00'
        : formatPomodoroClock(Duration(milliseconds: svc.remainingMs));
    final status = svc.finished
        ? (svc.phase == 0 ? '专注完成' : '休息结束')
        : (svc.running ? '${svc.phaseName}中' : (svc.remainingMs < svc.durationMs ? '已暂停' : '待开始'));
    final caption = svc.phase == 0
        ? '完成一轮点亮一颗番茄'
        : '休息一下，下一轮更专注';

    return Container(
      key: const ValueKey('pomodoro-dial'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
      decoration: BoxDecoration(color: p.field, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
        SizedBox(
          width: 148,
          height: 148,
          child: Stack(alignment: Alignment.center, children: [
            CustomPaint(
              painter: _PomodoroDialPainter(
                progress: progress,
                accent: _phaseColor,
                outline: p.hairlineStrong,
                running: svc.running,
                dark: p.dark,
              ),
              size: const Size(148, 148),
            ),
            Column(mainAxisSize: MainAxisSize.min, children: [
              Text(clock, key: const ValueKey('pomodoro-clock'),
                style: QType.mono.copyWith(color: p.label, fontSize: 28, height: 1.05)),
              const SizedBox(height: 3),
              Text('${svc.phaseName} · ${svc.phaseMinutes} 分',
                style: QType.sub.copyWith(color: p.label3, fontSize: 11)),
            ]),
          ]),
        ),
        const SizedBox(height: 10),
        Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 6, height: 6, decoration: BoxDecoration(
            color: svc.running ? _phaseColor : p.label3, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(status, style: QType.subBold.copyWith(
            color: svc.finished ? _phaseColor : (svc.running ? _phaseColor : p.label2),
            fontSize: 12.5)),
        ]),
        const SizedBox(height: 4),
        Text(caption, style: QType.sub.copyWith(color: p.label3, fontSize: 11.5)),
      ]),
    );
  }

  Widget _primaryActions() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 4),
      child: Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 8, children: [
        QButton(svc.running ? 'bolt' : 'play',
          svc.running ? '暂停' : (svc.finished ? '开始下一段' : '开始'),
          p: p, solid: true, minWidth: 116,
          onTap: () => svc.finished ? svc.startNext() : svc.toggle()),
        QButton('arrowClockwise', '复位', p: p, minWidth: 84, onTap: svc.reset),
        QButton('chevRight', '跳过', p: p, minWidth: 84, onTap: svc.skip),
      ]),
    );
  }

  Widget _finishCard() {
    return Group(p: p, bottomGap: 0, child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          QIcon('bell', size: 15, color: _phaseColor, strokeWidth: 2.1),
          const SizedBox(width: 7),
          Text(svc.phase == 0 ? '专注完成 · 该休息了' : '休息结束 · 开始下一轮',
            style: QType.subBold.copyWith(color: _phaseColor)),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          QChipButton('chevRight', '开始下一段', p: p, onTap: svc.startNext),
          QChipButton('checkmark', '知道了', p: p, onTap: svc.acknowledgeFinish),
        ]),
      ]),
    ));
  }

  Widget _presetChip(String label, bool active, VoidCallback onTap) {
    return QPressable(
      p: p,
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: active ? _phaseColor.withOpacity(p.dark ? 0.24 : 0.18) : p.field,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active ? _phaseColor : p.hairline,
            width: active ? 1.0 : 0.6),
        ),
        child: Center(child: Text(label, style: QType.subBold.copyWith(
          color: active ? (p.dark ? _phaseColor : Color.lerp(_phaseColor, Colors.black, 0.25)!)
              : p.label2, fontSize: 12.5))),
      ),
    );
  }

  Widget _setupCard() {
    final presets = svc.phase == 0
        ? _focusPresets
        : (svc.phase == 1 ? _shortPresets : _longPresets);
    return Group(p: p, bottomGap: 0, child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        FieldLabel('tomato', '${svc.phaseName}时长', p: p, first: true),
        const SizedBox(height: 4),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final m in presets) _presetChip('$m 分', svc.phaseMinutes == m, () => svc.setMinutes(m)),
        ]),
        const SizedBox(height: 10),
        QWheelColumn(
          key: const ValueKey('pomodoro-min-wheel'),
          label: '分钟',
          items: List<int>.generate(90, (i) => i + 1)
              .map((m) => m.toString().padLeft(2, '0'))
              .toList(),
          selected: svc.phaseMinutes - 1,
          p: p,
          height: 84,
          itemExtent: 30,
          onSelected: (i) => svc.setMinutes(i + 1),
        ),
      ]),
    ));
  }

  Widget _optionsCard() {
    return Group(p: p, bottomGap: 0, child: Column(children: [
      SettingSwitchRow('arrowClockwise', '自动进入下一段',
        value: svc.autoNext, p: p, onChanged: svc.setAutoNext),
      RowDivider(p),
      SettingSwitchRow('sun', '计时期间屏幕常亮',
        value: svc.keepScreenOn, p: p, onChanged: svc.setKeepScreenOn),
      RowDivider(p),
      SettingSwitchRow('bell', '结束提醒通知',
        value: svc.notifyOnFinish, p: p, onChanged: (on) {
          svc.setNotifyOnFinish(on);
          if (on) ChronoBridge.requestNotificationPermission();
        }),
    ]));
  }

  /// 四颗番茄豆：点亮本轮已完成的专注次数，第 4 颗后进入长休
  Widget _beansRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
      child: Row(children: [
        QIcon('tomato', size: 16, color: _phaseColor, strokeWidth: 1.9),
        const SizedBox(width: 8),
        Text('累计完成 ${svc.completed} 个番茄',
          style: QType.sub.copyWith(color: p.label2, fontSize: 12.5)),
        const Spacer(),
        for (int i = 0; i < 4; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Container(
            width: 10, height: 10,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: i < svc.cycle ? _phaseColor : Colors.transparent,
              border: Border.all(
                color: i < svc.cycle ? _phaseColor : p.hairlineStrong,
                width: 1.1),
            ),
          ),
        ],
      ]),
    );
  }
}

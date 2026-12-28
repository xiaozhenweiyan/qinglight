import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'glass.dart';
import 'icons.dart';
import 'registry.dart';
import 'theme.dart';
import 'widgets.dart';

/// ============================================================
/// 双向沙漏：倒计时 + 秒表，一表两用
///
/// 沙漏倒过来是「倒计时」，正过来是「秒表」。
/// 倒计时不再要求输入「2027-01-01 00:00」这种带年份的日期，
/// 直接说「25分」「1小时30分」「半小时」「90秒」或者点快捷时长即可。
/// ============================================================

const Map<String, int> _unitSec = {
  '秒钟': 1, '秒': 1, 'seconds': 1, 'second': 1, 'secs': 1, 'sec': 1, 's': 1,
  '分钟': 60, '分': 60, 'minutes': 60, 'minute': 60, 'mins': 60, 'min': 60, 'm': 60,
  '小时': 3600, '时': 3600, 'hours': 3600, 'hour': 3600, 'hrs': 3600, 'hr': 3600, 'h': 3600,
  '天': 86400, '日': 86400, 'days': 86400, 'day': 86400, 'd': 86400,
  '周': 604800, '星期': 604800, '礼拜': 604800, 'weeks': 604800, 'week': 604800, 'w': 604800,
};

int? _cnNumber(String s) {
  const digits = {
    '零': 0, '一': 1, '二': 2, '两': 2, '三': 3, '四': 4,
    '五': 5, '六': 6, '七': 7, '八': 8, '九': 9,
  };
  if (s == '十') return 10;
  if (s.contains('十')) {
    final parts = s.split('十');
    if (parts.length != 2) return null;
    final a = parts[0].isEmpty ? 1 : digits[parts[0]];
    final b = parts[1].isEmpty ? 0 : digits[parts[1]];
    if (a == null || b == null) return null;
    return a * 10 + b;
  }
  if (s.length == 1) return digits[s];
  return null;
}

double? _quantity(String raw) {
  final s = raw.toLowerCase().trim();
  final n = double.tryParse(s);
  if (n != null) return n;
  if (s == '半') return 0.5;
  return _cnNumber(s)?.toDouble();
}

/// 把用户口语化的时长解析为 Duration。
/// 支持：25 / 25分 / 25分钟 / 1小时30分 / 半小时 / 一个半小时 /
/// 一刻钟 / 90秒 / 1天 / 1周 / 1.5小时 / 25:00 / 01:30:00。
/// 为了兼容老用户，也支持直接写「2027-01-01」目标日期。
/// 无法解析时返回 null。
Duration? parseFriendlyDuration(String raw) {
  final s = raw.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '');
  if (s.isEmpty) return null;

  // 兼容旧版日期写法：不是主推方式，但写了仍能算出剩余时长
  final dateM = RegExp(r'^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})(?:[t]?(\d{1,2}):(\d{1,2}))?$')
      .firstMatch(s);
  if (dateM != null) {
    final target = DateTime(
      int.parse(dateM.group(1)!), int.parse(dateM.group(2)!), int.parse(dateM.group(3)!),
      int.parse(dateM.group(4) ?? '0'), int.parse(dateM.group(5) ?? '0'),
    );
    final diff = target.difference(DateTime.now());
    return diff <= Duration.zero ? null : diff;
  }

  // 纯数字默认按分钟：25 → 25 分钟（番茄钟、泡面、午睡都是分钟级）
  if (RegExp(r'^\d+(?:\.\d+)?$').hasMatch(s)) {
    final v = double.parse(s);
    return v > 0 ? Duration(milliseconds: (v * 60000).round()) : null;
  }
  // 25:00 → 25 分，01:30:00 → 1 小时 30 分
  final colon = RegExp(r'^(\d{1,2}):(\d{2})(?::(\d{2}))?$').firstMatch(s);
  if (colon != null) {
    final a = int.parse(colon.group(1)!);
    final b = int.parse(colon.group(2)!);
    final c = int.parse(colon.group(3) ?? '0');
    if (b >= 60 || c >= 60) return null;
    return colon.group(3) == null
        ? Duration(minutes: a, seconds: b)
        : Duration(hours: a, minutes: b, seconds: c);
  }

  if (s == '一刻钟' || s == '一刻') return const Duration(minutes: 15);
  final halfM = RegExp(r'^半(小时|时|分钟|分)$').firstMatch(s);
  if (halfM != null) {
    return Duration(seconds: (_unitSec[halfM.group(1)!]! * 0.5).round());
  }
  final oneHalfM = RegExp(r'^([一二两三四五六七八九十\d]+)个半(小时|时|分钟|分)$').firstMatch(s);
  if (oneHalfM != null) {
    final q = _quantity(oneHalfM.group(1)!);
    if (q == null) return null;
    return Duration(seconds: ((q + 0.5) * _unitSec[oneHalfM.group(2)!]!).round());
  }

  final unitAlt = (_unitSec.keys.toList()..sort((a, b) => b.length.compareTo(a.length))).join('|');
  final re = RegExp(r'(\d+(?:\.\d+)?|[一二两三四五六七八九十半]+)(' + unitAlt + r')');
  final matches = re.allMatches(s).toList();
  var totalSec = 0.0;
  var covered = 0;
  for (final m in matches) {
    final q = _quantity(m.group(1)!);
    final u = _unitSec[m.group(2)!]!;
    if (q == null) return null;
    totalSec += q * u;
    covered += m.end - m.start;
  }
  if (matches.isEmpty || covered != s.length || totalSec <= 0) return null;
  if (totalSec > 365 * 86400) return null;
  return Duration(seconds: totalSec.round());
}

String _p2(int v) => v.toString().padLeft(2, '0');

/// 倒计时显示：25:00 / 01:30:00 / 2天 03:00:00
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

/// 秒表显示：00:12.34（超过 1 小时显示 01:00:12.34）
String formatStopwatchClock(Duration d) {
  final ms = d.inMilliseconds < 0 ? 0 : d.inMilliseconds;
  final h = ms ~/ 3600000;
  final m = (ms ~/ 60000) % 60;
  final s = (ms ~/ 1000) % 60;
  final c = (ms ~/ 10) % 100;
  final base = '${_p2(m)}:${_p2(s)}.${_p2(c)}';
  return h > 0 ? '${_p2(h)}:$base' : base;
}

class _Preset {
  final String label;
  final Duration duration;
  const _Preset(this.label, this.duration);
}

const List<_Preset> _presets = [
  _Preset('1 分', Duration(minutes: 1)),
  _Preset('5 分', Duration(minutes: 5)),
  _Preset('15 分', Duration(minutes: 15)),
  _Preset('25 分', Duration(minutes: 25)),
  _Preset('45 分', Duration(minutes: 45)),
  _Preset('1 小时', Duration(hours: 1)),
  _Preset('1 天', Duration(days: 1)),
];

class ChronoPanel extends StatefulWidget {
  final ToolContext ctx;
  const ChronoPanel({Key? key, required this.ctx}) : super(key: key);
  @override
  State<ChronoPanel> createState() => _ChronoPanelState();
}

class _ChronoPanelState extends State<ChronoPanel> {
  int _mode = 0; // 0 倒计时 / 1 秒表
  Timer? _timer;

  // 倒计时状态
  Duration _duration = const Duration(minutes: 25);
  Duration _remaining = const Duration(minutes: 25);
  DateTime? _endAt;
  String _label = '25 分';
  bool _finished = false;

  // 秒表状态
  DateTime? _swStart;
  int _swElapsed = 0;
  final List<int> _laps = [];

  final TextEditingController _input = TextEditingController();

  QPalette get p => widget.ctx.p;
  bool get _running => _timer != null;

  @override
  void dispose() {
    _timer?.cancel();
    _input.dispose();
    super.dispose();
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
  }

  void _startTimer() {
    _stopTimer();
    _timer = Timer.periodic(const Duration(milliseconds: 33), _tick);
  }

  void _tick(Timer _) {
    if (!mounted) return;
    if (_mode == 0) {
      final end = _endAt;
      if (end == null) return;
      final ms = end.difference(DateTime.now()).inMilliseconds;
      if (ms <= 0) {
        _remaining = Duration.zero;
        _endAt = null;
        _stopTimer();
        _finished = true;
        try {
          HapticFeedback.mediumImpact();
        } catch (_) {}
        widget.ctx.onToast('时间到 · $_label');
        setState(() {});
        return;
      }
      setState(() => _remaining = Duration(milliseconds: ms));
    } else {
      final start = _swStart;
      if (start == null) return;
      setState(() => _swElapsed = DateTime.now().difference(start).inMilliseconds);
    }
  }

  // ---------------- 模式与倒计时 ----------------

  void _switchMode(int mode) {
    if (_mode == mode) return;
    if (mode == 0 && _endAt != null) {
      _remaining = _endAt!.difference(DateTime.now());
      if (_remaining <= Duration.zero) _remaining = Duration.zero;
      _endAt = null;
    }
    _stopTimer();
    setState(() => _mode = mode);
  }

  void _setDuration(Duration d, String label) {
    _stopTimer();
    _duration = d;
    _remaining = d;
    _label = label;
    _endAt = null;
    _finished = false;
    setState(() {});
  }

  void _applyInput() {
    final d = parseFriendlyDuration(_input.text);
    if (d == null) {
      widget.ctx.onToast('没看懂时长，试试「25分」或「1小时30分」');
      return;
    }
    final label = _input.text.trim();
    _input.clear();
    FocusScope.of(context).unfocus();
    _setDuration(d, label);
  }

  void _toggleCountdown() {
    if (_running) {
      final end = _endAt;
      if (end != null) {
        final ms = end.difference(DateTime.now()).inMilliseconds;
        _remaining = ms > 0 ? Duration(milliseconds: ms) : Duration.zero;
      }
      _endAt = null;
      _stopTimer();
      setState(() {});
      return;
    }
    if (_finished || _remaining <= Duration.zero) {
      _remaining = _duration;
      _finished = false;
    }
    _endAt = DateTime.now().add(_remaining);
    _startTimer();
    setState(() {});
  }

  /// 倒计时进行中临时「+1 分」，不用停下重设
  void _addMinute() {
    const extra = Duration(minutes: 1);
    _remaining += extra;
    if (_remaining > _duration) _duration = _remaining;
    if (_endAt != null) _endAt = _endAt!.add(extra);
    _finished = false;
    setState(() {});
  }

  // ---------------- 秒表 ----------------

  void _toggleStopwatch() {
    if (_running) {
      if (_swStart != null) {
        _swElapsed = DateTime.now().difference(_swStart!).inMilliseconds;
      }
      _swStart = null;
      _stopTimer();
    } else {
      _swStart = DateTime.now().subtract(Duration(milliseconds: _swElapsed));
      _startTimer();
    }
    setState(() {});
  }

  void _lap() {
    if (!_running && _swElapsed == 0) {
      widget.ctx.onToast('请先开始计时');
      return;
    }
    setState(() => _laps.insert(0, _swElapsed));
  }

  void _resetCurrent() {
    _stopTimer();
    if (_mode == 0) {
      _endAt = null;
      _remaining = _duration;
      _finished = false;
    } else {
      _swStart = null;
      _swElapsed = 0;
      _laps.clear();
    }
    setState(() {});
  }

  // ---------------- 界面 ----------------

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _modeBar(),
      const SizedBox(height: 16),
      _dial(),
      if (_mode == 0) ...[
        const SizedBox(height: 18),
        _countdownSetup(),
        ButtonRow(children: [
          QButton(_running ? 'bolt' : 'hourglass', _running ? '暂停' : (_finished ? '重新开始' : '开始'),
            p: p, solid: true, onTap: _toggleCountdown),
          QButton('plus', '+1 分', p: p, onTap: _addMinute),
          QButton('arrowClockwise', '复位', p: p, onTap: _resetCurrent),
        ]),
      ] else ...[
        ButtonRow(children: [
          QButton(_running ? 'bolt' : 'stopwatch', _running ? '暂停' : '开始',
            p: p, solid: true, onTap: _toggleStopwatch),
          QButton('clock', '计次', p: p, onTap: _lap),
          QButton('arrowClockwise', '复位', p: p, onTap: _resetCurrent),
        ]),
        if (_laps.isNotEmpty) _lapList(),
      ],
    ]);
  }

  Widget _modeBar() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: p.field, borderRadius: BorderRadius.circular(999)),
      child: Row(children: [
        _modeTab(0, 'hourglass', '倒计时', const ValueKey('chrono-mode-countdown')),
        _modeTab(1, 'stopwatch', '秒表', const ValueKey('chrono-mode-stopwatch')),
      ]),
    );
  }

  Widget _modeTab(int mode, String icon, String text, Key key) {
    final active = _mode == mode;
    return Expanded(child: QPressable(
      key: key,
      p: p,
      onTap: () => _switchMode(mode),
      borderRadius: BorderRadius.circular(999),
      child: Container(
        height: 40,
        decoration: BoxDecoration(
          color: active ? p.accentFill : Colors.transparent,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          QIcon(icon, size: 16, color: active ? p.accentOnFill : p.label2, strokeWidth: 2),
          const SizedBox(width: 6),
          Text(text, style: QType.subBold.copyWith(color: active ? p.accentOnFill : p.label2)),
        ]),
      ),
    ));
  }

  Widget _dial() {
    final cd = _mode == 0;
    final progress = cd
        ? (_duration.inMilliseconds > 0
            ? (_remaining.inMilliseconds / _duration.inMilliseconds).clamp(0.0, 1.0)
            : 0.0)
        : ((_swElapsed % 60000) / 60000.0);
    final main = cd
        ? formatCountdownClock(_remaining)
        : formatStopwatchClock(Duration(milliseconds: _swElapsed));
    final caption = cd
        ? (_finished ? '时间到 · $_label' : '$_label${_running ? ' · 进行中' : ''}')
        : (_running ? '计时中 · ${_laps.length} 次计次' : '翻转沙漏，从这一刻开始');
    return Container(
      key: const ValueKey('chrono-dial'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(color: p.field, borderRadius: BorderRadius.circular(16)),
      child: Column(children: [
        SizedBox(
          width: 172,
          height: 172,
          child: Stack(alignment: Alignment.center, children: [
            CircularProgressIndicator(
              value: progress,
              strokeWidth: 7,
              backgroundColor: p.hairline,
              valueColor: AlwaysStoppedAnimation<Color>(p.accent),
            ),
            Column(mainAxisSize: MainAxisSize.min, children: [
              Text(main,
                style: QType.mono.copyWith(
                  color: cd && _finished ? p.accent : p.label,
                  fontSize: main.length > 8 ? 24 : 32,
                  height: 1.1,
                )),
              const SizedBox(height: 6),
              Text(cd ? '剩余' : '已用',
                style: QType.sub.copyWith(color: p.label3, fontSize: 11.5)),
            ]),
          ]),
        ),
        const SizedBox(height: 8),
        Text(caption,
          style: QType.sub.copyWith(color: cd && _finished ? p.accent : p.label2)),
      ]),
    );
  }

  Widget _countdownSetup() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      FieldLabel('hourglass', '设一个时长（不用填年份日期）', p: p, first: true),
      Row(children: [
        Expanded(child: FieldBox(
          key: const ValueKey('chrono-input'),
          controller: _input,
          p: p,
          hint: '如 25分、1小时30分、半小时、90秒',
        )),
        const SizedBox(width: 8),
        QButton('checkmark', '设定', p: p, solid: true, minWidth: 74, onTap: _applyInput),
      ]),
      const SizedBox(height: 12),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final preset in _presets)
          QChipButton('hourglass', preset.label, p: p,
            onTap: () => _setDuration(preset.duration, preset.label)),
      ]),
    ]);
  }

  Widget _lapList() {
    // 相邻两次计次的间隔，最短路程标「最快」
    final gaps = <int>[];
    for (var i = 0; i < _laps.length; i++) {
      gaps.add(_laps[i] - (i + 1 < _laps.length ? _laps[i + 1] : 0));
    }
    final fastest = gaps.isEmpty ? 0 : gaps.reduce((a, b) => a < b ? a : b);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      FieldLabel('clock', '计次记录（含每圈间隔）', p: p),
      Group(p: p, child: Column(children: [
        for (var i = 0; i < _laps.length; i++) ...[
          if (i > 0) RowDivider(p),
          Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(children: [
              Text('第 ${_laps.length - i} 次',
                style: QType.body.copyWith(color: p.label2, fontSize: 13.5)),
              if (gaps.length > 1 && gaps[i] == fastest) ...[
                const SizedBox(width: 5),
                Text('最快', style: QType.sub.copyWith(color: p.accent, fontSize: 10.5)),
              ],
              const Spacer(),
              Text('+${formatStopwatchClock(Duration(milliseconds: gaps[i]))}',
                style: QType.body.copyWith(color: p.accent, fontFamily: 'monospace', fontSize: 12.5)),
              const SizedBox(width: 8),
              Text(formatStopwatchClock(Duration(milliseconds: _laps[i])),
                style: QType.body.copyWith(color: p.label, fontFamily: 'monospace', fontSize: 14)),
            ]),
          ),
        ],
      ])),
    ]);
  }
}

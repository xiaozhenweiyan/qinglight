import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'chrono_service.dart';
import 'glass.dart';
import 'icons.dart';
import 'registry.dart';
import 'theme.dart';
import 'widgets.dart';

export 'chrono_service.dart' show formatCountdownClock, formatStopwatchClock;

/// ============================================================
/// 双向沙漏：倒计时 + 秒表，一表两用
///
/// 沙漏倒过来是「倒计时」，正过来是「秒表」。
/// 倒计时不再要求输入「2027-01-01 00:00」这种带年份的日期，
/// 直接说「25分」「1小时30分」「半小时」「90秒」或者点快捷时长即可。
/// 计时由 ChronoService 托管，退出工具 / 重启应用都不会丢。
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

/// 真正的沙漏图形：上腔剩沙、下腔积沙、细腰落沙。
/// 倒计时上腔随时间见底，秒表下腔随时间堆积，进度方向与语义一致，
/// 不再用「满圈往回缩 / 60 秒一跳回零」的圆环进度条。
class _HourglassPainter extends CustomPainter {
  /// 下腔沙量 0..1：0 = 上满下空，1 = 上空下满
  final double fill;
  final Color outline;
  final Color sand;
  final Color sandSoft;
  final bool flowing;

  const _HourglassPainter({
    required this.fill,
    required this.outline,
    required this.sand,
    required this.sandSoft,
    required this.flowing,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final v = fill.clamp(0.0, 1.0);
    final cx = size.width / 2;
    final top = 8.0;
    final mid = size.height / 2;
    final bot = size.height - 8.0;
    const neck = 4.5;
    const rim = 11.0;

    final upper = Path()
      ..moveTo(rim, top)
      ..lineTo(size.width - rim, top)
      ..lineTo(cx + neck, mid - 6)
      ..lineTo(cx - neck, mid - 6)
      ..close();
    final lower = Path()
      ..moveTo(cx - neck, mid + 6)
      ..lineTo(cx + neck, mid + 6)
      ..lineTo(size.width - rim, bot)
      ..lineTo(rim, bot)
      ..close();

    // 上腔沙面随时间从上往下退到细腰
    final upperH = (mid - 6) - top;
    final upperY = top + upperH * v;
    canvas.save();
    canvas.clipPath(upper);
    canvas.drawRect(Rect.fromLTRB(0, upperY, size.width, mid - 6),
        Paint()..color = sandSoft);
    if (v > 0.01 && v < 0.99) {
      canvas.drawLine(Offset(0, upperY), Offset(size.width, upperY),
          Paint()..color = sand..strokeWidth = 1.1);
    }
    canvas.restore();

    // 下腔沙从底部往上堆积
    final lowerH = bot - (mid + 6);
    final lowerY = bot - lowerH * v;
    canvas.save();
    canvas.clipPath(lower);
    canvas.drawRect(Rect.fromLTRB(0, lowerY, size.width, bot),
        Paint()..color = sand);
    if (v > 0.01 && v < 0.99) {
      canvas.drawLine(Offset(0, lowerY), Offset(size.width, lowerY),
          Paint()..color = sand..strokeWidth = 1.1);
    }
    canvas.restore();

    final outlinePaint = Paint()
      ..style = PaintingStyle.stroke
      ..color = outline
      ..strokeWidth = 1.8
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(upper, outlinePaint);
    canvas.drawPath(lower, outlinePaint);
    // 细腰两侧的玻璃颈线
    canvas.drawLine(Offset(cx - neck, mid - 6), Offset(cx - neck, mid + 6), outlinePaint);
    canvas.drawLine(Offset(cx + neck, mid - 6), Offset(cx + neck, mid + 6), outlinePaint);

    // 计时进行中：细腰往下落沙
    if (flowing && v < 0.995) {
      final endY = lowerY.clamp(mid + 8, bot - 2);
      canvas.drawLine(
        Offset(cx, mid - 3), Offset(cx, endY),
        Paint()..color = sand..strokeWidth = 1.4..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HourglassPainter old) =>
      old.fill != fill || old.outline != outline || old.sand != sand ||
      old.sandSoft != sandSoft || old.flowing != flowing;
}

class ChronoPanel extends StatefulWidget {
  final ToolContext ctx;
  const ChronoPanel({Key? key, required this.ctx}) : super(key: key);
  @override
  State<ChronoPanel> createState() => _ChronoPanelState();
}

class _ChronoPanelState extends State<ChronoPanel> {
  final TextEditingController _input = TextEditingController();
  /// 时长设置区是否展开：只由用户主动控制，不随开始 / 暂停上下跳动
  bool _setupExpanded = true;

  ChronoService get svc => ChronoService.instance;
  QPalette get p => widget.ctx.p;

  @override
  void initState() {
    super.initState();
    svc.init();
    svc.revision.addListener(_onChanged);
    // 若从后台恢复时正有倒计时在跑，默认收起设置区，让沙漏表盘成为主角
    _setupExpanded = !svc.countdownRunning;
  }

  @override
  void dispose() {
    // 只解绑视图，不停止计时：退出工具后计时仍在后台继续
    svc.revision.removeListener(_onChanged);
    _input.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  void _applyInput() {
    final d = parseFriendlyDuration(_input.text);
    if (d == null) {
      widget.ctx.onToast('没看懂时长，试试「25分」或「1小时30分」');
      return;
    }
    _haptic();
    final label = _input.text.trim();
    _input.clear();
    FocusScope.of(context).unfocus();
    svc.setDuration(d.inMilliseconds, label);
    widget.ctx.onToast('已设为 ${formatCountdownClock(d)}，点「开始」计时');
  }

  void _saveFavorite() {
    final raw = _input.text.trim();
    final d = raw.isEmpty ? null : parseFriendlyDuration(raw);
    if (d == null) {
      widget.ctx.onToast('先输入一个时长，再存为常用');
      return;
    }
    if (svc.favorites.length >= 8) {
      widget.ctx.onToast('常用时长最多 8 个');
      return;
    }
    svc.addFavorite(raw);
    _input.clear();
    FocusScope.of(context).unfocus();
    widget.ctx.onToast('已存为常用：$raw');
  }

  void _useFavorite(String name) {
    final d = parseFriendlyDuration(name);
    if (d == null) {
      widget.ctx.onToast('这个常用时长无法识别');
      return;
    }
    _haptic();
    svc.setDuration(d.inMilliseconds, name);
  }

  /// 轻量触感反馈，让开始 / 暂停 / 设定 / 计次有明确的物理确认感
  void _haptic() {
    try {
      HapticFeedback.selectionClick();
    } catch (_) {}
  }

  void _toggleCountdown() {
    _haptic();
    svc.toggleCountdown();
  }

  void _toggleStopwatch() {
    _haptic();
    svc.toggleStopwatch();
  }

  void _lap() {
    if (!svc.stopwatchRunning && svc.swElapsedMs == 0) {
      widget.ctx.onToast('请先开始计时');
      return;
    }
    _haptic();
    svc.lap();
  }

  @override
  Widget build(BuildContext context) {
    final cd = svc.mode == 0;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _modeBar(),
      const SizedBox(height: 16),
      // 表盘 → 主操作 → 提醒/设置 → 选项，主按钮位置不再随计时状态乱跳
      _dial(),
      _primaryActions(),
      if (cd && !svc.finishHandled) ...[
        const SizedBox(height: 4),
        _finishCard(),
      ],
      if (cd && !svc.countdownRunning) ...[
        const SizedBox(height: 14),
        if (!_setupExpanded)
          Align(
            alignment: Alignment.centerRight,
            child: QPressable(
              p: p,
              borderRadius: BorderRadius.circular(999),
              onTap: () => setState(() => _setupExpanded = true),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  QIcon('pencil', size: 14, color: p.accent, strokeWidth: 2),
                  const SizedBox(width: 5),
                  Text('更换时长', style: QType.sub.copyWith(color: p.accent)),
                ]),
              ),
            ),
          ),
        if (_setupExpanded) _countdownSetup(),
      ],
      const SizedBox(height: 16),
      _optionsCard(),
      if (!cd && svc.laps.isNotEmpty) ...[
        const SizedBox(height: 18),
        _lapList(),
      ],
    ]);
  }

  Widget _modeBar() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: p.field, borderRadius: BorderRadius.circular(999)),
      child: Row(children: [
        _modeTab(0, 'hourglass', '倒计时', const ValueKey('chrono-mode-countdown'),
          badge: svc.mode == 0 && svc.countdownRunning),
        _modeTab(1, 'stopwatch', '秒表', const ValueKey('chrono-mode-stopwatch'),
          badge: svc.mode == 1 && svc.stopwatchRunning),
      ]),
    );
  }

  Widget _modeTab(int mode, String icon, String text, Key key, {required bool badge}) {
    final active = svc.mode == mode;
    return Expanded(child: QPressable(
      key: key,
      p: p,
      onTap: () => svc.switchMode(mode),
      borderRadius: BorderRadius.circular(999),
      child: Semantics(
        selected: active,
        child: Container(
          height: 42,
          decoration: BoxDecoration(
            color: active ? p.accentFill : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            QIcon(icon, size: 16, color: active ? p.accentOnFill : p.label2, strokeWidth: 2),
            const SizedBox(width: 6),
            Text(text, style: QType.subBold.copyWith(color: active ? p.accentOnFill : p.label2)),
            if (badge) ...[
              const SizedBox(width: 6),
              Container(width: 7, height: 7, decoration: BoxDecoration(
                color: active ? p.accentOnFill : p.accent, shape: BoxShape.circle)),
            ],
          ]),
        ),
      ),
    ));
  }

  Widget _dial() {
    final cd = svc.mode == 0;
    final remainingRatio = cd && svc.durationMs > 0
        ? (svc.remainingMs / svc.durationMs).clamp(0.0, 1.0)
        : 0.0;
    // 倒计时：上腔剩沙 = remainingRatio，下腔积沙 = 1 - remainingRatio；
    // 秒表：下腔积沙按 1 小时一轮平缓增长，不会每 60 秒猛地归零。
    final fill = cd ? 1.0 - remainingRatio : ((svc.swElapsedMs % 3600000) / 3600000.0);
    // 紧急阈值按绝对剩余时间，长时倒计时不会提前几小时变红
    final urgent = cd && !svc.finished && svc.countdownRunning && svc.remainingMs <= 60000;
    final sandColor = cd && svc.finished ? p.destructive : (urgent ? p.destructive : p.accent);
    final flowing = cd ? svc.countdownRunning : svc.stopwatchRunning;
    final main = cd
        ? formatCountdownClock(Duration(milliseconds: svc.remainingMs))
        : formatStopwatchClock(Duration(milliseconds: svc.swElapsedMs));
    final status = cd
        ? (svc.finished ? '时间到' : (svc.countdownRunning ? '倒计时中' : (svc.remainingMs < svc.durationMs ? '已暂停' : '待开始')))
        : (svc.stopwatchRunning ? '计时中' : (svc.swElapsedMs > 0 ? '已暂停' : '待开始'));
    final caption = cd
        ? (svc.finished
            ? '${svc.label} · 请在下方处理提醒'
            : (svc.countdownRunning ? '已设定 ${svc.label}' : '已设定 ${svc.label} · 点「开始」启动'))
        : (svc.laps.isEmpty
            ? (svc.stopwatchRunning ? '正在记录用时' : '点「开始」开始计时')
            : '已记录 ${svc.laps.length} 次计次');
    final clockSize = main.length > 9 ? 22.0 : (main.length > 7 ? 27.0 : (main.length > 5 ? 32.0 : 38.0));

    return Container(
      key: const ValueKey('chrono-dial'),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(color: p.field, borderRadius: BorderRadius.circular(16)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 78,
            height: 114,
            child: CustomPaint(
              painter: _HourglassPainter(
                fill: fill,
                outline: p.hairlineStrong,
                sand: sandColor,
                sandSoft: sandColor.withOpacity(0.30),
                flowing: flowing,
              ),
            ),
          ),
          const SizedBox(width: 18),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 6, height: 6,
                  decoration: BoxDecoration(
                    color: flowing ? sandColor : p.label3, shape: BoxShape.circle),
                ),
                const SizedBox(width: 6),
                Text(status, style: QType.subBold.copyWith(
                  color: cd && svc.finished ? p.destructive : (flowing ? sandColor : p.label2),
                  fontSize: 12)),
              ]),
              const SizedBox(height: 4),
              Text(main, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: QType.mono.copyWith(
                  color: cd && svc.finished ? p.destructive : p.label,
                  fontSize: clockSize, height: 1.08)),
              const SizedBox(height: 6),
              Text(caption, maxLines: 2, overflow: TextOverflow.ellipsis,
                style: QType.sub.copyWith(color: p.label2, fontSize: 12)),
            ],
          )),
        ],
      ),
    );
  }

  /// 稳定的主操作区：无论设置区展开或收起，开始 / 暂停始终就在表盘正下方
  Widget _primaryActions() {
    final cd = svc.mode == 0;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(0, 12, 0, 4),
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 8,
          children: cd
              ? [
                  QButton(svc.countdownRunning ? 'bolt' : 'hourglass',
                    svc.countdownRunning ? '暂停' : (svc.finished ? '重新开始' : '开始'),
                    p: p, solid: true, minWidth: 112, onTap: _toggleCountdown),
                  QButton('arrowClockwise', '复位', p: p, minWidth: 88, onTap: () {
                    svc.resetCurrent();
                    setState(() => _setupExpanded = true);
                  }),
                ]
              : [
                  QButton(svc.stopwatchRunning ? 'bolt' : 'stopwatch',
                    svc.stopwatchRunning ? '暂停' : '开始',
                    p: p, solid: true, minWidth: 112, onTap: _toggleStopwatch),
                  QButton('clock', '计次', p: p, minWidth: 88, onTap: _lap),
                  QButton('arrowClockwise', '复位', p: p, minWidth: 88, onTap: svc.resetCurrent),
                ],
        ),
      ),
      if (cd && (svc.countdownRunning || svc.finished) && svc.finishHandled) ...[
        const SizedBox(height: 6),
        _adjustRow(),
      ],
    ]);
  }

  /// 时间到之后的持续提醒卡片：不处理就一直在，不会一闪而过
  Widget _finishCard() {
    return Group(p: p, bottomGap: 0, child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          QIcon('bell', size: 15, color: p.destructive, strokeWidth: 2.1),
          const SizedBox(width: 7),
          Text('时间到了 · ${svc.label}',
            style: QType.subBold.copyWith(color: p.destructive)),
        ]),
        const SizedBox(height: 12),
        Wrap(spacing: 8, runSpacing: 8, children: [
          QChipButton('plus', '+5 分', p: p, onTap: () => svc.snooze(5)),
          QChipButton('arrowClockwise', '再来一次', p: p, onTap: () {
            _haptic();
            svc.restartCountdown();
          }),
          QChipButton('checkmark', '知道了', p: p, onTap: svc.acknowledgeFinish),
        ]),
      ]),
    ));
  }

  /// 运行中快捷加减，不用停表重设
  Widget _adjustRow() {
    return Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
      QButton('minus', '-1 分', p: p, minWidth: 0, onTap: () => svc.adjustCountdown(-60000)),
      QButton('plus', '+1 分', p: p, minWidth: 0, onTap: () => svc.adjustCountdown(60000)),
      QButton('plus', '+5 分', p: p, minWidth: 0, onTap: () => svc.adjustCountdown(300000)),
    ]);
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
          onSubmitted: (_) => _applyInput(),
          textStyle: QType.mono.copyWith(color: p.label, fontSize: 15),
        )),
        const SizedBox(width: 8),
        QButton('checkmark', '设定', p: p, solid: true, minWidth: 74, onTap: _applyInput),
      ]),
      const SizedBox(height: 8),
      Align(
        alignment: Alignment.centerRight,
        child: QPressable(
          p: p, borderRadius: BorderRadius.circular(999),
          onTap: _saveFavorite,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              QIcon('star', size: 13, color: p.accent, strokeWidth: 2),
              const SizedBox(width: 4),
              Text('存为常用', style: QType.sub.copyWith(color: p.accent, fontSize: 12)),
            ]),
          ),
        ),
      ),
      const SizedBox(height: 10),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final preset in _presets)
          QChipButton('hourglass', preset.label, p: p,
            onTap: () {
              _haptic();
              svc.setDuration(preset.duration.inMilliseconds, preset.label);
            }),
        for (final fav in svc.favorites) ...[
          QChipButton('star', fav, p: p, onTap: () => _useFavorite(fav)),
          Tooltip(message: '移除常用：$fav',
            child: QPressable(
              p: p, borderRadius: BorderRadius.circular(999),
              onTap: () {
                svc.removeFavorite(fav);
                widget.ctx.onToast('已移除常用：$fav');
              },
              child: SizedBox(width: 36, height: 40,
                child: Center(child: QIcon('xmark', size: 13, color: p.label3, strokeWidth: 2))),
            ),
          ),
        ],
      ]),
    ]);
  }

  Widget _optionsCard() {
    return Group(p: p, bottomGap: 0, child: Column(children: [
      SettingSwitchRow('sun', '计时期间屏幕常亮',
        value: svc.keepScreenOn, p: p, onChanged: svc.setKeepScreenOn),
      if (svc.mode == 0) ...[
        RowDivider(p),
        SettingSwitchRow('bell', '结束提醒通知',
          value: svc.notifyOnFinish, p: p, onChanged: (on) {
            svc.setNotifyOnFinish(on);
            if (on) ChronoBridge.requestNotificationPermission();
          }),
      ],
    ]));
  }

  Future<void> _copyLaps(List<int> gaps) async {
    final lines = <String>['双向沙漏 · 秒表计次（共 ${svc.laps.length} 次）'];
    for (var i = 0; i < svc.laps.length; i++) {
      lines.add('第 ${svc.laps.length - i} 次：+${formatStopwatchClock(Duration(milliseconds: gaps[i]))}'
          ' / 累计 ${formatStopwatchClock(Duration(milliseconds: svc.laps[i]))}');
    }
    await Clipboard.setData(ClipboardData(text: lines.join('\n')));
    _haptic();
    widget.ctx.onToast('已复制 ${svc.laps.length} 次计次成绩');
  }

  Widget _lapList() {
    final gaps = <int>[];
    for (var i = 0; i < svc.laps.length; i++) {
      gaps.add(svc.laps[i] - (i + 1 < svc.laps.length ? svc.laps[i + 1] : 0));
    }
    final fastest = gaps.isEmpty ? 0 : gaps.reduce((a, b) => a < b ? a : b);
    final slowest = gaps.isEmpty ? 0 : gaps.reduce((a, b) => a > b ? a : b);
    final avg = gaps.isEmpty ? 0 : gaps.reduce((a, b) => a + b) ~/ gaps.length;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (gaps.length > 1) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
          child: Text('共 ${svc.laps.length} 次 · 最快 +${formatStopwatchClock(Duration(milliseconds: fastest))}'
              ' · 平均 +${formatStopwatchClock(Duration(milliseconds: avg))}'
              ' · 最慢 +${formatStopwatchClock(Duration(milliseconds: slowest))}',
            style: QType.sub.copyWith(color: p.label3, fontSize: 11.5)),
        ),
      ],
      Row(children: [
        Expanded(child: FieldLabel('clock', '计次记录（含每圈间隔）', p: p)),
        QPressable(
          p: p, borderRadius: BorderRadius.circular(999),
          onTap: () => _copyLaps(gaps),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              QIcon('share', size: 13, color: p.accent, strokeWidth: 2),
              const SizedBox(width: 4),
              Text('复制成绩', style: QType.sub.copyWith(color: p.accent, fontSize: 12)),
            ]),
          ),
        ),
      ]),
      Group(p: p, child: Column(children: [
        for (var i = 0; i < svc.laps.length; i++) ...[
          if (i > 0) RowDivider(p),
          Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(children: [
              Text('第 ${svc.laps.length - i} 次',
                style: QType.body.copyWith(color: p.label2, fontSize: 13.5)),
              if (gaps.length > 1 && gaps[i] == fastest) ...[
                const SizedBox(width: 5),
                Text('最快', style: QType.sub.copyWith(color: p.accent, fontSize: 10.5)),
              ],
              const Spacer(),
              Text('+${formatStopwatchClock(Duration(milliseconds: gaps[i]))}',
                style: QType.body.copyWith(color: p.accent, fontFamily: 'monospace', fontSize: 12.5)),
              const SizedBox(width: 8),
              Text(formatStopwatchClock(Duration(milliseconds: svc.laps[i])),
                style: QType.body.copyWith(color: p.label, fontFamily: 'monospace', fontSize: 14)),
            ]),
          ),
        ],
      ])),
    ]);
  }
}

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'glass.dart';
import 'icons.dart';
import 'motion.dart';
import 'theme.dart';
import 'widgets.dart';

/// ============================================================
/// 通用滚动选择器（2.17 UX/UE 改造）
///
/// 结构化数值（时长、身高、体重、人数、日期等）不应该让用户
/// 在一个文本框里按空格/逗号拼多个参数，也不应该靠猜格式。
/// 这里提供统一的滚轮列、时长滚轮、日期滚轮与单选胶囊，
/// 全部沿用 QPalette 的明暗与强调色，不引入按钮高光或网格波浪。
/// ============================================================

/// 单列滚轮。选中项居中高亮，非选中项按距离渐隐；
/// 外部 selected 变化时（例如点了快捷时长）自动同步滚轮位置。
class QWheelColumn extends StatefulWidget {
  final List<String> items;
  final int selected;
  final ValueChanged<int> onSelected;
  final QPalette p;
  final String? label;
  final double height;
  final double itemExtent;
  final Key? wheelKey;

  const QWheelColumn({
    Key? key,
    required this.items,
    required this.selected,
    required this.onSelected,
    required this.p,
    this.label,
    this.height = 102,
    this.itemExtent = 34,
    this.wheelKey,
  }) : super(key: key);

  @override
  State<QWheelColumn> createState() => _QWheelColumnState();
}

class _QWheelColumnState extends State<QWheelColumn> {
  late final FixedExtentScrollController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = FixedExtentScrollController(initialItem: _clamped(widget.selected, widget.items.length));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  static int _clamped(int v, int len) =>
      len <= 0 ? 0 : v.clamp(0, len - 1);

  @override
  void didUpdateWidget(QWheelColumn old) {
    super.didUpdateWidget(old);
    final target = _clamped(widget.selected, widget.items.length);
    if (target != _ctrl.selectedItem) {
      // 延后到帧末同步，避免在父级 build 过程中触发滚动回调与 setState
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _ctrl.selectedItem != target) {
          _ctrl.jumpToItem(target);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    final rows = widget.height / widget.itemExtent;
    final half = rows / 2;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (widget.label != null) ...[
        Text(widget.label!, style: QType.sub.copyWith(color: p.label3, fontSize: 12)),
        const SizedBox(height: 4),
      ],
      SizedBox(
        height: widget.height,
        child: Stack(children: [
          // 静态选中槽：仅用底色与细线界定选区，不做高光特效
          Positioned.fill(
            child: IgnorePointer(
              child: Center(
                child: Container(
                  height: widget.itemExtent,
                  decoration: BoxDecoration(
                    color: p.accentWash,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: p.hairline, width: 0.6),
                  ),
                ),
              ),
            ),
          ),
          ListWheelScrollView.useDelegate(
            key: widget.wheelKey,
            controller: _ctrl,
            itemExtent: widget.itemExtent,
            diameterRatio: 2.4,
            perspective: 0.0025,
            squeeze: 0.94,
            physics: const FixedExtentScrollPhysics(),
            onSelectedItemChanged: (i) {
              // 忽略由外部同步位置引起的回声，避免重复写状态
              if (i != widget.selected && i >= 0 && i < widget.items.length) {
                widget.onSelected(i);
              }
            },
            childDelegate: ListWheelChildBuilderDelegate(
              childCount: widget.items.length,
              builder: (context, i) {
                final dist = (i - (_ctrl.hasClients ? _ctrl.selectedItem : widget.selected)).abs();
                final selected = dist < 0.5;
                // 距离中心越远越淡，形成纵向层次；高亮行始终清晰可读
                final alpha = (1.0 - (dist / (half + 0.6)).clamp(0.0, 0.85));
                final color = selected
                    ? p.accent
                    : p.label2.withOpacity(alpha.clamp(0.22, 1.0));
                return Center(
                  child: Text(
                    widget.items[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: (selected ? QType.subBold : QType.sub).copyWith(
                      color: color,
                      fontSize: selected ? 20 : 16,
                      height: 1.0,
                    ),
                  ),
                );
              },
            ),
          ),
        ]),
      ),
    ]);
  }
}

/// 时 / 分 / 秒三列时长滚轮，滚动即反馈，不需要打字或猜格式。
class QDurationWheel extends StatelessWidget {
  final int hours;
  final int minutes;
  final int seconds;
  final ValueChanged<Duration> onChanged;
  final QPalette p;

  const QDurationWheel({
    Key? key,
    required this.hours,
    required this.minutes,
    required this.seconds,
    required this.onChanged,
    required this.p,
  }) : super(key: key);

  static const int maxHours = 99;
  static List<String> get _hours => List.generate(maxHours + 1, (i) => i.toString().padLeft(2, '0'));
  static List<String> get _mins => List.generate(60, (i) => i.toString().padLeft(2, '0'));

  @override
  Widget build(BuildContext context) {
    final h = hours.clamp(0, maxHours);
    final m = minutes.clamp(0, 59);
    final s = seconds.clamp(0, 59);
    void emit(int nh, int nm, int ns) =>
        onChanged(Duration(hours: nh, minutes: nm, seconds: ns));
    return Row(children: [
      Expanded(child: QWheelColumn(
        key: const ValueKey('chrono-wheel-hours'),
        wheelKey: const ValueKey('chrono-wheel-hours-list'),
        label: '时', items: _hours, selected: h, p: p,
        onSelected: (v) => emit(v, m, s),
      )),
      SizedBox(width: 6, child: Center(child: Text(':', style: QType.subBold.copyWith(color: p.label3)))),
      Expanded(child: QWheelColumn(
        key: const ValueKey('chrono-wheel-minutes'),
        wheelKey: const ValueKey('chrono-wheel-minutes-list'),
        label: '分', items: _mins, selected: m, p: p,
        onSelected: (v) => emit(h, v, s),
      )),
      SizedBox(width: 6, child: Center(child: Text(':', style: QType.subBold.copyWith(color: p.label3)))),
      Expanded(child: QWheelColumn(
        key: const ValueKey('chrono-wheel-seconds'),
        wheelKey: const ValueKey('chrono-wheel-seconds-list'),
        label: '秒', items: _mins, selected: s, p: p,
        onSelected: (v) => emit(h, m, v),
      )),
    ]);
  }
}

/// 年 / 月 / 日三列日期滚轮，自动按年份与月份修正最大天数。
class QDateWheel extends StatelessWidget {
  final DateTime date;
  final ValueChanged<DateTime> onChanged;
  final QPalette p;
  final String? prefix;

  const QDateWheel({
    Key? key,
    required this.date,
    required this.onChanged,
    required this.p,
    this.prefix,
  }) : super(key: key);

  static const int minYear = 2000;
  static const int maxYear = 2100;
  static List<String> get _years =>
      List.generate(maxYear - minYear + 1, (i) => '${minYear + i}');
  static List<String> get _months => List.generate(12, (i) => '${i + 1}');

  static int daysIn(int year, int month) =>
      DateTime(year, month + 1, 0).day;

  static List<String> days(int year, int month) =>
      List.generate(daysIn(year, month), (i) => '${i + 1}');

  @override
  Widget build(BuildContext context) {
    final y = date.year.clamp(minYear, maxYear);
    final mo = date.month.clamp(1, 12);
    final d = date.day.clamp(1, daysIn(y, mo));
    void emit(int ny, int nm, int nd) =>
        onChanged(DateTime(ny, nm, nd.clamp(1, daysIn(ny, nm))));
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (prefix != null) ...[
        Align(
          alignment: Alignment.centerLeft,
          child: Text(prefix!, style: QType.sub.copyWith(color: p.label3, fontSize: 12)),
        ),
        const SizedBox(height: 2),
      ],
      Row(children: [
        Expanded(flex: 2, child: QWheelColumn(
          label: '年', items: _years, selected: y - minYear, p: p,
          onSelected: (v) => emit(minYear + v, mo, d),
        )),
        const SizedBox(width: 4),
        Expanded(child: QWheelColumn(
          label: '月', items: _months, selected: mo - 1, p: p,
          onSelected: (v) => emit(y, v + 1, d),
        )),
        const SizedBox(width: 4),
        Expanded(child: QWheelColumn(
          label: '日', items: days(y, mo), selected: d - 1, p: p,
          onSelected: (v) => emit(y, mo, v + 1),
        )),
      ]),
    ]);
  }
}

/// 单选胶囊组：用于把「枚举选择」从手填文本里分离出来。
/// 选中项用主题强调色填充，与 QChipButton 视觉一致，无高光特效。
class QChoiceChips extends StatelessWidget {
  final List<String> options;
  final String selected;
  final ValueChanged<String> onSelected;
  final QPalette p;

  const QChoiceChips({
    Key? key,
    required this.options,
    required this.selected,
    required this.onSelected,
    required this.p,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (final o in options) _chip(o),
    ]);
  }

  Widget _chip(String text) {
    final active = text == selected;
    return QPressable(
      p: p,
      borderRadius: BorderRadius.circular(999),
      onTap: () => onSelected(text),
      child: AnimatedContainer(
        duration: QMotion.ms(140),
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: active ? p.accentFill : p.field,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: active ? p.accentFill : p.hairline, width: active ? 0 : 0.6),
        ),
        alignment: Alignment.center,
        child: Text(text, style: QType.sub.copyWith(
          color: active ? p.accentOnFill : p.label,
          fontSize: 12.5, fontWeight: FontWeight.w500)),
      ),
    );
  }
}

/// 可视化色轮：外圈拖动选色相，内圈拖动选饱和度，另配明度滑块。
/// 颜色输入一律用「点 / 拖 / 选」，不要求用户手打任何 HEX 字符。
class QColorWheel extends StatelessWidget {
  final double hue, saturation, value;
  final QPalette p;
  final ValueChanged<HSVColor> onChanged;
  const QColorWheel({Key? key, required this.hue, required this.saturation,
    required this.value, required this.p, required this.onChanged}) : super(key: key);

  static const double size = 176;
  static const double ringWidth = 14;

  void _pan(Offset pos) {
    final c = const Offset(size / 2, size / 2);
    final d = pos - c;
    final discR = size / 2 - ringWidth - 2;
    final ang = (math.atan2(d.dy, d.dx) * 180 / math.pi + 360) % 360;
    if (d.distance >= discR + 2) {
      onChanged(HSVColor.fromAHSV(1, ang, saturation, value));
    } else {
      onChanged(HSVColor.fromAHSV(1, ang, (d.distance / discR).clamp(0.0, 1.0), value));
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanDown: (d) => _pan(d.localPosition),
      onPanUpdate: (d) => _pan(d.localPosition),
      child: CustomPaint(
        size: const Size.square(size),
        painter: _QWheelPainter(hue: hue, saturation: saturation, value: value, p: p),
      ),
    );
  }
}

class _QWheelPainter extends CustomPainter {
  final double hue, saturation, value;
  final QPalette p;
  const _QWheelPainter({required this.hue, required this.saturation,
    required this.value, required this.p});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    const ring = QColorWheel.ringWidth;
    final discR = radius - ring - 2;
    final rainbow = [
      const Color(0xFFFF0000), const Color(0xFFFFFF00), const Color(0xFF00FF00),
      const Color(0xFF00FFFF), const Color(0xFF0000FF), const Color(0xFFFF00FF),
      const Color(0xFFFF0000),
    ];

    canvas.drawCircle(c, radius - ring / 2, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = ring
      ..shader = SweepGradient(center: Alignment.center, colors: rainbow).createShader(Offset.zero & size));

    final hueColor = HSVColor.fromAHSV(1, hue, 1, 1).toColor();
    final discRect = Rect.fromCircle(center: c, radius: discR);
    canvas.drawCircle(c, discR, Paint()..color = hueColor);
    canvas.drawCircle(c, discR, Paint()
      ..shader = RadialGradient(
        center: Alignment.center,
        colors: [Colors.white, hueColor.withOpacity(0)],
      ).createShader(discRect));
    canvas.drawCircle(c, discR, Paint()..color = Colors.black.withOpacity(1 - value));

    final rad = hue * math.pi / 180;
    final ringPt = c + Offset(math.cos(rad), math.sin(rad)) * (radius - ring / 2);
    canvas.drawCircle(ringPt, 8, Paint()
      ..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 3);
    canvas.drawCircle(ringPt, 8, Paint()
      ..color = Colors.black.withOpacity(0.28)..style = PaintingStyle.stroke..strokeWidth = 1);

    final discPt = c + Offset(math.cos(rad), math.sin(rad)) * (discR * saturation);
    final sel = HSVColor.fromAHSV(1, hue, saturation, value).toColor();
    canvas.drawCircle(discPt, 8, Paint()
      ..color = Colors.white..style = PaintingStyle.stroke..strokeWidth = 3.5);
    canvas.drawCircle(discPt, 8, Paint()
      ..color = sel..style = PaintingStyle.stroke..strokeWidth = 1.6);
  }

  @override
  bool shouldRepaint(covariant _QWheelPainter old) =>
      old.hue != hue || old.saturation != saturation || old.value != value || old.p != p;
}

/// 常用颜色预设：不想调色时一点即选，不需要任何输入。
const List<Color> Q_COLOR_SWATCHES = [
  Color(0xFFF97316), Color(0xFFEF4444), Color(0xFFEC4899), Color(0xFFA855F7),
  Color(0xFF3B82F6), Color(0xFF06B6D4), Color(0xFF10B981), Color(0xFFEAB308),
  Color(0xFF111827), Color(0xFF64748B), Color(0xFFE5E7EB), Color(0xFFFFFFFF),
];

/// 完整可视化取色器：只读色值展示（可点复制）+ 色轮 + 明度滑块 + 预设色块。
/// 不会出现任何 TextField，颜色只能通过拖、滑、点来改变。
class QColorPicker extends StatelessWidget {
  final Color color;
  final ValueChanged<Color> onChanged;
  final QPalette p;
  final Key? wheelKey;
  final ValueChanged<String>? onToast;
  const QColorPicker({
    Key? key,
    required this.color,
    required this.onChanged,
    required this.p,
    this.wheelKey,
    this.onToast,
  }) : super(key: key);

  static String hexOf(Color c) =>
      '#${(c.value & 0xFFFFFF).toRadixString(16).toUpperCase().padLeft(6, '0')}';

  static String rgbOf(Color c) => 'rgb(${c.red}, ${c.green}, ${c.blue})';

  void _emit(HSVColor hsv) => onChanged(hsv.toColor());

  Widget _swatch(int index, Color c) => QPressable(
    key: ValueKey('color-swatch-$index'),
    p: p, borderRadius: BorderRadius.circular(999),
    onTap: () => onChanged(c),
    child: Container(
      width: 28, height: 28,
      decoration: BoxDecoration(
        color: c, shape: BoxShape.circle,
        border: Border.all(
          color: c.value == color.value ? p.accent : p.hairlineStrong,
          width: c.value == color.value ? 2.4 : 0.8),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final hsv = HSVColor.fromColor(color);
    final hex = hexOf(color);
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Group(p: p, bottomGap: 12, child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Row(children: [
          Container(
            key: const ValueKey('color-preview'),
            width: 42, height: 42,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.hairlineStrong, width: 0.8),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(hex, key: const ValueKey('color-hex-readout'),
              style: QType.mono.copyWith(color: p.label, fontSize: 16)),
            const SizedBox(height: 2),
            Text(rgbOf(color),
              style: QType.monoSmall.copyWith(color: p.label2, fontSize: 11.5)),
          ])),
          QPressable(
            p: p, borderRadius: BorderRadius.circular(999),
            onTap: () async {
              onToast?.call('已复制 $hex');
              await Clipboard.setData(ClipboardData(text: hex));
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                QIcon('docOnDoc', size: 13, color: p.accent, strokeWidth: 2),
                const SizedBox(width: 4),
                Text('复制', style: QType.sub.copyWith(color: p.accent, fontSize: 12)),
              ]),
            ),
          ),
        ]),
      )),
      Center(child: QColorWheel(
        key: wheelKey,
        hue: hsv.hue, saturation: hsv.saturation, value: hsv.value,
        p: p, onChanged: _emit,
      )),
      const SizedBox(height: 4),
      Row(children: [
        SizedBox(width: 30, child: Text('明度', style: QType.sub.copyWith(color: p.label3, fontSize: 12))),
        Expanded(child: Slider(
          key: const ValueKey('color-value-slider'),
          value: hsv.value, min: 0.05, max: 1,
          activeColor: color, inactiveColor: p.field,
          onChanged: (v) => _emit(HSVColor.fromAHSV(1, hsv.hue, hsv.saturation, v)),
        )),
      ]),
      const SizedBox(height: 6),
      Wrap(spacing: 10, runSpacing: 10, children: [
        for (int i = 0; i < Q_COLOR_SWATCHES.length; i++)
          _swatch(i, Q_COLOR_SWATCHES[i]),
      ]),
    ]);
  }
}

/// 年 / 月 / 日 / 时 / 分 / 秒六列时间滚轮，时间戳工具使用。
class QDateTimeWheel extends StatelessWidget {
  final DateTime date;
  final ValueChanged<DateTime> onChanged;
  final QPalette p;
  const QDateTimeWheel({Key? key, required this.date, required this.onChanged, required this.p})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final y = date.year.clamp(QDateWheel.minYear, QDateWheel.maxYear);
    final mo = date.month.clamp(1, 12);
    final d = date.day.clamp(1, QDateWheel.daysIn(y, mo));
    final h = date.hour.clamp(0, 23);
    final mi = date.minute.clamp(0, 59);
    final s = date.second.clamp(0, 59);
    void emit(int ny, int nm, int nd, int nh, int nmi, int ns) =>
        onChanged(DateTime(ny, nm, nd.clamp(1, QDateWheel.daysIn(ny, nm)), nh, nmi, ns));
    final cols = <Widget>[
      QWheelColumn(label: '年', items: QDateWheel._years, selected: y - QDateWheel.minYear,
        onSelected: (v) => emit(QDateWheel.minYear + v, mo, d, h, mi, s), p: p),
      QWheelColumn(label: '月', items: QDateWheel._months, selected: mo - 1,
        onSelected: (v) => emit(y, v + 1, d, h, mi, s), p: p),
      QWheelColumn(label: '日', items: QDateWheel.days(y, mo), selected: d - 1,
        onSelected: (v) => emit(y, mo, v + 1, h, mi, s), p: p),
      QWheelColumn(label: '时', items: List.generate(24, (i) => '$i'), selected: h,
        onSelected: (v) => emit(y, mo, d, v, mi, s), p: p),
      QWheelColumn(label: '分', items: List.generate(60, (i) => i.toString().padLeft(2, '0')),
        selected: mi, onSelected: (v) => emit(y, mo, d, h, v, s), p: p),
      QWheelColumn(label: '秒', items: List.generate(60, (i) => i.toString().padLeft(2, '0')),
        selected: s, onSelected: (v) => emit(y, mo, d, h, mi, v), p: p),
    ];
    // 窄屏分两行，每行三列，保证每列都有足够的可点宽度
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        for (int i = 0; i < 3; i++) ...[
          if (i > 0) const SizedBox(width: 4),
          Expanded(child: cols[i]),
        ],
      ]),
      const SizedBox(height: 6),
      Row(children: [
        for (int i = 3; i < 6; i++) ...[
          if (i > 3) const SizedBox(width: 4),
          Expanded(child: cols[i]),
        ],
      ]),
    ]);
  }
}

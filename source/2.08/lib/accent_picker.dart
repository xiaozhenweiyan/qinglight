import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'align.dart';
import 'glass.dart';
import 'icons.dart';
import 'theme.dart';

/// 主题颜色弹层：背景色与按钮色完全分离。
/// - 「配色」页：5 套四色配色方案 + 8 套单色主题
/// - 「自定义」页：色轮（色相环 + HSV 圆盘）+ 可拖动 R / G / B 三条滑条 + HEX
/// 选中即时生效并持久化，所有内容水平与竖直严格居中。
class AccentPickerSheet extends StatefulWidget {
  final String current;
  final int? bgColor;
  final int buttonColor;
  final QPalette p;
  final ValueChanged<String> onPick;
  final ValueChanged<QColorScheme> onPickScheme;
  final ValueChanged<int?> onPickBackground;
  final ValueChanged<int> onPickButton;
  final VoidCallback onDone;
  const AccentPickerSheet({
    Key? key,
    required this.current,
    required this.p,
    required this.onPick,
    required this.onPickScheme,
    required this.onPickBackground,
    required this.onPickButton,
    required this.onDone,
    this.bgColor,
    this.buttonColor = 0xFFFF9F4A,
  }) : super(key: key);

  @override
  State<AccentPickerSheet> createState() => _AccentPickerSheetState();
}

class _AccentPickerSheetState extends State<AccentPickerSheet> {
  int _tab = 0; // 0 配色 / 1 自定义
  int _target = 0; // 0 背景色 / 1 按钮色
  late HSVColor _hsv;
  late final TextEditingController _hex;

  @override
  void initState() {
    super.initState();
    _hsv = HSVColor.fromColor(Color(widget.buttonColor));
    _hex = TextEditingController(text: _hexText(widget.buttonColor));
  }

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  static String _hexText(int rgb) =>
      '#${(rgb & 0xFFFFFF).toRadixString(16).toUpperCase().padLeft(6, '0')}';

  int get _editingRgb => _target == 0
      ? (widget.bgColor ?? (widget.p.dark ? 0xFF000000 : 0xFFFFFFFF))
      : widget.buttonColor;

  void _selectTarget(int target) {
    if (_target == target) return;
    setState(() {
      _target = target;
      _hsv = HSVColor.fromColor(Color(_editingRgb));
      _hex.text = _hexText(_editingRgb);
    });
  }

  void _emit(int rgb, bool updateHex) {
    setState(() {
      _hsv = HSVColor.fromColor(Color(rgb));
      if (updateHex) _hex.text = _hexText(rgb);
    });
    if (_target == 0) {
      widget.onPickBackground(rgb);
    } else {
      widget.onPickButton(rgb);
    }
  }

  void _hsvChanged(HSVColor hsv) => _emit(hsv.toColor().value, true);

  void _rgbChanged(int r, int g, int b) =>
      _emit(0xFF000000 | (r << 16) | (g << 8) | b, true);

  void _parseHex(String raw) {
    final s = raw.trim().replaceFirst('#', '');
    if (s.length != 6) return;
    final v = int.tryParse(s, radix: 16);
    if (v == null) return;
    _emit(0xFF000000 | v, false);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    return Container(
      color: const Color(0x66000000),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onDone,
        child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          child: GestureDetector(
            onTap: () {},
            child: QGlassSurface(
            p: p, blur: 18, opacity: p.dark ? 0.94 : 0.96, liveBlur: false,
            borderRadius: BorderRadius.circular(22),
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
                child: QAlign.scope(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    // 标题行：左右等宽占位，标题严格落在正中
                    Row(children: [
                      const SizedBox(width: 36),
                      Expanded(child: QAlign.text('主题颜色',
                        style: QType.headline.copyWith(color: p.label, fontSize: 19, fontWeight: FontWeight.w600))),
                      QPressable(p: p, borderRadius: BorderRadius.circular(999),
                        onTap: widget.onDone,
                        child: SizedBox(width: 36, height: 36,
                          child: Center(child: QIcon('xmark', size: 19, color: p.label2, strokeWidth: 2)))),
                    ]),
                    const SizedBox(height: 12),
                    QAlign.segmented(p: p, labels: const ['配色', '自定义'],
                      selected: _tab, onSelect: (i) => setState(() => _tab = i)),
                    const SizedBox(height: 16),
                    if (_tab == 0) _presets(p) else _customPicker(p),
                    const SizedBox(height: 16),
                    SizedBox(width: double.infinity,
                      child: QGlassButton('checkmark', '完成', p: p, solid: true,
                        minWidth: 0, height: 46, onTap: widget.onDone)),
                  ]),
                ),
              ),
            ),
          ),
          ),
        ),
        ),
      ),
    );
  }

  Widget _presets(QPalette p) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      QAlign.text('配色方案', style: QType.subBold.copyWith(color: p.label2)),
      const SizedBox(height: 10),
      for (final s in Q_COLOR_SCHEMES) ...[
        QPressable(
          p: p, borderRadius: BorderRadius.circular(12),
          onTap: () => widget.onPickScheme(s),
          child: Container(
            height: 52,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: widget.current == s.id ? p.accentWash : p.field,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: widget.current == s.id ? p.accent : p.hairline,
                width: widget.current == s.id ? 1.2 : 0.5),
            ),
            child: Row(children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                for (final c in [s.bg, s.surface, s.button, s.highlight]) ...[
                  Container(width: 22, height: 22,
                    decoration: BoxDecoration(
                      color: Color(c), shape: BoxShape.circle,
                      border: Border.all(color: p.hairlineStrong, width: 0.5))),
                  const SizedBox(width: 5),
                ],
              ]),
              const SizedBox(width: 10),
              Expanded(child: QAlign.text(s.name,
                style: QType.body.copyWith(color: p.label, fontSize: 14,
                  fontWeight: widget.current == s.id ? FontWeight.w600 : FontWeight.w400))),
            ]),
          ),
        ),
        const SizedBox(height: 8),
      ],
      const SizedBox(height: 8),
      QAlign.text('单色主题', style: QType.subBold.copyWith(color: p.label2)),
      const SizedBox(height: 10),
      GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 4,
        mainAxisSpacing: 12,
        crossAxisSpacing: 6,
        childAspectRatio: 0.86,
        children: [
          for (final a in Q_ACCENTS)
            _Swatch(
              accent: a,
              color: Color(p.dark ? a.dark : a.light),
              selected: widget.current == a.id,
              p: p,
              onTap: () => widget.onPick(a.id),
            ),
        ],
      ),
    ]);
  }

  Widget _customPicker(QPalette p) {
    final c = Color(_editingRgb);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      QAlign.segmented(p: p, labels: const ['背景色', '按钮色'],
        selected: _target, onSelect: _selectTarget, height: 38),
      const SizedBox(height: 14),
      // 预览 + HEX 输入
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(width: 36, height: 36,
          decoration: BoxDecoration(
            color: c, borderRadius: BorderRadius.circular(10),
            border: Border.all(color: p.hairlineStrong, width: 0.8))),
        const SizedBox(width: 10),
        SizedBox(
          width: 148, height: 38,
          child: Center(child: TextField(
            key: const ValueKey('accent-hex-field'),
            controller: _hex,
            onChanged: _parseHex,
            textAlign: TextAlign.center,
            style: QType.mono.copyWith(color: p.label, fontSize: 14),
            cursorColor: p.accent,
            decoration: InputDecoration(
              isDense: true, contentPadding: EdgeInsets.zero,
              border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none,
              hintText: '#RRGGBB',
              hintStyle: QType.monoSmall.copyWith(color: p.label3),
            ),
          )),
        ),
      ]),
      const SizedBox(height: 14),
      // 色轮：外圈色相环 + 内部 HSV 圆盘
      Center(child: _ColorWheel(
        key: const ValueKey('accent-color-wheel'),
        hue: _hsv.hue, saturation: _hsv.saturation, value: _hsv.value,
        p: p,
        onChanged: _hsvChanged,
      )),
      const SizedBox(height: 14),
      _rgbSlider('R', c.red, const Color(0xFFFF3B30), (v) => _rgbChanged(v, c.green, c.blue)),
      _rgbSlider('G', c.green, const Color(0xFF34C759), (v) => _rgbChanged(c.red, v, c.blue)),
      _rgbSlider('B', c.blue, const Color(0xFF007AFF), (v) => _rgbChanged(c.red, c.green, v)),
    ]);
  }

  Widget _rgbSlider(String label, int value, Color tint, ValueChanged<int> onChanged) {
    final p = widget.p;
    return SizedBox(
      height: 34,
      child: Row(children: [
        SizedBox(width: 22, child: QAlign.text(label,
          style: QType.subBold.copyWith(color: tint, fontSize: 13))),
        const SizedBox(width: 8),
        Expanded(child: SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: tint,
            inactiveTrackColor: p.field,
            thumbColor: tint,
            overlayColor: tint.withOpacity(0.16),
            thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8),
            trackHeight: 5,
          ),
          child: Slider(
            key: ValueKey('accent-rgb-$label'),
            value: value.toDouble(),
            min: 0, max: 255,
            onChanged: (v) => onChanged(v.round()),
          ),
        )),
        SizedBox(width: 32, child: QAlign.text('$value',
          style: QType.monoSmall.copyWith(color: p.label2, fontSize: 11.5))),
      ]),
    );
  }
}

/// 色轮：外圈可拖动的色相环 + 内部可拖动的饱和度 / 明度圆盘。
class _ColorWheel extends StatelessWidget {
  final double hue, saturation, value;
  final QPalette p;
  final ValueChanged<HSVColor> onChanged;
  const _ColorWheel({Key? key, required this.hue, required this.saturation,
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
        painter: _WheelPainter(hue: hue, saturation: saturation, value: value, p: p),
      ),
    );
  }
}

class _WheelPainter extends CustomPainter {
  final double hue, saturation, value;
  final QPalette p;
  const _WheelPainter({required this.hue, required this.saturation,
    required this.value, required this.p});

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;
    const ring = _ColorWheel.ringWidth;
    final discR = radius - ring - 2;
    final rainbow = [
      const Color(0xFFFF0000), const Color(0xFFFFFF00), const Color(0xFF00FF00),
      const Color(0xFF00FFFF), const Color(0xFF0000FF), const Color(0xFFFF00FF),
      const Color(0xFFFF0000),
    ];

    // 外圈色相环
    canvas.drawCircle(c, radius - ring / 2, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = ring
      ..shader = SweepGradient(center: Alignment.center, colors: rainbow).createShader(Offset.zero & size));

    // 内部 HSV 圆盘：色相 → 中心白色渐变 → 明度遮罩
    final hueColor = HSVColor.fromAHSV(1, hue, 1, 1).toColor();
    final discRect = Rect.fromCircle(center: c, radius: discR);
    canvas.drawCircle(c, discR, Paint()..color = hueColor);
    canvas.drawCircle(c, discR, Paint()
      ..shader = RadialGradient(
        center: Alignment.center,
        colors: [Colors.white, hueColor.withOpacity(0)],
      ).createShader(discRect));
    canvas.drawCircle(c, discR, Paint()..color = Colors.black.withOpacity(1 - value));

    // 圆环选点
    final rad = hue * math.pi / 180;
    final ringPt = c + Offset(math.cos(rad), math.sin(rad)) * (radius - ring / 2);
    canvas.drawCircle(ringPt, 8, Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3);
    canvas.drawCircle(ringPt, 8, Paint()
      ..color = Colors.black.withOpacity(0.28)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1);

    // 圆盘选点
    final discPt = c + Offset(math.cos(rad), math.sin(rad)) * (discR * saturation);
    final sel = HSVColor.fromAHSV(1, hue, saturation, value).toColor();
    canvas.drawCircle(discPt, 8, Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5);
    canvas.drawCircle(discPt, 8, Paint()
      ..color = sel
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6);
  }

  @override
  bool shouldRepaint(covariant _WheelPainter old) =>
      old.hue != hue || old.saturation != saturation || old.value != value || old.p != p;
}

class _Swatch extends StatelessWidget {
  final QAccent accent;
  final Color color;
  final bool selected;
  final QPalette p;
  final VoidCallback onTap;
  const _Swatch({Key? key, required this.accent, required this.color,
    required this.selected, required this.p, required this.onTap}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return QPressable(
      p: p, borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 40, height: 40,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(999),
            border: selected
                ? Border.all(color: p.label.withOpacity(0.32), width: 3)
                : null,
          ),
          child: selected
              ? Center(child: QIcon('checkmark', size: 18,
                  color: color.computeLuminance() > 0.42 ? Colors.black : Colors.white,
                  strokeWidth: 2.6))
              : null,
        ),
        const SizedBox(height: 6),
        QAlign.text(accent.name, style: QType.sub.copyWith(
          color: selected ? p.label : p.label2,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w400)),
      ]),
    );
  }
}

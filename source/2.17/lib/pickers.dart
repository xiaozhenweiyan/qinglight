import 'package:flutter/material.dart';
import 'glass.dart';
import 'motion.dart';
import 'theme.dart';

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

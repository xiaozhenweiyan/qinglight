import 'package:flutter/material.dart';
import 'glass.dart';
import 'icons.dart';
import 'motion.dart';
import 'theme.dart';
import 'tools.dart';

/// 轻微不对称的纸页圆角：刻意避开「四角同半径」的生成式圆角矩形。
BorderRadius qPaperRadius(double r) => BorderRadius.only(
  topLeft: Radius.circular(r),
  topRight: Radius.circular(r * 0.62),
  bottomLeft: Radius.circular(r * 0.72),
  bottomRight: Radius.circular(r),
);

/// 纸感卡面：高不透明暖纸底 + 轻描边 + 短柔影，替代大面积磨砂玻璃。
/// 左缘可选一条签名色条，替代套娃式双层描边。
class QPaperCard extends StatelessWidget {
  final Widget child;
  final QPalette p;
  final EdgeInsetsGeometry margin;
  final Color? stripe;
  final bool selected;

  const QPaperCard({
    Key? key, required this.child, required this.p,
    this.margin = EdgeInsets.zero, this.stripe, this.selected = false,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final radius = qPaperRadius(10);
    final base = p.dark
        ? Color.lerp(p.surface, p.surface2, 0.55)!
        : Color.lerp(p.surface, const Color(0xFFFBF7F0), 0.55)!;
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: selected ? Color.lerp(base, p.accent, p.dark ? 0.14 : 0.08) : base,
        borderRadius: radius,
        border: Border.all(
          color: p.dark ? Colors.white.withOpacity(0.07) : Colors.black.withOpacity(0.07),
          width: 0.6,
        ),
        boxShadow: [
          BoxShadow(
            color: p.dark ? Colors.black.withOpacity(0.22) : Colors.black.withOpacity(0.055),
            blurRadius: 6,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Stack(children: [
          if (stripe != null)
            Positioned(
              left: 0, top: 0, bottom: 0,
              child: Container(
                width: selected ? 3 : 2,
                color: stripe!.withOpacity(selected ? 1.0 : 0.78),
              ),
            ),
          child,
        ]),
      ),
    );
  }
}

/// 纸页上的细墨线：用于秩序分隔，不叠卡片、不加高光。
class QInkDivider extends StatelessWidget {
  final QPalette p;
  final double indent;
  const QInkDivider(this.p, {Key? key, this.indent = 0}) : super(key: key);

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(left: indent),
    child: Container(
      height: 0.6,
      color: p.dark ? Colors.white.withOpacity(0.10) : Colors.black.withOpacity(0.10),
    ),
  );
}

class SectionHead extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget? trailing;
  final QPalette p;
  const SectionHead(this.title, {Key? key, this.actionLabel, this.onAction, this.trailing, required this.p}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final hasAction = trailing != null || (actionLabel != null && onAction != null);
    return Padding(
      padding: const EdgeInsets.fromLTRB(QMetrics.titleInset, 0, QMetrics.titleInset, 14),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 22),
        child: Stack(alignment: Alignment.center, children: [
          Center(child: Text(title, textAlign: TextAlign.center,
            style: QType.subBold.copyWith(color: p.label2))),
          if (hasAction)
            Positioned(
              right: 0,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (trailing != null) trailing!,
                if (trailing != null && actionLabel != null && onAction != null)
                  const SizedBox(width: 10),
                if (actionLabel != null && onAction != null)
                  QPressable(
                    p: p, onTap: onAction,
                    borderRadius: BorderRadius.circular(999),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(actionLabel!, style: QType.sub.copyWith(color: p.accent, fontWeight: FontWeight.w500)),
                      const SizedBox(width: 4),
                      QIcon('chevRight', size: 14, color: p.accent, strokeWidth: 2.3),
                    ]),
                  ),
              ]),
            ),
        ]),
      ),
    );
  }
}

class Group extends StatelessWidget {
  final Widget child;
  final QPalette p;
  final double bottomGap;
  const Group({Key? key, required this.child, required this.p, this.bottomGap = 28}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return QGlassSurface(
      margin: EdgeInsets.only(bottom: bottomGap),
      p: p,
      blur: 10,
      opacity: 0.86,
      animated: true,
      child: child,
    );
  }
}

class Subhead extends StatelessWidget {
  final String title;
  final int count;
  final QPalette p;
  const Subhead(this.title, this.count, {Key? key, required this.p}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(color: p.surface2, border: Border(bottom: BorderSide(color: p.hairline, width: 0.5))),
      child: Stack(alignment: Alignment.center, children: [
        Center(child: Text(title, textAlign: TextAlign.center,
          style: QType.subBold.copyWith(color: p.label2))),
        Align(
          alignment: Alignment.centerRight,
          child: Text('$count', style: QType.sub.copyWith(color: p.label2, fontSize: 12, fontWeight: FontWeight.w400)),
        ),
      ]),
    );
  }
}

class ToolRow extends StatelessWidget {
  final QTool tool;
  final String? meta;
  final bool showHint;
  final QPalette p;
  final VoidCallback onTap;
  final String? highlight;
  const ToolRow({Key? key, required this.tool, this.meta, this.showHint = true, required this.p, required this.onTap, this.highlight})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    return QPressable(
      p: p,
      onTap: onTap,
      child: Container(
        height: QMetrics.rowHeight,
        padding: const EdgeInsets.fromLTRB(16, 8, 14, 8),
        child: Row(children: [
          Container(
            width: 34, height: 34,
            decoration: BoxDecoration(color: p.field, borderRadius: BorderRadius.circular(9)),
            child: Center(child: QIcon(tool.icon, size: 18, color: p.label2, strokeWidth: 1.8)),
          ),
          const SizedBox(width: 14),
          Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            _title(),
            if (showHint) ...[
              const SizedBox(height: 3),
              Text('${tool.group} · ${tool.hint}',
                style: QType.sub.copyWith(color: p.label2), maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ])),
          if (meta != null && meta!.isNotEmpty) ...[
            const SizedBox(width: 8),
            Text(meta!, style: QType.sub.copyWith(color: p.label2)),
          ],
          const SizedBox(width: 10),
          QIcon('chevRight', size: 15, color: p.chevron, strokeWidth: 2.3),
        ]),
      ),
    );
  }

  Widget _title() {
    final name = tool.name;
    final q = highlight ?? '';
    if (q.isEmpty) return Text(name, style: QType.body.copyWith(color: p.label, fontWeight: FontWeight.w500));
    final i = name.toLowerCase().indexOf(q.toLowerCase());
    if (i < 0) return Text(name, style: QType.body.copyWith(color: p.label, fontWeight: FontWeight.w500));
    return RichText(text: TextSpan(style: QType.body.copyWith(color: p.label, fontWeight: FontWeight.w500), children: [
      TextSpan(text: name.substring(0, i)),
      TextSpan(text: name.substring(i, i + q.length), style: TextStyle(color: p.accent)),
      TextSpan(text: name.substring(i + q.length)),
    ]));
  }
}

class RowDivider extends StatelessWidget {
  final QPalette p;
  const RowDivider(this.p, {Key? key}) : super(key: key);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 50),
    child: Divider(height: 0.5, thickness: 0.5, color: p.hairline),
  );
}

class QButton extends StatelessWidget {
  final String icon;
  final String text;
  final QPalette p;
  final bool solid;
  final double minWidth;
  final VoidCallback onTap;
  const QButton(this.icon, this.text, {Key? key, required this.p, this.solid = false, this.minWidth = 88, required this.onTap})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    return QGlassButton(icon, text, p: p, solid: solid, minWidth: minWidth, onTap: onTap);
  }
}

class ButtonRow extends StatelessWidget {
  final List<Widget> children;
  const ButtonRow({Key? key, required this.children}) : super(key: key);
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 22, 0, 26),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: children,
      ),
    );
  }
}

class FieldLabel extends StatelessWidget {
  final String icon;
  final String text;
  final QPalette p;
  final bool first;
  const FieldLabel(this.icon, this.text, {Key? key, required this.p, this.first = false}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        QMetrics.labelExtra, first ? 12 : 24, QMetrics.labelExtra, 12,
      ),
      child: Row(children: [
        QIcon(icon, size: 14, color: p.label3, strokeWidth: 2),
        const SizedBox(width: 7),
        Text(text, style: QType.subBold.copyWith(color: p.label2)),
      ]),
    );
  }
}

/// 输入框：聚焦时给出明确的边框与底色变化，让用户始终知道当前输入目标。
class FieldBox extends StatefulWidget {
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final String? hint;
  final QPalette p;
  final bool multiLine;
  final double minHeight;
  final TextStyle? textStyle;
  const FieldBox({Key? key, this.controller, this.onChanged, this.onSubmitted, this.hint, required this.p,
    this.multiLine = false, this.minHeight = 46, this.textStyle}) : super(key: key);

  @override
  State<FieldBox> createState() => _FieldBoxState();
}

class _FieldBoxState extends State<FieldBox> {
  final FocusNode _focus = FocusNode();
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (mounted && _focused != _focus.hasFocus) {
        setState(() => _focused = _focus.hasFocus);
      }
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    return AnimatedContainer(
      duration: QMotion.ms(140),
      constraints: BoxConstraints(minHeight: widget.minHeight),
      decoration: BoxDecoration(
        color: p.dark
            ? Colors.white.withOpacity(_focused ? 0.10 : 0.06)
            : Colors.white.withOpacity(_focused ? 0.96 : 0.76),
        borderRadius: BorderRadius.circular(QMetrics.radius),
        border: Border.all(
          color: _focused
              ? p.accentLine
              : (p.dark ? p.glassRimHi.withOpacity(0.18) : p.glassRimHi.withOpacity(0.9)),
          width: _focused ? 1.2 : 0.7),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: TextField(
        controller: widget.controller,
        focusNode: _focus,
        onChanged: widget.onChanged,
        onSubmitted: widget.onSubmitted,
        textInputAction: widget.onSubmitted != null ? TextInputAction.done : null,
        maxLines: widget.multiLine ? null : 1,
        keyboardType: widget.multiLine ? TextInputType.multiline : TextInputType.text,
        style: widget.textStyle ?? QType.mono.copyWith(color: p.label),
        cursorColor: p.accent,
        decoration: InputDecoration(
          isDense: true,
          contentPadding: EdgeInsets.zero,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          hintText: widget.hint,
          hintStyle: QType.sub.copyWith(color: p.label3, fontSize: 15, fontWeight: FontWeight.w400, letterSpacing: -0.32),
        ),
      ),
    );
  }
}

class ResultBar extends StatelessWidget {
  final String icon;
  final String title;
  final String status;
  final bool isError;
  final QPalette p;
  const ResultBar(this.icon, this.title, {Key? key, this.status = '', this.isError = false, required this.p}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(QMetrics.labelExtra, 4, QMetrics.labelExtra, 12),
      child: Row(children: [
        QIcon(icon, size: 14, color: isError ? p.destructive : p.label3, strokeWidth: 2),
        const SizedBox(width: 7),
        Flexible(child: Text(title, style: QType.subBold.copyWith(color: p.label2),
          maxLines: 1, overflow: TextOverflow.ellipsis)),
        const Spacer(),
        if (status.isNotEmpty) ...[
          const SizedBox(width: 10),
          Flexible(child: Text(status, textAlign: TextAlign.right, maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: QType.sub.copyWith(color: isError ? p.destructive : p.success))),
        ],
      ]),
    );
  }
}

class OutputBox extends StatelessWidget {
  final String text;
  final QPalette p;
  final double minHeight;
  final bool large;
  const OutputBox(this.text, {Key? key, required this.p, this.minHeight = 90, this.large = false}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      constraints: BoxConstraints(minHeight: minHeight),
      decoration: BoxDecoration(
        color: p.dark ? Colors.white.withOpacity(0.06) : Colors.white.withOpacity(0.76),
        borderRadius: BorderRadius.circular(QMetrics.radius),
        border: Border.all(
          color: p.dark ? p.glassRimHi.withOpacity(0.18) : p.glassRimHi.withOpacity(0.9), width: 0.7),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      // 超长结果限制高度并可滚动，避免把整个工具页撑到无法操作；短文本外观不变
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 250),
        child: SingleChildScrollView(
          child: SelectableText(
            text,
            style: large
                ? QType.mono.copyWith(color: p.label, fontSize: 18, letterSpacing: 0.72)
                : QType.monoSmall.copyWith(color: p.label),
          ),
        ),
      ),
    );
  }
}

class KVRow extends StatelessWidget {
  final String icon;
  final String title;
  final String value;
  final QPalette p;
  const KVRow(this.icon, this.title, this.value, {Key? key, required this.p}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.hairline, width: 0.5))),
      child: Row(children: [
        QIcon(icon, size: 16, color: p.label2, strokeWidth: 1.9),
        const SizedBox(width: 8),
        Flexible(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: QType.body.copyWith(color: p.label2))),
        const SizedBox(width: 8),
        const Spacer(),
        Flexible(child: Text(value, textAlign: TextAlign.right, maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: QType.body.copyWith(color: p.label, fontFamily: 'monospace', fontSize: 16))),
      ]),
    );
  }
}

class EmptyState extends StatelessWidget {
  final String icon;
  final String title;
  final String subtitle;
  final String? buttonText;
  final VoidCallback? onButton;
  final QPalette p;
  const EmptyState(this.icon, this.title, this.subtitle, {Key? key, this.buttonText, this.onButton, required this.p})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 40, 20, 44),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
        Container(
          width: 52, height: 52,
          decoration: BoxDecoration(color: p.field, borderRadius: BorderRadius.circular(15)),
          child: Center(child: QIcon(icon, size: 26, color: p.label2, strokeWidth: 1.6)),
        ),
        const SizedBox(height: 16),
        Text(title, textAlign: TextAlign.center,
          style: QType.headline.copyWith(color: p.label)),
        const SizedBox(height: 6),
        Text(subtitle, textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, height: 20 / 14, letterSpacing: -0.22).apply(color: p.label2)),
        if (buttonText != null && onButton != null) ...[
          const SizedBox(height: 20),
          QButton('arrowUpRight', buttonText!, minWidth: 152, p: p, onTap: onButton!),
        ],
      ]),
    );
  }
}

/// 紧凑小胶囊：用于常用搜索、书签等横向排列场景，一行可放多个。
class QChipButton extends StatelessWidget {
  final String icon;
  final String text;
  final QPalette p;
  final VoidCallback onTap;
  const QChipButton(this.icon, this.text, {Key? key, required this.p, required this.onTap})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    return QGlassButton(icon, text, p: p, compact: true, minWidth: 0, height: 34,
      iconSize: 14, iconGap: 6,
      textStyle: QType.sub.copyWith(color: p.label, fontSize: 12.5, fontWeight: FontWeight.w500),
      onTap: onTap);
  }
}

class SettingSwitchRow extends StatelessWidget {
  final String icon;
  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;
  final QPalette p;
  const SettingSwitchRow(this.icon, this.title, {Key? key, required this.value, required this.onChanged, required this.p})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    return QPressable(
      p: p,
      onTap: () => onChanged(!value),
      child: Container(
        height: 54,
        padding: const EdgeInsets.fromLTRB(16, 0, 14, 0),
        child: Row(children: [
          QIcon(icon, size: 20, color: p.label2, strokeWidth: 1.9),
          const SizedBox(width: 14),
          Expanded(child: Text(title, style: QType.body.copyWith(color: p.label))),
          SizedBox(
            width: 51, height: 31,
            child: AnimatedContainer(
              duration: QMotion.ms(200),
              decoration: BoxDecoration(
                color: value ? p.accentFill : p.field,
                borderRadius: BorderRadius.circular(999),
              ),
              child: AnimatedAlign(
                duration: QMotion.ms(200),
                alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  width: 27, height: 27,
                  margin: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(999),
                    boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 3, offset: Offset(0, 1))],
                  ),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

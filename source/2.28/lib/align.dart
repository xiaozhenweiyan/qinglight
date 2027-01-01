import 'package:flutter/material.dart';
import 'glass.dart';
import 'icons.dart';
import 'motion.dart';
import 'theme.dart';

/// 轻light 全局对齐接口。
///
/// 设计目标：新增页面 / 卡片 / 设置行时只要调用 [QAlign] 的方法或包一层
/// [QAlign.scope]，文字就自动严格居中，不需要逐处手动补 textAlign / Center。
///
/// 为什么需要 [QCenteredText]：在 Flutter 里 Column 给子节点的是松宽度约束，
/// 只写 `Text(..., textAlign: TextAlign.center)` 时 Text 会收缩到文字自身宽度，
/// 看起来依然是左对齐。这里用 LayoutBuilder 把有界宽度撑满再居中，
/// 保证「文字中心 == 容器中心」。
class QAlign {
  /// 页面级对齐作用域：为所有未显式指定 textAlign 的 Text 提供居中默认值。
  static Widget scope({required Widget child, TextAlign align = TextAlign.center}) {
    return DefaultTextStyle(
      textAlign: align,
      style: const TextStyle(),
      child: child,
    );
  }

  /// 强制居中的文本：无论父级是 Column、Row、Expanded 还是 Stack 都能真正居中。
  static Widget text(
    String data, {
    Key? key,
    TextStyle? style,
    int? maxLines,
    TextOverflow? overflow,
    TextHeightBehavior? textHeightBehavior,
  }) {
    return QCenteredText(
      data,
      key: key,
      style: style,
      maxLines: maxLines,
      overflow: overflow,
      textHeightBehavior: textHeightBehavior,
    );
  }

  /// 页面顶栏标题：左右槽位等宽，标题绝对落在屏幕中心轴。
  static Widget pageTitle(
    String title, {
    Key? key,
    required QPalette p,
    Widget? leading,
    Widget? trailing,
    double height = 44,
  }) {
    return SizedBox(
      key: key,
      height: height,
      child: Row(children: [
        SizedBox(width: 44, child: Center(child: leading)),
        Expanded(child: QCenteredText(title, style: QType.headline.copyWith(color: p.label))),
        SizedBox(width: 44, child: Center(child: trailing)),
      ]),
    );
  }

  /// 居中卡片：内容默认沿垂直中心轴排布。
  static Widget card({
    Key? key,
    required QPalette p,
    required Widget child,
    double radius = 14,
    double blur = 12,
    double opacity = 0.82,
    VoidCallback? onTap,
  }) {
    final surface = QGlassSurface(
      key: key, p: p, blur: blur, opacity: opacity,
      borderRadius: BorderRadius.circular(radius),
      child: child,
    );
    if (onTap == null) return surface;
    return QPressable(
      key: key, p: p, onTap: onTap,
      borderRadius: BorderRadius.circular(radius),
      child: surface,
    );
  }

  /// 居中设置行：左侧图标槽与右侧操作槽等宽，标题与副标题严格居中。
  static Widget row({
    Key? key,
    required QPalette p,
    required String icon,
    required String title,
    String? subtitle,
    Widget? trailing,
    bool chevron = false,
    bool destructive = false,
    Color? tone,
    double height = 62,
    VoidCallback? onTap,
  }) {
    final accent = tone ?? p.accent;
    final color = destructive ? p.destructive : accent;
    final content = Container(
      key: key,
      height: height,
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 0),
      child: Row(children: [
        SizedBox(width: 52, child: Center(
          child: Container(
            width: 32, height: 32,
            decoration: BoxDecoration(
              color: destructive
                  ? p.destructive.withOpacity(0.14)
                  : accent.withOpacity(p.dark ? 0.20 : 0.14),
              borderRadius: BorderRadius.circular(999)),
            child: Center(child: QIcon(icon, size: 17,
              color: tone != null && !destructive ? qToneIcon(p, color) : color,
              strokeWidth: 2.2)),
          ),
        )),
        Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          QCenteredText(title, style: QType.body.copyWith(
            color: destructive ? p.destructive : p.label)),
          if (subtitle != null && subtitle.isNotEmpty) ...[
            const SizedBox(height: 2),
            QCenteredText(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: QType.sub.copyWith(color: p.label2, fontSize: 11.5)),
          ],
        ])),
        SizedBox(width: 52, child: Align(
          alignment: Alignment.centerRight,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (trailing != null) trailing,
            if (chevron) QIcon('chevRight', size: 15, color: p.chevron, strokeWidth: 2),
          ]),
        )),
      ]),
    );
    if (onTap == null) return content;
    return QPressable(p: p, borderRadius: BorderRadius.circular(14), onTap: onTap, child: content);
  }

  /// 居中分段控件。
  static Widget segmented({
    Key? key,
    required QPalette p,
    required List<String> labels,
    required int selected,
    required ValueChanged<int> onSelect,
    double height = 42,
  }) {
    return QGlassSurface(
      key: key, p: p, blur: 12, opacity: 0.78,
      borderRadius: BorderRadius.circular(999),
      child: SizedBox(
        height: height,
        child: Row(children: [
          for (int i = 0; i < labels.length; i++)
            Expanded(child: QPressable(
              p: p, borderRadius: BorderRadius.circular(999),
              onTap: () => onSelect(i),
              child: Container(
                height: height - 8,
                margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                decoration: BoxDecoration(
                  color: selected == i ? p.accentWash : Colors.transparent,
                  borderRadius: BorderRadius.circular(999)),
                child: QCenteredText(labels[i], style: QType.body.copyWith(
                  color: selected == i ? p.accent : p.label2,
                  fontSize: 14, fontWeight: FontWeight.w500)),
              ),
            )),
        ]),
      ),
    );
  }
}

/// 真正居中的文本组件：撑满有界宽度并居中，绝不因 Column 松约束而偏左。
class QCenteredText extends StatelessWidget {
  final String data;
  final TextStyle? style;
  final int? maxLines;
  final TextOverflow? overflow;
  final TextHeightBehavior? textHeightBehavior;
  const QCenteredText(
    this.data, {
    Key? key,
    this.style,
    this.maxLines,
    this.overflow,
    this.textHeightBehavior,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final effective = style ?? DefaultTextStyle.of(context).style;
    return LayoutBuilder(builder: (context, con) {
      final text = Text(
        data,
        textAlign: TextAlign.center,
        style: effective,
        maxLines: maxLines,
        overflow: overflow,
        textHeightBehavior: textHeightBehavior,
      );
      // 水平 + 竖直同时严格居中：Center 保证即便放在固定高度容器或 Column 中，
      // 文本中心也落在容器几何中心，而不是贴顶。
      if (!con.hasBoundedWidth || con.maxWidth.isInfinite) return Center(child: text);
      return SizedBox(width: con.maxWidth, child: Center(child: text));
    });
  }
}

/// 居中开关：与 [QAlign.row] 搭配使用，动效遵循全局「减少动态效果」。
class QAlignSwitch extends StatelessWidget {
  final bool on;
  final VoidCallback onTap;
  final QPalette p;
  const QAlignSwitch(this.on, {Key? key, required this.onTap, required this.p}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 48, height: 30,
      child: AnimatedContainer(
        duration: QMotion.ms(180),
        decoration: BoxDecoration(
          color: on ? p.accentFill : (p.dark ? const Color(0xFF3A4757) : const Color(0xFFD5DAE0)),
          borderRadius: BorderRadius.circular(999)),
        child: AnimatedAlign(
          duration: QMotion.ms(180),
          alignment: on ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: 26, height: 26, margin: const EdgeInsets.all(2),
            decoration: const BoxDecoration(
              color: Colors.white, shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: Color(0x22000000), blurRadius: 3, offset: Offset(0, 1))],
            ),
          ),
        ),
      ),
    );
  }
}

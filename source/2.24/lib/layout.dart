import 'package:flutter/material.dart';
import 'glass.dart';
import 'icons.dart';
import 'registry.dart';
import 'theme.dart';
import 'widgets.dart';

/// 工具排列样式：默认是网格，可切换胶囊 / 双列。
const String layoutGrid = 'grid';
const String layoutCapsule = 'capsule';
const String layoutTwoCol = 'twocol';

String layoutLabel(String mode) {
  switch (mode) {
    case layoutCapsule: return '胶囊';
    case layoutTwoCol: return '双列';
    default: return '网格';
  }
}

/// 按分类给工具格沉稳的色彩填充，取自夜空晚霞的深调色系。
/// 深色外观下底托混入暗底并加深，保证图标在亮云区域也清晰可辨；
/// 只做纯色底托与图标着色，不用渐变、发光或高光。
Color qGroupTint(String group) {
  const palette = <String, int>{
    '日常': 0xFFC97A2E, // 深琥珀
    '文本': 0xFF4E8CB8, // 深雾蓝
    '编码': 0xFF8F66C2, // 深暮紫
    '时间': 0xFFC99A2E, // 深暖金
    '计算': 0xFF3E9B80, // 深松青
    '设计': 0xFFC85E4B, // 深赭珊瑚
    '效率': 0xFFB5892A, // 深麦金
  };
  return Color(palette[group] ?? 0xFFC97A2E);
}

/// 分类底托：深色外观用暗底混入分类色，压住亮云背景；浅色外观用加深的低饱和淡色。
Color qGroupFill(QPalette p, String group) {
  final tint = qGroupTint(group);
  return p.dark
      ? Color.lerp(const Color(0xFF0E1018), tint, 0.38)!.withOpacity(0.82)
      : tint.withOpacity(0.22);
}

/// 分类图标色：深色外观略提亮保证在深底托上清晰，浅色外观向黑加深。
Color qGroupIcon(QPalette p, String group) {
  final tint = qGroupTint(group);
  return p.dark
      ? Color.lerp(tint, Colors.white, 0.18)!
      : Color.lerp(tint, Colors.black, 0.34)!;
}

/// 分类描边色。
Color qGroupBorder(QPalette p, String group) =>
    qGroupTint(group).withOpacity(p.dark ? 0.62 : 0.44);

/// 全宽胶囊按钮：图标 + 文字居中，玻璃轮廓与流动光边严格对齐外框。
class CapsuleButton extends StatelessWidget {
  final String icon;
  final String text;
  final QPalette p;
  final VoidCallback onTap;
  const CapsuleButton(this.icon, this.text, {Key? key, required this.p, required this.onTap}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: QGlassButton(icon, text, p: p, minWidth: 0, height: 52,
        textStyle: QType.body.copyWith(color: p.label), onTap: onTap),
    );
  }
}

/// 按当前样式渲染工具目录：完全由 ToolRegistry 驱动，
/// 新增工具只需注册，三种布局与分组都会自动包含，无需任何适配。
class ToolCatalog extends StatelessWidget {
  final ToolRegistry registry;
  final String mode;
  final QPalette p;
  final ValueChanged<QToolSpec> onTap;
  /// 分类「更多 >」回调：为空时不显示更多入口。
  final ValueChanged<String>? onMore;
  /// 预留：用户自定义顺序 id 列表；未列出的工具自动向后排列。
  final List<String>? customOrder;
  const ToolCatalog({
    Key? key, required this.registry, required this.mode, required this.p,
    required this.onTap, this.onMore, this.customOrder,
  }) : super(key: key);

  List<QToolSpec> get tools => registry.ordered(customOrder);

  @override
  Widget build(BuildContext context) {
    if (mode == layoutCapsule) return _capsuleList();
    if (mode == layoutTwoCol) return _twoColGrid();
    return _iconGrid();
  }

  /// 设计稿分类标题：金色四宫格 + 白色分类名 + 灰色数量 + 右侧「更多 >」
  Widget _groupHead(String name, int count) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 4),
      child: Row(children: [
        QIcon(_groupIcon(name), size: 15, color: p.accent, strokeWidth: 2),
        const SizedBox(width: 7),
        Text(name, textAlign: TextAlign.left, style: QType.headline.copyWith(
          color: p.dark ? const Color(0xFFF2F2F5) : p.label,
          fontSize: 14, fontWeight: FontWeight.w600)),
        const SizedBox(width: 5),
        Text('$count', style: QType.sub.copyWith(color: p.label3, fontSize: 12)),
        const Spacer(),
        if (onMore != null)
          QPressable(
            p: p, borderRadius: BorderRadius.circular(8),
            onTap: () => onMore!(name),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text('更多', style: QType.sub.copyWith(color: p.label2, fontSize: 12.5)),
              const SizedBox(width: 2),
              QIcon('chevRight', size: 13, color: p.label2, strokeWidth: 2),
            ]),
          ),
      ]),
    );
  }

  static String _groupIcon(String name) {
    switch (name) {
      case '日常': return 'squares';
      case '文本': return 'textAlign';
      case '编码': return 'lock';
      case '时间': return 'clock';
      case '计算': return 'calc';
      case '设计': return 'drop';
      case '效率': return 'bolt';
      default: return 'squares';
    }
  }

  /// 按分类分组渲染；分组标题由注册表动态推导，新增分类自动出现。
  /// 设计稿为通透排版：不再套玻璃卡片，以细分隔线与左侧金色竖线建立层级。
  Widget _grouped(Widget Function(List<QToolSpec> group) body, {double bottom = 12}) {
    final items = <Widget>[];
    var first = true;
    for (final g in registry.groups) {
      final group = tools.where((t) => t.group == g).toList();
      if (group.isEmpty) continue;
      if (!first) {
        items.add(Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Divider(height: 0.5, thickness: 0.5, color: p.hairline),
        ));
      }
      first = false;
      items.add(_groupHead(g, group.length));
      items.add(Padding(
        padding: EdgeInsets.fromLTRB(4, 0, 0, bottom),
        child: Stack(children: [
          Positioned(
            left: 0, top: 2, bottom: 2,
            child: Container(width: 1, color: p.accent.withOpacity(0.5)),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 16),
            child: body(group),
          ),
        ]),
      ));
    }
    return Column(children: items);
  }

  /// 网格（默认）：按分类分组，每组 4 列圆形图标 + 名称。
  Widget _iconGrid() {
    return _grouped((group) => LayoutBuilder(builder: (context, con) {
      final cell = con.maxWidth / 4;
      return Wrap(
        children: group.map((t) => SizedBox(
          width: cell, height: 96,
          child: _GridTile(tool: t, p: p, onTap: () => onTap(t)),
        )).toList(),
      );
    }));
  }

  /// 胶囊：按注册中心动态推导的分组排布全宽圆润按钮。
  Widget _capsuleList() {
    final items = <Widget>[];
    final ordered = tools;
    bool first = true;
    for (final g in registry.groups) {
      final group = ordered.where((t) => t.group == g).toList();
      if (group.isEmpty) continue;
      if (!first) items.add(const SizedBox(height: 18));
      first = false;
      items.add(Subhead(g, group.length, p: p));
      items.add(Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        child: Column(children: [
          for (int i = 0; i < group.length; i++) ...[
            if (i > 0) const SizedBox(height: 10),
            CapsuleButton(group[i].icon, group[i].name, p: p, onTap: () => onTap(group[i])),
          ],
        ]),
      ));
    }
    return Column(children: items);
  }

  /// 双列：按分类分组，每行两项卡片，图标、名称与说明都清晰可见。
  Widget _twoColGrid() {
    return _grouped((group) => LayoutBuilder(builder: (context, con) {
      final gap = 10.0;
      final cell = (con.maxWidth - gap) / 2;
      return Wrap(
        spacing: gap, runSpacing: gap,
        children: group.map((t) => SizedBox(
          width: cell, height: 88,
          child: _TwoColTile(tool: t, p: p, onTap: () => onTap(t)),
        )).toList(),
      );
    }));
  }
}

class _GridTile extends StatelessWidget {
  final QToolSpec tool;
  final QPalette p;
  final VoidCallback onTap;
  const _GridTile({Key? key, required this.tool, required this.p, required this.onTap}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final iconColor = qGroupIcon(p, tool.group);
    return QPressable(
      p: p, borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: SizedBox(
        height: 74,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(
            width: 40, height: 40,
            decoration: BoxDecoration(
              color: qGroupFill(p, tool.group),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: qGroupBorder(p, tool.group), width: 0.8),
            ),
            child: Center(child: QIcon(tool.icon, size: 20,
              color: iconColor, strokeWidth: 2.0)),
          ),
          const SizedBox(height: 8),
          Text(tool.name, style: QType.sub.copyWith(
            color: p.dark ? const Color(0xFFECECEF) : p.label,
            fontSize: 11.5, fontWeight: FontWeight.w400),
            maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center),
        ]),
      ),
    );
  }
}

class _TwoColTile extends StatelessWidget {
  final QToolSpec tool;
  final QPalette p;
  final VoidCallback onTap;
  const _TwoColTile({Key? key, required this.tool, required this.p, required this.onTap}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return QPressable(
      p: p, borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
        decoration: BoxDecoration(
          color: p.dark ? Colors.white.withOpacity(0.065) : Colors.white.withOpacity(0.72),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: p.dark ? p.glassRimHi.withOpacity(0.12) : p.glassRimHi.withOpacity(0.85),
            width: 0.6),
        ),
        child: Row(children: [
          Container(
            width: 34, height: 34,
            decoration: BoxDecoration(
              color: qGroupFill(p, tool.group),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: qGroupBorder(p, tool.group), width: 0.7)),
            child: Center(child: QIcon(tool.icon, size: 18,
              color: qGroupIcon(p, tool.group), strokeWidth: 2.0)),
          ),
          const SizedBox(width: 10),
          Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tool.name, style: QType.subBold.copyWith(color: p.label),
              maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 3),
            Text(tool.hint, style: QType.sub.copyWith(color: p.label2, fontSize: 11.5),
              maxLines: 1, overflow: TextOverflow.ellipsis),
          ])),
        ]),
      ),
    );
  }
}

/// 排列样式选择弹层：网格（默认）/ 胶囊 / 双列。
class LayoutPickerSheet extends StatelessWidget {
  final String current;
  final QPalette p;
  final ValueChanged<String> onPick;
  final VoidCallback onDone;
  const LayoutPickerSheet({Key? key, required this.current, required this.p,
    required this.onPick, required this.onDone}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final options = [
      ['grid', '网格', '推荐', '图标整齐排列，一页容纳更多'],
      ['capsule', '胶囊', '经典', '轻巧圆润的大按钮'],
      ['twocol', '双列', '', '每行两项，说明更完整'],
    ];
    return Container(
      color: const Color(0x66000000),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onDone,
        child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          // 内层吃掉点击，避免点弹层自身时触发外部关闭
          child: GestureDetector(
            onTap: () {},
            child: QGlassSurface(
              p: p, blur: 26, opacity: p.dark ? 0.94 : 0.96,
              borderRadius: BorderRadius.circular(22),
              child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text('工具排列', style: QType.headline.copyWith(
                    color: p.label, fontSize: 24, height: 30 / 24, fontWeight: FontWeight.w600))),
                  QPressable(p: p, borderRadius: BorderRadius.circular(999),
                    onTap: onDone,
                    child: Padding(padding: const EdgeInsets.all(6),
                      child: QIcon('xmark', size: 22, color: p.label2, strokeWidth: 2))),
                ]),
                const SizedBox(height: 6),
                Text('设置「全部工具」的排列方式', style: QType.body.copyWith(color: p.label2)),
                const SizedBox(height: 22),
                for (int i = 0; i < options.length; i++) ...[
                  if (i > 0) const SizedBox(height: 12),
                  _OptionCard(
                    mode: options[i][0], title: options[i][1], tag: options[i][2],
                    desc: options[i][3], selected: current == options[i][0],
                    p: p, onTap: () => onPick(options[i][0]),
                  ),
                ],
                const SizedBox(height: 22),
                SizedBox(width: double.infinity,
                  child: QGlassButton('checkmark', '完成', p: p, solid: true,
                    minWidth: 0, height: 50, onTap: onDone)),
              ]),
            ),
          ),
          ),
        ),
        ),
      ),
    );
  }
}

class _OptionCard extends StatelessWidget {
  final String mode, title, tag, desc;
  final bool selected;
  final QPalette p;
  final VoidCallback onTap;
  const _OptionCard({Key? key, required this.mode, required this.title, required this.tag,
    required this.desc, required this.selected, required this.p, required this.onTap}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return QPressable(
      p: p, borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
        decoration: BoxDecoration(
          color: selected ? p.accentWash : (p.dark ? Colors.white.withOpacity(0.07) : Colors.black.withOpacity(0.035)),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? p.accentLine : (p.dark ? p.glassRimHi.withOpacity(0.12) : p.glassRimHi.withOpacity(0.8)),
            width: selected ? 1.4 : 0.7),
        ),
        child: Row(children: [
          _ModeGlyph(mode: mode, color: selected ? p.accent : p.label2),
          const SizedBox(width: 16),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(title, style: QType.headline.copyWith(color: selected ? p.accent : p.label,
                fontWeight: FontWeight.w600)),
              if (tag.isNotEmpty) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: p.dark ? p.accentWash : p.accentWash,
                    borderRadius: BorderRadius.circular(5)),
                  child: Text(tag, style: QType.sub.copyWith(color: p.accent, fontSize: 11)),
                ),
              ],
            ]),
            const SizedBox(height: 4),
            Text(desc, style: QType.sub.copyWith(color: p.label2)),
          ])),
          const SizedBox(width: 8),
          Container(
            width: 24, height: 24,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: selected ? p.accentLine : p.label2, width: selected ? 2 : 1.5)),
            child: Center(child: selected
                ? Container(width: 12, height: 12,
                    decoration: BoxDecoration(color: p.accentLine, borderRadius: BorderRadius.circular(999)))
                : null),
          ),
        ]),
      ),
    );
  }
}

/// 三种排列方式的示意小图
class _ModeGlyph extends StatelessWidget {
  final String mode;
  final Color color;
  const _ModeGlyph({Key? key, required this.mode, required this.color}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (mode == layoutCapsule) {
      return SizedBox(width: 46, height: 38, child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          _pill(46, 10), _pill(34, 10), _pill(40, 10),
        ]));
    }
    if (mode == layoutTwoCol) {
      return SizedBox(width: 46, height: 38, child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Row(children: [_box(20, 11), const SizedBox(width: 6), _box(20, 11)]),
          Row(children: [_box(20, 11), const SizedBox(width: 6), _box(20, 11)]),
          Row(children: [_box(20, 11), const SizedBox(width: 6), _box(20, 11)]),
        ]));
    }
    return SizedBox(width: 46, height: 38, child: Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [_dot(), _dot(), _dot(), _dot()]),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [_dot(), _dot(), _dot(), _dot()]),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [_dot(), _dot(), _dot(), _dot()]),
      ]));
  }

  Widget _pill(double w, double h) => Container(width: w, height: h,
    decoration: BoxDecoration(border: Border.all(color: color, width: 1.4), borderRadius: BorderRadius.circular(999)));
  Widget _box(double w, double h) => Container(width: w, height: h,
    decoration: BoxDecoration(border: Border.all(color: color, width: 1.4), borderRadius: BorderRadius.circular(3)));
  Widget _dot() => Container(width: 7, height: 7,
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(999)));
}

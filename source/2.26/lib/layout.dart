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

/// 胶囊模式的整行工具按钮：分类淡色填充 + 图标底托 + 名称与说明，
/// 与网格、双列使用同一套分类色，不再是一排空白玻璃长条。
class CapsuleButton extends StatelessWidget {
  final String icon;
  final String text;
  final QPalette p;
  final VoidCallback onTap;
  final String? group;
  final String? hint;
  const CapsuleButton(this.icon, this.text, {Key? key, required this.p, required this.onTap,
    this.group, this.hint}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final g = group ?? '日常';
    final fill = qGroupFill(p, g);
    final border = qGroupBorder(p, g);
    final iconColor = qGroupIcon(p, g);
    return QPressable(
      p: p, borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        height: 58,
        padding: const EdgeInsets.fromLTRB(11, 8, 12, 8),
        decoration: BoxDecoration(
          color: fill.withOpacity(p.dark ? 0.66 : 0.62),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: border, width: 0.8),
        ),
        child: Row(children: [
          Container(
            width: 36, height: 36,
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: border, width: 0.7),
            ),
            child: Center(child: QIcon(icon, size: 19, color: iconColor, strokeWidth: 2.2)),
          ),
          const SizedBox(width: 11),
          Expanded(child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(text, style: QType.subBold.copyWith(
                color: p.dark ? const Color(0xFFF2F2F5) : p.label, fontSize: 14),
                maxLines: 1, overflow: TextOverflow.ellipsis),
              if (hint != null && hint!.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(hint!, style: QType.sub.copyWith(color: p.label2, fontSize: 11.5),
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ],
          )),
          const SizedBox(width: 6),
          QIcon('chevRight', size: 14, color: iconColor, strokeWidth: 2.2),
        ]),
      ),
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

  /// 分类标题：分类色图标底托 + 分类名 + 数量 + 右侧「更多 >」。
  /// 每个分类用自己的色，不再全页一律金色。
  Widget _groupHead(String name, int count) {
    final tint = qGroupTint(name);
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 4),
      child: Row(children: [
        Container(
          width: 24, height: 24,
          decoration: BoxDecoration(
            color: qGroupFill(p, name),
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: qGroupBorder(p, name), width: 0.6)),
          child: Center(child: QIcon(_groupIcon(name), size: 14,
            color: qGroupIcon(p, name), strokeWidth: 2.2)),
        ),
        const SizedBox(width: 8),
        Text(name, textAlign: TextAlign.left, style: QType.headline.copyWith(
          color: p.dark ? const Color(0xFFF2F2F5) : p.label,
          fontSize: 14, fontWeight: FontWeight.w600)),
        const SizedBox(width: 5),
        Text('$count', style: QType.sub.copyWith(color: tint.withOpacity(0.9), fontSize: 12)),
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
  /// 分类色竖线 + 细分隔线建立层级，不用玻璃大卡片。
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
            child: Container(width: 2, color: qGroupTint(g).withOpacity(0.75)),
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

  /// 胶囊：与网格、双列共用分组标题，每行是一个有分类色填充的圆润大按钮。
  Widget _capsuleList() {
    return _grouped((group) => Column(children: [
      for (int i = 0; i < group.length; i++) ...[
        if (i > 0) const SizedBox(height: 8),
        CapsuleButton(group[i].icon, group[i].name, p: p,
          group: group[i].group, hint: group[i].hint,
          onTap: () => onTap(group[i])),
      ],
    ]), bottom: 14);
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
    final fill = qGroupFill(p, tool.group);
    final border = qGroupBorder(p, tool.group);
    final iconColor = qGroupIcon(p, tool.group);
    return QPressable(
      p: p, borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        height: 74,
        margin: const EdgeInsets.symmetric(horizontal: 2),
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 5),
        decoration: BoxDecoration(
          color: fill.withOpacity(p.dark ? 0.44 : 0.42),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: border.withOpacity(0.62), width: 0.6),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Container(
            width: 38, height: 38,
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: border, width: 0.7),
            ),
            child: Center(child: QIcon(tool.icon, size: 19,
              color: iconColor, strokeWidth: 2.2)),
          ),
          const SizedBox(height: 6),
          Text(tool.name, style: QType.sub.copyWith(
            color: p.dark ? const Color(0xFFF0F0F3) : p.label,
            fontSize: 11.5, fontWeight: FontWeight.w500),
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
    final fill = qGroupFill(p, tool.group);
    final border = qGroupBorder(p, tool.group);
    return QPressable(
      p: p, borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
        decoration: BoxDecoration(
          color: fill.withOpacity(p.dark ? 0.60 : 0.55),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: border, width: 0.7),
        ),
        child: Row(children: [
          Container(
            width: 36, height: 36,
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: border, width: 0.7)),
            child: Center(child: QIcon(tool.icon, size: 19,
              color: qGroupIcon(p, tool.group), strokeWidth: 2.2)),
          ),
          const SizedBox(width: 9),
          Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tool.name, style: QType.subBold.copyWith(
              color: p.dark ? const Color(0xFFF0F0F3) : p.label),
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
      ['grid', '网格', '一屏看更多，图标整齐好找'],
      ['capsule', '胶囊', '整行大按钮，点起来更顺手'],
      ['twocol', '双列', '带功能说明，不用猜'],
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
                Text('换一种排法，工具还是那些', style: QType.body.copyWith(color: p.label2)),
                const SizedBox(height: 18),
                for (int i = 0; i < options.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  _OptionCard(
                    mode: options[i][0], title: options[i][1],
                    desc: options[i][2], selected: current == options[i][0],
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

/// 三种模式各自的代表色：与工具目录的分类色系一致，选中态也有区别。
Color _modeTint(String mode) {
  if (mode == layoutCapsule) return qGroupTint('文本');
  if (mode == layoutTwoCol) return qGroupTint('计算');
  return qGroupTint('日常');
}

class _OptionCard extends StatelessWidget {
  final String mode, title, desc;
  final bool selected;
  final QPalette p;
  final VoidCallback onTap;
  const _OptionCard({Key? key, required this.mode, required this.title,
    required this.desc, required this.selected, required this.p, required this.onTap}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final tint = _modeTint(mode);
    final bg = selected
        ? Color.lerp(p.dark ? const Color(0xFF121620) : Colors.white, tint, p.dark ? 0.28 : 0.16)!
        : (p.dark ? const Color(0xFF1B1F2A) : const Color(0xFFF2F4F7));
    return QPressable(
      p: p, borderRadius: BorderRadius.circular(15),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 11, 14, 11),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: selected ? tint.withOpacity(0.85) : p.hairline,
            width: selected ? 1.4 : 0.7),
        ),
        child: Row(children: [
          _ModePreview(mode: mode, p: p),
          const SizedBox(width: 13),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(title, style: QType.headline.copyWith(
                color: selected ? tint : p.label, fontSize: 15, fontWeight: FontWeight.w600)),
              if (selected) ...[
                const SizedBox(width: 7),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: tint.withOpacity(p.dark ? 0.28 : 0.18),
                    borderRadius: BorderRadius.circular(5)),
                  child: Text('当前', style: QType.sub.copyWith(
                    color: p.dark ? tint : Color.lerp(tint, Colors.black, 0.28), fontSize: 10.5)),
                ),
              ],
            ]),
            const SizedBox(height: 3),
            Text(desc, style: QType.sub.copyWith(color: p.label2, fontSize: 12)),
          ])),
          const SizedBox(width: 6),
          Container(
            width: 22, height: 22,
            decoration: BoxDecoration(
              color: selected ? tint : Colors.transparent,
              shape: BoxShape.circle,
              border: Border.all(color: selected ? tint : p.label3, width: selected ? 1 : 1.3)),
            child: selected
                ? Center(child: QIcon('checkmark', size: 13, color: Colors.white, strokeWidth: 2.6))
                : null),
        ]),
      ),
    );
  }
}

/// 三种排列方式的真实微缩预览：用实际的分类色块与图标画出「切换后长什么样」，
/// 替代空心几何线框，避免一眼 AI 味的占位示意。
class _ModePreview extends StatelessWidget {
  final String mode;
  final QPalette p;
  const _ModePreview({Key? key, required this.mode, required this.p}) : super(key: key);

  static const List<String> _groups = ['日常', '文本', '编码', '时间'];
  static const List<String> _icons = ['bolt', 'textAlign', 'braces', 'clock'];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 76, height: 56,
      padding: const EdgeInsets.fromLTRB(5, 5, 5, 5),
      decoration: BoxDecoration(
        color: p.dark ? Colors.black.withOpacity(0.30) : Colors.white.withOpacity(0.72),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.hairline, width: 0.5),
      ),
      child: mode == layoutCapsule
          ? _capsulePreview()
          : (mode == layoutTwoCol ? _twoColPreview() : _gridPreview()),
    );
  }

  Widget _miniIcon(String group, String icon, {double box = 13, double size = 9}) => Container(
    width: box, height: box,
    decoration: BoxDecoration(
      color: qGroupFill(p, group),
      borderRadius: BorderRadius.circular(box / 3),
      border: Border.all(color: qGroupBorder(p, group), width: 0.5),
    ),
    child: Center(child: QIcon(icon, size: size,
      color: qGroupIcon(p, group), strokeWidth: 2.0)),
  );

  Widget _textBar(String group, double width, {double height = 2.2}) => Container(
    width: width, height: height,
    decoration: BoxDecoration(
      color: qGroupTint(group).withOpacity(p.dark ? 0.72 : 0.55),
      borderRadius: BorderRadius.circular(2)),
  );

  /// 网格：4 列 × 2 行分类色图标块 + 名称条
  Widget _gridPreview() => Column(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      for (int row = 0; row < 2; row++)
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          for (int col = 0; col < 4; col++) ...[
            Column(mainAxisSize: MainAxisSize.min, children: [
              _miniIcon(_groups[col], _icons[col]),
              const SizedBox(height: 2),
              _textBar(_groups[col], 9),
            ]),
          ],
        ]),
    ],
  );

  /// 胶囊：两条整行分类色按钮，带图标底托与文字条
  Widget _capsulePreview() => Column(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      for (int row = 0; row < 2; row++) ...[
        Container(
          height: 19,
          padding: const EdgeInsets.fromLTRB(3, 2, 4, 2),
          decoration: BoxDecoration(
            color: qGroupFill(p, _groups[row]).withOpacity(0.72),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: qGroupBorder(p, _groups[row]), width: 0.5)),
          child: Row(children: [
            _miniIcon(_groups[row], _icons[row], box: 13, size: 9),
            const SizedBox(width: 4),
            _textBar(_groups[row], 22, height: 2.8),
          ]),
        ),
      ],
    ],
  );

  /// 双列：2 × 2 带分类色图标与双行文字条的卡片
  Widget _twoColPreview() => Column(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      for (int row = 0; row < 2; row++) ...[
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          for (int col = 0; col < 2; col++) ...[
            _twoColCell(_groups[row * 2 + col], _icons[row * 2 + col]),
          ],
        ]),
      ],
    ],
  );

  Widget _twoColCell(String group, String icon) => Container(
    width: 30, height: 19,
    padding: const EdgeInsets.fromLTRB(2, 2, 2, 2),
    decoration: BoxDecoration(
      color: qGroupFill(p, group).withOpacity(0.72),
      borderRadius: BorderRadius.circular(4),
      border: Border.all(color: qGroupBorder(p, group), width: 0.5)),
    child: Row(children: [
      _miniIcon(group, icon, box: 12, size: 8),
      const SizedBox(width: 3),
      Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
        _textBar(group, 9, height: 2),
        const SizedBox(height: 2),
        _textBar(group, 6, height: 1.6),
      ]),
    ]),
  );
}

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

/// 网格对齐方式：默认统一居中，可设置为左对齐或右对齐。
const String gridAlignCenter = 'center';
const String gridAlignLeft = 'left';
const String gridAlignRight = 'right';

String layoutLabel(String mode) {
  switch (mode) {
    case layoutCapsule: return '胶囊';
    case layoutTwoCol: return '双列';
    default: return '网格';
  }
}

String gridAlignLabel(String align) {
  switch (align) {
    case gridAlignLeft: return '左对齐';
    case gridAlignRight: return '右对齐';
    default: return '居中';
  }
}

/// 把布局名与网格对齐拼成设置页副标题，例如「网格 · 居中」。
String layoutSummary(String mode, String align) =>
    mode == layoutGrid ? '${layoutLabel(mode)} · ${gridAlignLabel(align)}' : layoutLabel(mode);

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

/// 分类描边色（仅用于历史预览与对比度测试，工具按钮不再全周描边）。
Color qGroupBorder(QPalette p, String group) =>
    qGroupTint(group).withOpacity(p.dark ? 0.62 : 0.44);

/// 图标底托：饱和分类色实心块，不描边，让图标根部有承托而不套双层框。
Color qGroupBadge(QPalette p, String group) => p.dark
    ? Color.lerp(const Color(0xFF10121B), qGroupTint(group), 0.52)!.withOpacity(0.88)
    : qGroupTint(group).withOpacity(0.34);

/// 按钮柔色底托：低饱和色块，边界靠色差而非一圈细线，背景图自然透出。
Color qGroupPlate(QPalette p, String group, {double strength = 1.0}) =>
    qGroupTint(group).withOpacity((p.dark ? 0.20 : 0.13) * strength);

/// 轻微不对称的柔边圆角：打破全圆角矩形那种机器生成的规整边缘。
BorderRadius qSoftRadius(double r) => BorderRadius.only(
  topLeft: Radius.circular(r),
  topRight: Radius.circular(r * 0.72),
  bottomLeft: Radius.circular(r * 0.72),
  bottomRight: Radius.circular(r),
);

/// 胶囊模式的整行工具按钮：分类淡色填充 + 图标底托 + 名称与说明，
/// 与网格、双列使用同一套分类色，不再是一排空白玻璃长条。
class CapsuleButton extends StatelessWidget {
  final String icon;
  final String text;
  final QPalette p;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final String? group;
  final String? hint;
  const CapsuleButton(this.icon, this.text, {Key? key, required this.p, required this.onTap,
    this.group, this.hint, this.onLongPress}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final g = group ?? '日常';
    final plate = qSoftRadius(16);
    final iconColor = qGroupIcon(p, g);
    return QPressable(
      p: p, borderRadius: plate,
      onTap: onTap, onLongPress: onLongPress,
      child: Container(
        height: 58,
        padding: const EdgeInsets.fromLTRB(11, 8, 12, 8),
        decoration: BoxDecoration(
          color: qGroupPlate(p, g, strength: 1.12),
          borderRadius: plate,
        ),
        child: Row(children: [
          Container(
            width: 36, height: 36,
            decoration: BoxDecoration(
              color: qGroupBadge(p, g),
              borderRadius: qSoftRadius(11),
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
/// 2.31.11：
///   - 网格默认统一居中，并支持居中 / 左对齐 / 右对齐设置；
///   - 长按任一工具即可在该分类内拖动调整顺序；
///   - 支持只渲染指定分类（供「更多」按当前排列方式展示）与快捷目录滚动锚点。
class ToolCatalog extends StatefulWidget {
  final ToolRegistry registry;
  final String mode;
  /// 网格对齐方式：居中（默认）/ 左对齐 / 右对齐。
  final String align;
  final QPalette p;
  final ValueChanged<QToolSpec> onTap;
  /// 分类「更多 >」回调：为空时不显示更多入口。
  final ValueChanged<String>? onMore;
  /// 用户自定义顺序 id 列表；未列出的工具自动向后排列。
  final List<String>? customOrder;
  /// 目录外层已有的左边距，用于把分类色条推到屏幕最左缘，而不是贴着按钮。
  final double edgeInset;
  /// 只渲染这些分类；为空时渲染注册表中的全部分类。
  final List<String>? onlyGroups;
  /// 分类滚动锚点：快捷目录点击后据此平滑定位到对应分组。
  final Map<String, GlobalKey>? groupKeys;
  /// 分类内长按拖动完成后的回调：给出新的全局工具顺序与发生变化的分类。
  final void Function(List<String> order, String group)? onReorder;
  const ToolCatalog({
    Key? key, required this.registry, required this.mode, required this.p,
    required this.onTap, this.align = gridAlignCenter, this.onMore,
    this.customOrder, this.edgeInset = 0, this.onlyGroups,
    this.groupKeys, this.onReorder,
  }) : super(key: key);

  @override
  State<ToolCatalog> createState() => _ToolCatalogState();
}

class _ToolCatalogState extends State<ToolCatalog> {
  QPalette get p => widget.p;
  String get mode => widget.mode;
  String get align => mode == layoutGrid ? widget.align : gridAlignCenter;

  /// 长按拖动中的分类、工具与临时预览顺序。
  String? _dragGroup;
  String? _dragId;
  List<QToolSpec>? _preview;
  /// 拖动中手指相对本目录的坐标，驱动浮起卡片严格跟手移动。
  Offset? _fingerLocal;

  List<QToolSpec> get tools => widget.registry.ordered(widget.customOrder);

  List<String> get groups {
    final only = widget.onlyGroups;
    return widget.registry.groups.where((g) => only == null || only.contains(g)).toList();
  }

  List<QToolSpec> _groupItems(String group) {
    if (_dragGroup == group && _preview != null) return _preview!;
    return tools.where((t) => t.group == group).toList();
  }

  @override
  Widget build(BuildContext context) {
    final content = mode == layoutCapsule
        ? _capsuleList()
        : (mode == layoutTwoCol ? _twoColGrid() : _iconGrid());
    final floating = _floatingTile(context);
    if (floating == null) return content;
    return Stack(children: [content, floating]);
  }

  /// 分类标题：分类色图标底托 + 分类名 + 数量 +「更多 >」。
  /// 对齐方式跟随网格设置：默认居中时左右槽位等宽，标题与下方网格严格同轴。
  Widget _groupHead(String name, int count) {
    final tint = qGroupTint(name);
    final head = Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: 24, height: 24,
        decoration: BoxDecoration(
          color: qGroupBadge(p, name),
          borderRadius: qSoftRadius(8)),
        child: Center(child: QIcon(_groupIcon(name), size: 14,
          color: qGroupIcon(p, name), strokeWidth: 2.2)),
      ),
      const SizedBox(width: 8),
      Text(name, textAlign: align == gridAlignCenter
          ? TextAlign.center
          : (align == gridAlignRight ? TextAlign.right : TextAlign.left),
        style: QType.headline.copyWith(
          color: p.dark ? const Color(0xFFF2F2F5) : p.label,
          fontSize: 14, fontWeight: FontWeight.w600)),
      const SizedBox(width: 5),
      Text('$count', style: QType.sub.copyWith(color: tint.withOpacity(0.9), fontSize: 12)),
    ]);
    final more = onMoreWidget(name);
    Widget body;
    if (align == gridAlignCenter) {
      body = Row(children: [
        // 左右等宽占位，标题与下方网格严格同轴居中，「更多」贴右缘
        const SizedBox(width: 54),
        Expanded(child: Center(child: head)),
        SizedBox(width: 54, child: Align(alignment: Alignment.centerRight, child: more)),
      ]);
    } else if (align == gridAlignRight) {
      body = Row(children: [
        if (more != null) ...[more, const SizedBox(width: 8)],
        const Spacer(),
        head,
      ]);
    } else {
      body = Row(children: [
        head,
        const Spacer(),
        if (more != null) more,
      ]);
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 0, 4),
      child: body,
    );
  }

  Widget? onMoreWidget(String name) {
    final cb = widget.onMore;
    if (cb == null) return null;
    return QPressable(
      p: p, borderRadius: BorderRadius.circular(8),
      onTap: () => cb(name),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Text('更多', style: QType.sub.copyWith(color: p.label2, fontSize: 12.5)),
        const SizedBox(width: 2),
        QIcon('chevRight', size: 13, color: p.label2, strokeWidth: 2),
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
  /// 2.31.12：移除分类左侧竖线，用留白建立层级，画面更干净。
  Widget _grouped(Widget Function(String name, List<QToolSpec> group) body, {double bottom = 12}) {
    final items = <Widget>[];
    var first = true;
    for (final g in groups) {
      final group = _groupItems(g);
      if (group.isEmpty) continue;
      if (!first) {
        // 用留白替代细线分隔，避免工具区出现一层层规整横线
        items.add(const SizedBox(height: 12));
      }
      first = false;
      final section = Column(children: [
        _groupHead(g, group.length),
        Padding(
          padding: EdgeInsets.fromLTRB(4, 0, 0, bottom),
          child: body(g, group),
        ),
      ]);
      final anchor = widget.groupKeys?[g];
      items.add(anchor == null ? section : Container(key: anchor, child: section));
    }
    return Column(children: items);
  }

  void _open(QToolSpec t) {
    if (_dragGroup != null) return;
    widget.onTap(t);
  }

  /// 长按任一工具，进入该分类内的跟手拖动状态。
  void _beginDrag(String group, String id) {
    if (!mounted) return;
    setState(() {
      _dragGroup = group;
      _dragId = id;
      _preview = _groupItems(group);
      _fingerLocal = null;
    });
  }

  /// 手指移动时同步更新浮起跟手卡片，并按该分类格位实时落到最近槽位。
  void _onDragMove(
    String group,
    Offset local,
    int columns,
    double stepX,
    double stepY,
    Offset finger,
  ) {
    if (_dragGroup != group || _preview == null || _dragId == null) return;
    if (stepX <= 0 || stepY <= 0) return;
    final col = (local.dx / stepX).floor().clamp(0, columns - 1).toInt();
    final row = (local.dy / stepY).floor().clamp(0, (_preview!.length - 1) ~/ columns).toInt();
    final target = (row * columns + col).clamp(0, _preview!.length - 1).toInt();
    final from = _preview!.indexWhere((t) => t.id == _dragId);
    setState(() {
      _fingerLocal = finger;
      if (from >= 0 && from != target) {
        final moved = _preview!.removeAt(from);
        _preview!.insert(target, moved);
      }
    });
  }

  /// 松手结束拖动：浮起层消失，工具落在刚才的最近槽位；顺序有变化时持久化。
  void _finishDrag() {
    final group = _dragGroup;
    final preview = _preview;
    if (group == null || preview == null) return;
    final base = widget.registry.ordered(widget.customOrder).map((t) => t.id).toList();
    final before = base.where((id) =>
        widget.registry.byId(id).group == group).toList();
    final after = preview.map((t) => t.id).toList();
    setState(() {
      _dragGroup = null;
      _dragId = null;
      _preview = null;
      _fingerLocal = null;
    });
    if (before.length != after.length) return;
    var changed = false;
    for (var i = 0; i < before.length; i++) {
      if (before[i] != after[i]) { changed = true; break; }
    }
    if (!changed) return;
    final slots = <int>[];
    for (var i = 0; i < base.length; i++) {
      if (before.contains(base[i])) slots.add(i);
    }
    for (var i = 0; i < slots.length && i < after.length; i++) {
      base[slots[i]] = after[i];
    }
    widget.onReorder?.call(base, group);
  }

  /// 被按住拖动的格子留出半透明原位；跟手浮起的卡片由 [_floatingTile] 绘制。
  Widget _tileWrap(QToolSpec t, Widget child) =>
      _dragId == t.id ? Opacity(opacity: 0.32, child: child) : child;

  /// 按住拖动时的跟手浮起卡片：严格跟随手指，松手即消失并落回本类最近槽位。
  Widget? _floatingTile(BuildContext ctx) {
    final id = _dragId;
    final finger = _fingerLocal;
    if (id == null || finger == null || _dragGroup == null) return null;
    final t = widget.registry.byId(id);
    final screenWidth = MediaQuery.of(ctx).size.width;
    double w, h;
    Widget visual;
    if (mode == layoutCapsule) {
      w = (screenWidth - 40).clamp(120.0, 760.0);
      h = 58;
      visual = CapsuleButton(t.icon, t.name, p: p, group: t.group, hint: t.hint, onTap: () {});
    } else if (mode == layoutTwoCol) {
      w = (screenWidth - 46) / 2;
      h = 88;
      visual = _TwoColTile(tool: t, p: p, onTap: () {});
    } else {
      w = (screenWidth - 40) / 4 - 4;
      h = 78;
      visual = _GridTile(tool: t, p: p, align: align, onTap: () {});
    }
    return Positioned(
      key: const ValueKey('tool-drag-floating'),
      left: finger.dx - w / 2,
      top: finger.dy - h / 2,
      width: w,
      height: h,
      child: IgnorePointer(
        child: Transform.scale(
          scale: 1.04,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: qSoftRadius(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(p.dark ? 0.38 : 0.18),
                  blurRadius: 20,
                  spreadRadius: 2,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(borderRadius: qSoftRadius(16), child: visual),
          ),
        ),
      ),
    );
  }

  /// 分类内容区监听原始指针移动与抬起：长按由工具自身透传给 _beginDrag，
  /// 避免嵌套手势 recognizer 互相抢夺；浮起层跟手，落点按该分类格位换算。
  Widget _dragArea(String group, int columns, double stepX, double stepY, Widget child) =>
      Listener(
        behavior: HitTestBehavior.opaque,
        onPointerMove: (e) {
          final box = context.findRenderObject() as RenderBox?;
          if (box == null || !box.hasSize) return;
          _onDragMove(group, e.localPosition, columns, stepX, stepY,
              box.globalToLocal(e.position));
        },
        onPointerUp: (_) => _finishDrag(),
        onPointerCancel: (_) => _finishDrag(),
        child: child,
      );

  /// 固定列数的逐行排布：每行只放实际工具格，用等分弹性留白实现严格对齐。
  /// 2.31.12：原先 Wrap.alignment 对不满一行时表现不明显；改为逐行 Row +
  /// 前/后等分 Spacer 后，只有 1~2 个工具时左对齐贴左、右对齐贴右、居中严格居中。
  Widget _slottedRows(
    List<QToolSpec> group,
    int columns,
    double cell,
    double rowHeight,
    double gap,
    Widget Function(QToolSpec tool, String groupName) tile,
    String groupName,
  ) {
    final rows = <Widget>[];
    for (int i = 0; i < group.length; i += columns) {
      final end = i + columns > group.length ? group.length : i + columns;
      final tiles = <Widget>[
        for (int k = i; k < end; k++)
          SizedBox(width: cell, height: rowHeight, child: tile(group[k], groupName)),
      ];
      rows.add(Row(children: [
        if (align != gridAlignLeft) const Spacer(),
        ...tiles,
        if (align != gridAlignRight) const Spacer(),
      ]));
      if (i + columns < group.length) rows.add(SizedBox(height: gap));
    }
    return Column(children: rows);
  }

  /// 网格（默认）：固定 4 列逐行排布，标题与格内内容统一按对齐设置排布。
  Widget _iconGrid() {
    return _grouped((name, group) => LayoutBuilder(builder: (context, con) {
      final cell = con.maxWidth / 4;
      return _dragArea(name, 4, cell, 88, _slottedRows(
        group, 4, cell, 78, 10,
        (t, g) => _tileWrap(t, _GridTile(
          tool: t, p: p, align: align, onTap: () => _open(t),
          onLongPress: () => _beginDrag(g, t.id),
        )),
        name,
      ));
    }));
  }

  /// 胶囊：与网格、双列共用分组标题，每行是一个有分类色填充的圆润大按钮。
  Widget _capsuleList() {
    return _grouped((name, group) => _dragArea(name, 1, 300, 68, Column(children: [
      for (int i = 0; i < group.length; i++) ...[
        if (i > 0) const SizedBox(height: 10),
        _tileWrap(group[i], CapsuleButton(group[i].icon, group[i].name, p: p,
          group: group[i].group, hint: group[i].hint,
          onTap: () => _open(group[i]), onLongPress: () => _beginDrag(name, group[i].id))),
      ],
    ])), bottom: 14);
  }

  /// 双列：按分类分组，每行两项卡片，不满一行也按对齐设置贴边或居中。
  Widget _twoColGrid() {
    return _grouped((name, group) => LayoutBuilder(builder: (context, con) {
      final gap = 10.0;
      final cell = (con.maxWidth - gap) / 2;
      return _dragArea(name, 2, cell + gap, 88 + gap, _slottedRows(
        group, 2, cell, 88, gap,
        (t, g) => _tileWrap(t, _TwoColTile(
          tool: t, p: p, onTap: () => _open(t),
          onLongPress: () => _beginDrag(g, t.id),
        )),
        name,
      ));
    }));
  }
}

class _GridTile extends StatelessWidget {
  final QToolSpec tool;
  final QPalette p;
  final String align;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  const _GridTile({Key? key, required this.tool, required this.p,
    this.align = gridAlignCenter, required this.onTap, this.onLongPress}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final plate = qSoftRadius(15);
    final iconColor = qGroupIcon(p, tool.group);
    // 2.31.13：对齐设置只作用于整行卡片的位置，卡片内部图标与文字始终居中。
    const cross = CrossAxisAlignment.center;
    const textAlign = TextAlign.center;
    return QPressable(
      p: p, borderRadius: plate,
      onTap: onTap, onLongPress: onLongPress,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 2),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        decoration: BoxDecoration(
          color: qGroupPlate(p, tool.group, strength: 0.86),
          borderRadius: plate,
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: cross, children: [
          Container(
            width: 38, height: 38,
            decoration: BoxDecoration(
              color: qGroupBadge(p, tool.group),
              borderRadius: qSoftRadius(12),
            ),
            child: Center(child: QIcon(tool.icon, size: 19,
              color: iconColor, strokeWidth: 2.2)),
          ),
          const SizedBox(height: 6),
          SizedBox(width: double.infinity, child: Text(tool.name, style: QType.sub.copyWith(
            color: p.dark ? const Color(0xFFF0F0F3) : p.label,
            fontSize: 11.5, fontWeight: FontWeight.w500),
            maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: textAlign)),
        ]),
      ),
    );
  }
}

class _TwoColTile extends StatelessWidget {
  final QToolSpec tool;
  final QPalette p;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  const _TwoColTile({Key? key, required this.tool, required this.p,
    required this.onTap, this.onLongPress}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final plate = qSoftRadius(14);
    return QPressable(
      p: p, borderRadius: plate,
      onTap: onTap, onLongPress: onLongPress,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
        decoration: BoxDecoration(
          color: qGroupPlate(p, tool.group, strength: 1.15),
          borderRadius: plate,
        ),
        child: Row(children: [
          Container(
            width: 36, height: 36,
            decoration: BoxDecoration(
              color: qGroupBadge(p, tool.group),
              borderRadius: qSoftRadius(11)),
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

/// 排列样式选择弹层：网格（默认）/ 胶囊 / 双列，并可为网格单独设置对齐方式。
class LayoutPickerSheet extends StatelessWidget {
  final String current;
  final String align;
  final QPalette p;
  final ValueChanged<String> onPick;
  final ValueChanged<String>? onPickAlign;
  final VoidCallback onDone;
  const LayoutPickerSheet({Key? key, required this.current, required this.p,
    required this.onPick, this.align = gridAlignCenter, this.onPickAlign,
    required this.onDone}) : super(key: key);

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
                const SizedBox(height: 16),
                QInkDivider(p),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(child: Text('网格对齐方式', style: QType.subBold.copyWith(
                    color: p.label, fontSize: 14.5))),
                  Text('仅网格生效', style: QType.sub.copyWith(color: p.label3, fontSize: 11.5)),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  for (final a in [gridAlignCenter, gridAlignLeft, gridAlignRight]) ...[
                    if (a != gridAlignCenter) const SizedBox(width: 8),
                    Expanded(child: _AlignChip(
                      key: ValueKey('grid-align-$a'),
                      align: a, selected: align == a, p: p,
                      onTap: () => onPickAlign?.call(a),
                    )),
                  ],
                ]),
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
        ? Color.lerp(p.dark ? const Color(0xFF121620) : Colors.white, tint, p.dark ? 0.22 : 0.13)!
        : (p.dark ? const Color(0xFF1B1F2A) : const Color(0xFFECEDF0));
    final plate = qSoftRadius(15);
    return QPressable(
      p: p, borderRadius: plate,
      onTap: onTap,
      child: Stack(children: [
        if (selected)
          Positioned(left: 0, top: 9, bottom: 9,
            child: Container(width: 3,
              decoration: BoxDecoration(
                color: tint, borderRadius: BorderRadius.circular(2)))),
        Container(
        padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: plate,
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
              color: selected
                  ? tint
                  : (p.dark ? Colors.white.withOpacity(0.08) : Colors.black.withOpacity(0.05)),
              shape: BoxShape.circle),
            child: selected
                ? Center(child: QIcon('checkmark', size: 13, color: Colors.white, strokeWidth: 2.6))
                : null),
        ]),
        ),
      ]),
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
        borderRadius: qSoftRadius(11),
      ),
      child: mode == layoutCapsule
          ? _capsulePreview()
          : (mode == layoutTwoCol ? _twoColPreview() : _gridPreview()),
    );
  }

  Widget _miniIcon(String group, String icon, {double box = 13, double size = 9}) => Container(
    width: box, height: box,
    decoration: BoxDecoration(
      color: qGroupBadge(p, group),
      borderRadius: qSoftRadius(box * 0.36),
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
            color: qGroupPlate(p, _groups[row], strength: 1.3),
            borderRadius: qSoftRadius(9)),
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
      color: qGroupPlate(p, group, strength: 1.3),
      borderRadius: qSoftRadius(5)),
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

/// 网格对齐方式的单选项：居中 / 左对齐 / 右对齐。
class _AlignChip extends StatelessWidget {
  final String align;
  final bool selected;
  final QPalette p;
  final VoidCallback? onTap;
  const _AlignChip({Key? key, required this.align, required this.selected,
    required this.p, this.onTap}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final tint = qGroupTint('日常');
    final bg = selected
        ? (p.dark ? tint.withOpacity(0.24) : tint.withOpacity(0.16))
        : (p.dark ? const Color(0xFF1B1F2A) : const Color(0xFFECEDF0));
    return QPressable(
      p: p, borderRadius: qSoftRadius(12), onTap: onTap,
      child: Container(
        height: 40,
        decoration: BoxDecoration(
          color: bg, borderRadius: qSoftRadius(12),
          border: Border.all(
            color: selected ? tint.withOpacity(0.60) : p.hairline,
            width: selected ? 1.0 : 0.6),
        ),
        child: Center(child: Text(gridAlignLabel(align),
          style: QType.subBold.copyWith(
            color: selected ? (p.dark ? tint : Color.lerp(tint, Colors.black, 0.28)) : p.label2,
            fontSize: 13))),
      ),
    );
  }
}

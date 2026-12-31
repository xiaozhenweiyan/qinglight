import 'dart:async';
import 'package:flutter/material.dart';
import 'draw_icon.dart';
import 'glass.dart';
import 'icons.dart';
import 'motion.dart';
import 'theme.dart';

const List<String> navParents = ['tools', 'search', 'surf', 'settings'];
const List<String> navChildren = ['tools', 'recent'];

const Map<String, String> navIcons = {
  'tools': 'squares',
  'search': 'search',
  'surf': 'atom',
  'settings': 'sun',
  'recent': 'recent',
};
const Map<String, String> navLabels = {
  'tools': '工具',
  'search': '搜索',
  'surf': '冲浪',
  'settings': '设置',
  'recent': '最近',
};

/// 悬浮玻璃底部导航栏：
/// - 无黑色渐变底板与深色阴影，胶囊真正悬浮
/// - 选中父节点播放 SVG 从 0 描边绘制动画，图标居中、不显示文字；其他保持图标 + 文字
/// - 工具父节点上方弹出「工具 / 最近」子节点胶囊，可点击或按住拖动切换
/// - 整条导航栏支持按住水平拖动切换父页面
class QNavBar extends StatefulWidget {
  final String page;
  final QPalette p;
  final double bottomInset;
  final ValueChanged<String> onSelect;
  final ValueChanged<bool> onSubmenuChanged;
  const QNavBar({
    Key? key, required this.page, required this.p, required this.bottomInset,
    required this.onSelect, required this.onSubmenuChanged,
  }) : super(key: key);

  @override
  State<QNavBar> createState() => _QNavBarState();
}

class _QNavBarState extends State<QNavBar> with TickerProviderStateMixin {
  bool _submenu = false;
  int _subHover = -1;
  final Map<String, AnimationController> _draws = {};
  Timer? _longTimer;

  double? _downX, _downY, _lastDx;
  String? _downZone; // bar | submenu
  String? _downParent;
  bool _dragging = false;
  bool _longPressed = false;
  double _accumX = 0;

  String get parent => widget.page == 'recent' ? 'tools' : widget.page;

  @override
  void initState() {
    super.initState();
    for (final id in navParents) {
      final c = AnimationController(vsync: this, duration: const Duration(milliseconds: 260));
      c.value = parent == id ? 1 : 0;
      _draws[id] = c;
    }
  }

  @override
  void didUpdateWidget(covariant QNavBar old) {
    super.didUpdateWidget(old);
    if (old.page != widget.page) {
      for (final id in navParents) {
        final isActive = parent == id;
        final wasActive = (old.page == 'recent' ? 'tools' : old.page) == id;
        if (isActive && !wasActive) {
          if (QMotion.reduce.value) {
            _draws[id]!.value = 1;
          } else {
            _draws[id]!.forward(from: 0);
          }
        } else if (!isActive) {
          _draws[id]!.stop();
          _draws[id]!.value = 0;
        }
      }
    }
  }

  @override
  void dispose() {
    _longTimer?.cancel();
    for (final c in _draws.values) { c.dispose(); }
    super.dispose();
  }

  void _setSubmenu(bool open) {
    if (_submenu == open) return;
    setState(() => _submenu = open);
    widget.onSubmenuChanged(open);
  }

  void _emitSelect(String page) {
    if (page == 'tools' || page == 'recent') {
      _setSubmenu(true);
    } else {
      _setSubmenu(false);
    }
    widget.onSelect(page);
  }

  int _parentAt(double x, double width) {
    final cell = width / navParents.length;
    return ((x - 24) / cell).floor().clamp(0, navParents.length - 1);
  }

  void _onDown(PointerDownEvent e, double barWidth, double barTop) {
    _downX = e.localPosition.dx;
    _downY = e.localPosition.dy;
    _lastDx = 0;
    _accumX = 0;
    _dragging = false;
    _longPressed = false;
    _subHover = -1;
    final inBar = e.localPosition.dy >= barTop && e.localPosition.dy <= barTop + 68 &&
        e.localPosition.dx >= 24 && e.localPosition.dx <= 24 + barWidth;
    final inSub = _submenu && e.localPosition.dy >= barTop - 58 &&
        e.localPosition.dy <= barTop - 10 &&
        e.localPosition.dx >= 24 && e.localPosition.dx <= 24 + 168;
    // 子菜单展开时，点它周围空白即可收起（与弹层「点空白关闭」保持一致）
    if (_submenu && !inSub && !inBar && e.localPosition.dy >= 0 && e.localPosition.dy < barTop) {
      _downZone = 'dismiss';
      return;
    }
    _downZone = inSub ? 'submenu' : (inBar ? 'bar' : null);
    if (_downZone != 'bar') return;
    _downParent = navParents[_parentAt(e.localPosition.dx, barWidth)];
    _longTimer?.cancel();
    _longTimer = Timer(const Duration(milliseconds: 340), () {
      if (!mounted || _dragging || _downZone != 'bar') return;
      _longPressed = true;
      if (_downParent == 'tools') {
        _setSubmenu(true);
        setState(() => _subHover = 0);
      }
    });
  }

  void _onMove(PointerMoveEvent e, double barWidth) {
    if (_downZone != 'bar' || _downX == null) return;
    final dx = e.localPosition.dx - _downX!;
    final dy = e.localPosition.dy - _downY!;
    if (_longPressed && _downParent == 'tools') {
      // 按住工具父节点后，左右移动在「工具 / 最近」两个子按钮间切换
      final center = 24 + (barWidth / navParents.length) / 2;
      final hover = e.localPosition.dx < center + 48 ? 0 : 1;
      if (_subHover != hover) setState(() => _subHover = hover);
      return;
    }
    if (dx.abs() > 10 && dx.abs() > dy.abs()) {
      _longTimer?.cancel();
      _dragging = true;
      _accumX += dx - (_lastDx ?? 0);
      _lastDx = dx;
      if (_accumX.abs() >= 44) {
        final idx = navParents.indexOf(parent);
        final next = (_accumX > 0 ? idx + 1 : idx - 1).clamp(0, navParents.length - 1);
        _accumX = 0;
        if (next != idx) _emitSelect(navParents[next]);
      }
    }
  }

  void _onUp(PointerUpEvent e) {
    _longTimer?.cancel();
    if (_downZone == 'dismiss') {
      _downZone = null;
      _setSubmenu(false);
      return;
    }
    if (_downZone != 'bar') return;
    if (_longPressed && _downParent == 'tools') {
      final chosen = _subHover >= 0 ? navChildren[_subHover] : null;
      setState(() => _subHover = -1);
      if (chosen != null) _emitSelect(chosen);
      return;
    }
    if (!_dragging && _downParent != null) {
      if (_downParent == 'tools') {
        if (widget.page == 'tools' || widget.page == 'recent') {
          _setSubmenu(!_submenu);
        } else {
          _emitSelect('tools');
        }
      } else {
        _emitSelect(_downParent!);
      }
    }
    _downZone = null;
    _downParent = null;
    _dragging = false;
    _longPressed = false;
    _lastDx = null;
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    final bottom = 20 + widget.bottomInset;
    const barTop = 76.0; // 164 - 20 - 68
    final reduced = QMotion.reduce.value;
    final active = navParents.indexOf(parent);
    return SizedBox(
      height: 164 + widget.bottomInset,
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (e) => _onDown(e, MediaQuery.of(context).size.width - 48, barTop),
        onPointerMove: (e) => _onMove(e, MediaQuery.of(context).size.width - 48),
        onPointerUp: _onUp,
        onPointerCancel: (e) { _longTimer?.cancel(); _downZone = null; _subHover = -1; },
        child: Stack(children: [
          // 工具子节点胶囊：悬浮在工具父节点正上方，未展开时不占命中区域
          if (_submenu)
            Positioned(
              key: const ValueKey('nav-submenu-position'),
              left: 24, bottom: bottom + 68 + 10,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: reduced ? Duration.zero : const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) => Opacity(
                  opacity: reduced ? 1 : v,
                  child: Transform.translate(
                    offset: Offset(0, reduced ? 0 : (1 - v) * 10),
                    child: QGlassSurface(
                      p: p, blur: 22, opacity: p.dark ? 0.90 : 0.86,
                      animated: !reduced, liveBlur: false,
                      borderRadius: BorderRadius.circular(999),
                      shadows: [
                        BoxShadow(color: p.accent.withOpacity(0.08), blurRadius: 20, offset: const Offset(0, 6)),
                      ],
                      child: SizedBox(
                        width: 168, height: 48,
                        child: Row(children: [
                          for (int i = 0; i < navChildren.length; i++) ...[
                            if (i > 0) const SizedBox(width: 8),
                            _subItem(navChildren[i], i),
                          ],
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          // 主悬浮玻璃胶囊：仅细亮边 + 主题色微光，无黑色底板与方框阴影
          Positioned(
            key: const ValueKey('nav-main-position'),
            left: 24, right: 24, bottom: bottom,
            child: QGlassSurface(
              p: p,
              blur: 26,
              opacity: p.dark ? 0.82 : 0.78,
              animated: !reduced, liveBlur: false,
              borderRadius: BorderRadius.circular(999),
              shadows: [
                BoxShadow(color: p.accent.withOpacity(0.07), blurRadius: 24, offset: const Offset(0, 8)),
              ],
              child: SizedBox(
                height: 68,
                child: LayoutBuilder(builder: (context, con) {
                  final cell = con.maxWidth / navParents.length;
                  return Stack(alignment: Alignment.center, children: [
                    AnimatedPositioned(
                      left: 4 + active * cell,
                      top: 4, bottom: 4,
                      width: cell - 8,
                      duration: reduced ? Duration.zero : const Duration(milliseconds: 220),
                      curve: reduced ? Curves.linear : Curves.easeOutBack,
                      child: Container(
                        decoration: BoxDecoration(
                          color: p.glassSelected,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: p.dark ? p.glassRimHi.withOpacity(0.20) : p.glassRimHi.withOpacity(0.90),
                            width: 0.7,
                          ),
                        ),
                      ),
                    ),
                    Row(children: navParents.map((id) => SizedBox(
                      width: cell, height: 68,
                      child: _parentItem(id, parent == id),
                    )).toList()),
                  ]);
                }),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _parentItem(String id, bool on) {
    final p = widget.p;
    final reduced = QMotion.reduce.value;
    return Center(
      child: AnimatedSwitcher(
        duration: reduced ? Duration.zero : const Duration(milliseconds: 200),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: reduced
            ? (child, anim) => child
            : (child, anim) => FadeTransition(opacity: anim, child: child),
        child: on
            ? SizedBox(
                key: const ValueKey('on'),
                width: 68, height: 68,
                child: Center(
                  child: AnimatedBuilder(
                    animation: _draws[id]!,
                    builder: (context, _) => QDrawIcon(
                      navIcons[id]!, size: 26, color: p.label, strokeWidth: 2.1,
                      progress: reduced ? 1 : _draws[id]!.value,
                    ),
                  ),
                ),
              )
            : Column(
                key: const ValueKey('off'),
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  QIcon(navIcons[id]!, size: 20, color: p.label2, strokeWidth: 1.8),
                  const SizedBox(height: 4),
                  Text(navLabels[id]!, key: ValueKey('nav-parent-$id'), style: QType.tab.copyWith(
                    color: p.label2, fontWeight: FontWeight.w500)),
                ],
              ),
      ),
    );
  }

  Widget _subItem(String id, int index) {
    final p = widget.p;
    final active = widget.page == id;
    final hover = _subHover == index;
    return Expanded(
      child: QPressable(
        p: p, borderRadius: BorderRadius.circular(999),
        onTap: () => _emitSelect(id),
        child: Container(
          height: 40,
          decoration: BoxDecoration(
            color: (active || hover) ? p.accentWash : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            QIcon(navIcons[id]!, size: 14,
              color: (active || hover) ? p.accent : p.label2, strokeWidth: 2),
            const SizedBox(width: 4),
            Text(navLabels[id]!, key: ValueKey('nav-child-$id'), style: QType.sub.copyWith(
              color: (active || hover) ? p.accent : p.label2,
              fontWeight: (active || hover) ? FontWeight.w600 : FontWeight.w500)),
          ]),
        ),
      ),
    );
  }
}

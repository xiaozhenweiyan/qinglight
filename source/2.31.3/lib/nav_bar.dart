import 'dart:async';
import 'package:flutter/material.dart';
import 'draw_icon.dart';
import 'glass.dart';
import 'icons.dart';
import 'motion.dart';
import 'theme.dart';

const List<String> navParents = ['search', 'surf', 'tools', 'settings', 'account'];
const List<String> navChildren = ['tools', 'recent'];

const Map<String, String> navIcons = {
  'tools': 'squares',
  'search': 'search',
  'surf': 'atom',
  'settings': 'gear',
  'account': 'user',
  'recent': 'recent',
};
const Map<String, String> navLabels = {
  'tools': '工具',
  'search': '搜索',
  'surf': '冲浪',
  'settings': '设置',
  'account': '个人',
  'recent': '最近',
};

/// 胶囊高度与「挤压鼓包」几何（按用户手绘轮廓）：
/// 胶囊主体高 54，一枚直径 80 的圆盘与胶囊连成同一条轮廓、上下各顶出 13px，
/// 像被圆盘从内部撑开一样；内层直径 70 的主题色高亮圆盘同步滑动，
/// 图标与文字居中落在高亮盘内。整套形状用 Path.combine(union) 绘制，
/// 填充与描边连续无接缝，不是叠加一圈异色外框。
const double _navBarHeight = 54;
const double _navBumpSize = 80;
const double _navSpotSize = 70;
const int _navAnimMs = 160;

/// 悬浮玻璃底部导航栏（参考 Telegram 五项布局）：
/// - 五项等宽：搜索 / 冲浪 / 工具 / 设置 / 个人，图标在上、文字在下
/// - 选中项带圆形高亮底托、主题色描边图标与主题色文字；其余为中性图标 + 文字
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
      final c = AnimationController(vsync: this, duration: const Duration(milliseconds: _navAnimMs));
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

  /// 工具子菜单悬浮在「工具」父节点正上方，五项下自动居中跟随
  double _submenuLeft(double screenWidth) {
    final cell = (screenWidth - 48) / navParents.length;
    final idx = navParents.indexOf('tools');
    final left = 24 + idx * cell + (cell - 168) / 2;
    return left.clamp(24.0, (screenWidth - 48 - 168).clamp(24.0, double.infinity));
  }

  void _onDown(PointerDownEvent e, double barWidth, double barTop) {
    _downX = e.localPosition.dx;
    _downY = e.localPosition.dy;
    _lastDx = 0;
    _accumX = 0;
    _dragging = false;
    _longPressed = false;
    _subHover = -1;
    final inBar = e.localPosition.dy >= barTop - 14 && e.localPosition.dy <= barTop + _navBarHeight &&
        e.localPosition.dx >= 24 && e.localPosition.dx <= 24 + barWidth;
    final subLeft = _submenuLeft(MediaQuery.of(context).size.width);
    final inSub = _submenu && e.localPosition.dy >= barTop - 68 &&
        e.localPosition.dy <= barTop - 16 &&
        e.localPosition.dx >= subLeft && e.localPosition.dx <= subLeft + 168;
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
      final center = _submenuLeft(MediaQuery.of(context).size.width) + 84;
      final hover = e.localPosition.dx < center ? 0 : 1;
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
    const barTop = 90.0; // 164 - 20 - 54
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
              left: _submenuLeft(MediaQuery.of(context).size.width),
              bottom: bottom + _navBarHeight + 20,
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
          // 连体胶囊 + 鼓包：54 高胶囊与直径 80 的滑动圆盘用 Path.combine(union)
          // 合成一条连续轮廓，同色填充、同一细描边，圆盘上下各顶出 13px 形成挤压鼓起；
          // 内层直径 70 的主题高亮盘与鼓包同心同步滑动，160ms 利落过渡
          Positioned(
            key: const ValueKey('nav-main-position'),
            left: 24, right: 24,
            bottom: bottom - (_navBumpSize - _navBarHeight) / 2,
            child: LayoutBuilder(builder: (context, con) {
              final cell = con.maxWidth / navParents.length;
              final targetX = active * cell + cell / 2;
              final dur = reduced ? Duration.zero : const Duration(milliseconds: _navAnimMs);
              return TweenAnimationBuilder<double>(
                key: const ValueKey('nav-spot-layer'),
                tween: Tween(begin: targetX, end: targetX),
                duration: dur,
                curve: reduced ? Curves.linear : Curves.easeOutBack,
                builder: (context, cx, _) => SizedBox(
                  height: _navBumpSize,
                  child: Stack(children: [
                    Positioned.fill(
                      child: CustomPaint(
                        key: const ValueKey('nav-bump-outline'),
                        painter: _NavBumpPainter(
                          p: p, centerX: cx,
                          barHeight: _navBarHeight, bumpSize: _navBumpSize,
                        ),
                      ),
                    ),
                    Positioned(
                      key: const ValueKey('nav-active-spot'),
                      left: cx - _navSpotSize / 2,
                      top: (_navBumpSize - _navSpotSize) / 2,
                      width: _navSpotSize, height: _navSpotSize,
                      child: Container(
                        decoration: BoxDecoration(
                          color: p.accentWash,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: p.accent.withOpacity(p.dark ? 0.34 : 0.26),
                            width: 1.0,
                          ),
                        ),
                      ),
                    ),
                    Center(
                      child: SizedBox(
                        height: _navBarHeight,
                        child: Row(children: navParents.map((id) => SizedBox(
                          width: cell, height: _navBarHeight,
                          child: _parentItem(id, parent == id),
                        )).toList()),
                      ),
                    ),
                  ]),
                ),
              );
            }),
          ),
        ]),
      ),
    );
  }

  Widget _parentItem(String id, bool on) {
    final p = widget.p;
    final reduced = QMotion.reduce.value;
    final color = on ? p.accent : p.label2;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 34, height: 28,
            child: Center(
              child: AnimatedSwitcher(
                duration: reduced ? Duration.zero : const Duration(milliseconds: 120),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: reduced
                    ? (child, anim) => child
                    : (child, anim) => FadeTransition(opacity: anim, child: child),
                child: on
                    ? AnimatedBuilder(
                        key: const ValueKey('on'),
                        animation: _draws[id]!,
                        builder: (context, _) => QDrawIcon(
                          navIcons[id]!, key: ValueKey('nav-draw-$id'),
                          size: 27, color: color, strokeWidth: 2.2,
                          progress: reduced ? 1 : _draws[id]!.value,
                        ),
                      )
                    : QIcon(navIcons[id]!, key: ValueKey('nav-off-$id'),
                        size: 19, color: color, strokeWidth: 1.8),
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(navLabels[id]!,
            key: ValueKey('nav-parent-$id'),
            style: QType.tab.copyWith(
              fontSize: on ? 11.5 : 9.5,
              color: color,
              fontWeight: on ? FontWeight.w700 : FontWeight.w500)),
        ],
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

/// 把胶囊主体与滑动圆盘合并成同一条连续轮廓：圆盘从胶囊上下鼓出，
/// 填充与细描边一体，没有叠加的第二层外框，正好对应手绘的「挤压」形状。
class _NavBumpPainter extends CustomPainter {
  final QPalette p;
  final double centerX;
  final double barHeight;
  final double bumpSize;
  const _NavBumpPainter({
    required this.p, required this.centerX,
    required this.barHeight, required this.bumpSize,
  });

  Path _merged(Size size) {
    final top = (size.height - barHeight) / 2;
    final bar = Path()
      ..addRRect(RRect.fromRectAndRadius(
        Rect.fromLTWH(0, top, size.width, barHeight),
        Radius.circular(barHeight / 2),
      ));
    final bump = Path()
      ..addOval(Rect.fromCircle(
        center: Offset(centerX, size.height / 2),
        radius: bumpSize / 2,
      ));
    return Path.combine(PathOperation.union, bar, bump);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final path = _merged(size);
    canvas.save();
    canvas.translate(0, 5);
    canvas.drawPath(path, Paint()
      ..color = p.accent.withOpacity(p.dark ? 0.14 : 0.10)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12));
    canvas.restore();
    canvas.drawPath(path, Paint()
      ..color = p.dark
          ? const Color.fromRGBO(28, 28, 30, 0.94)
          : const Color.fromRGBO(247, 247, 250, 0.84));
    canvas.drawPath(path, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = p.dark ? p.glassRimHi.withOpacity(0.22) : p.glassRimHi.withOpacity(0.92));
  }

  @override
  bool shouldRepaint(covariant _NavBumpPainter old) =>
      old.centerX != centerX ||
      old.p != p ||
      old.barHeight != barHeight ||
      old.bumpSize != bumpSize;
}

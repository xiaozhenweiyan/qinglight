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

/// 胶囊与「流动鼓包」几何（按用户手绘轮廓）：
/// 50 高胶囊与直径 78 的正圆滑动圆盘合成单一连体轮廓，上下各鼓出 14px；
/// 黄色圆盘拖动时始终保持正圆，绝不压扁拉长成椭圆，流动感只由胶囊内部的
/// 渐隐尾流和连体轮廓的挤压承托表现。连体画布铺满整屏，左右鼓起绝不被裁切。
/// 胶囊左右固有 28px 安全边距：
/// - 吸附态：五项在可用区间内严格等距分布，圆盘与胶囊两端留出 [_restGap]，
///   选中项不动，其余项按左右统一向外让开，形成往旁边缩的联动感；
/// - 拖动态：不再保留这段留白，圆盘可一直推到屏幕最边，胶囊把原有 28px
///   空白全部向外鼓起、端头收紧承托圆盘，但仍由硬边界兜死，绝不无限滑出屏幕；
/// - 松手 90ms 吸附回最近节点，重新留出安全距离并收回鼓起。
/// 选中的一项只显示更大的 SVG 不显示中文，未选中项显示小 SVG + 中文标签。
const double _navBarHeight = 50;
const double _navBumpSize = 78;
/// 黄色高亮与鼓包同高，上下两端完全覆盖，不再露出暗边
const double _navSpotSize = 78;
/// 胶囊与屏幕边缘固有安全距离
const double _navEdge = 28;
/// 吸附态圆盘与胶囊两端之间保留的距离，避免顶到端头鼓出轮廓
const double _restGap = 12;
/// 拖动态圆盘与屏幕边、与鼓起后胶囊端之间保留的最小防裁间隙
const double _dragMargin = 4;
/// 选中某项时其余按钮向外让位的距离
const double _squeezeShift = 5;
const int _navAnimMs = 90;

/// 悬浮玻璃底部导航栏（Telegram 五项布局 + 手绘挤压鼓包）：
/// - 五项等宽：搜索 / 冲浪 / 工具 / 设置 / 个人；选中只显示大 SVG，未选中显示小 SVG + 中文
/// - 按住黄色圆盘可无节点连续拖动，页面随圆盘跨槽实时移动，胶囊轮廓实时变形，松手吸附到最近项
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
  QNavBarState createState() => QNavBarState();
}

/// 公开状态类型，供主页在点击其他区域时主动收起工具子菜单
class QNavBarState extends State<QNavBar> with TickerProviderStateMixin {
  bool _submenu = false;
  int _subHover = -1;
  final Map<String, AnimationController> _draws = {};
  Timer? _longTimer;

  double? _downX, _downY, _lastDx;
  String? _downZone; // bar | submenu | dismiss
  String? _downParent;
  bool _dragging = false;
  bool _longPressed = false;
  double _accumX = 0;

  /// 自由拖动黄色鼓包：_dragX 为相对胶囊左边缘的实时圆心，null 表示吸附态
  double? _dragX, _dragStartX;
  bool _spotDragging = false;
  /// 按下点是否落在黄色圆盘上：只有按住黄色才能无节点拖动
  bool _spotCandidate = false;

  /// 圆盘位置由显式控制器驱动：拖动实时跟手，松手从当前位置回弹吸附
  late final AnimationController _spotCtrl;
  double _spotFrom = 0;
  double _spotTo = 0;
  /// easeOutCubic 收尾利落，不拖尾；拖动态 _spotCtrl.value 恒为 1，直接跟手
  double get _spotX =>
      _spotFrom + (_spotTo - _spotFrom) * Curves.easeOutCubic.transform(_spotCtrl.value);
  /// 拖动经过的最近槽位，用于页面实时跟随，避免同一槽位重复切页
  String? _lastDragPage;
  /// 拖动瞬时速度（px/帧），驱动胶囊轮廓的黏滞流动与拖尾
  double _flowVelocity = 0;
  double? _lastMoveDx;
  /// 供测试核对减少动效模式是否关闭了圆盘滑动动画
  Duration get spotDuration => _spotCtrl.duration ?? Duration.zero;

  String get parent => widget.page == 'recent' ? 'tools' : widget.page;

  double _barWidth(BuildContext context) =>
      MediaQuery.of(context).size.width - _navEdge * 2;

  /// 是否正在执行「按住黄球」手势；主页全屏监听据此接管 X 轴拖动
  bool get isSpotGesture => _spotCandidate || _spotDragging;

  /// 静止/吸附态：圆盘完整落在胶囊内，且与胶囊两端留出 [_restGap] 安全距离，
  /// 因此圆盘边缘不会顶齐或鼓出胶囊端头，距屏幕边也自然多出这段距离
  double _clampCx(double x, double width) {
    final safe = _restGap + _navBumpSize / 2;
    return x.clamp(safe, width - safe);
  }

  /// 拖动态：去掉吸附留白，圆盘可以直接推到屏幕最边；胶囊把原有 [_navEdge]
  /// 空白全部向外鼓起包住圆盘。硬边界保证圆盘距屏幕边至少 [_dragMargin]，
  /// 手指再往屏外划也不会无限滑动，圆盘与胶囊绝不越出屏幕；
  /// 松手由 _animateSpotToCx 吸附回带安全距离的节点中心
  double _clampDragCx(double x, double width) {
    final min = -_navEdge + _navBumpSize / 2 + _dragMargin;
    final max = width + _navEdge - _navBumpSize / 2 - _dragMargin;
    return x.clamp(min, max);
  }

  /// 五项严格等距：两端各留 [_restGap] + 半径，中间等分，首末圆盘与胶囊端等距
  double _slotCx(int i, double width) {
    final edge = _restGap + _navBumpSize / 2;
    final usable = width - edge * 2;
    return edge + usable * i / (navParents.length - 1);
  }

  /// 图标实际位置：选中项留在原位与圆盘严格同心，其余项按左右各让开
  /// [_squeezeShift]，按下后形成「其他按钮等距离往旁边缩」的联动感
  double _itemCx(int i, double width, int activeIdx) {
    final base = _slotCx(i, width);
    if (i == activeIdx) return base;
    return base + (i < activeIdx ? -_squeezeShift : _squeezeShift);
  }

  double _activeCx(double width) =>
      _slotCx(navParents.indexOf(parent), width);

  @override
  void initState() {
    super.initState();
    _spotCtrl = AnimationController(
      vsync: this,
      duration: QMotion.reduce.value ? Duration.zero : const Duration(milliseconds: _navAnimMs),
    );
    for (final id in navParents) {
      final c = AnimationController(vsync: this, duration: const Duration(milliseconds: _navAnimMs));
      c.value = parent == id ? 1 : 0;
      _draws[id] = c;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_spotTo == 0) {
      final target = _clampCx(_activeCx(_barWidth(context)), _barWidth(context));
      _spotFrom = _spotTo = target;
      _spotCtrl.value = 1;
    }
  }

  @override
  void didUpdateWidget(covariant QNavBar old) {
    super.didUpdateWidget(old);
    _spotCtrl.duration = QMotion.reduce.value
        ? Duration.zero
        : const Duration(milliseconds: _navAnimMs);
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
      if (!_spotDragging) _animateSpotTo(_barWidth(context));
    }
  }

  /// 从当前视觉位置平滑滑动到目标槽位；减少动效时直接落位
  void _animateSpotTo(double width, {bool instant = false}) {
    _animateSpotToCx(_clampCx(_dragX ?? _activeCx(width), width), instant: instant);
  }

  void _animateSpotToCx(double target, {bool instant = false}) {
    if (_spotTo == target && _spotCtrl.isAnimating) return;
    if (instant || QMotion.reduce.value || (_spotX - target).abs() < 0.5) {
      _spotFrom = _spotTo = target;
      _spotCtrl.value = 1;
      return;
    }
    _spotFrom = _spotX;
    _spotTo = target;
    _spotCtrl.forward(from: 0);
  }

  @override
  void dispose() {
    _longTimer?.cancel();
    _spotCtrl.dispose();
    for (final c in _draws.values) { c.dispose(); }
    super.dispose();
  }

  void _setSubmenu(bool open) {
    if (_submenu == open) return;
    setState(() => _submenu = open);
    widget.onSubmenuChanged(open);
  }

  /// 点击导航栏以外的任意位置时收起「工具 / 最近」子菜单
  void closeSubmenu() => _setSubmenu(false);

  /// 判断屏幕纵坐标是否落在导航栏自身区域内，交给 QNavBar 处理点击
  bool isInsideNavZone(double screenDy) =>
      screenDy >= MediaQuery.of(context).size.height - (164 + widget.bottomInset);

  void _emitSelect(String page) {
    if (page == 'tools' || page == 'recent') {
      _setSubmenu(true);
    } else {
      _setSubmenu(false);
    }
    widget.onSelect(page);
  }

  int _parentAt(double x, double width) {
    final local = x - _navEdge;
    final activeIdx = navParents.indexOf(parent);
    var best = 0;
    var bestDist = double.infinity;
    for (var i = 0; i < navParents.length; i++) {
      final d = (local - _itemCx(i, width, activeIdx)).abs();
      if (d < bestDist) {
        bestDist = d;
        best = i;
      }
    }
    return best;
  }

  /// 工具子菜单悬浮在「工具」父节点正上方，等距五项下自动居中跟随
  double _submenuLeft(double screenWidth) {
    final width = screenWidth - _navEdge * 2;
    final idx = navParents.indexOf('tools');
    final center = _navEdge + _slotCx(idx, width);
    final left = center - 84;
    return left.clamp(_navEdge, (screenWidth - _navEdge - 168).clamp(_navEdge, double.infinity));
  }

  void _onDown(PointerDownEvent e, double barWidth, double barTop) {
    _downX = e.localPosition.dx;
    _downY = e.localPosition.dy;
    _lastDx = 0;
    _accumX = 0;
    _dragging = false;
    _longPressed = false;
    _spotDragging = false;
    _spotCandidate = false;
    _lastDragPage = parent;
    _subHover = -1;
    _flowVelocity = 0;
    _lastMoveDx = 0;
    final inBar = e.localPosition.dy >= barTop - 14 && e.localPosition.dy <= barTop + _navBarHeight &&
        e.localPosition.dx >= _navEdge && e.localPosition.dx <= _navEdge + barWidth;
    final subLeft = _submenuLeft(MediaQuery.of(context).size.width);
    final inSub = _submenu && e.localPosition.dy >= barTop - 60 &&
        e.localPosition.dy <= barTop - 10 &&
        e.localPosition.dx >= subLeft && e.localPosition.dx <= subLeft + 168;
    // 子菜单展开时，点它周围空白即可收起（与弹层「点空白关闭」保持一致）
    if (_submenu && !inSub && !inBar && e.localPosition.dy >= 0 && e.localPosition.dy < barTop) {
      _downZone = 'dismiss';
      return;
    }
    _downZone = inSub ? 'submenu' : (inBar ? 'bar' : null);
    if (_downZone != 'bar') return;
    _downParent = navParents[_parentAt(e.localPosition.dx, barWidth)];
    _dragStartX = _dragX ?? _activeCx(barWidth);
    final screenSpotX = _navEdge + _activeCx(barWidth);
    _spotCandidate = (e.localPosition.dx - screenSpotX).abs() <= _navSpotSize / 2 + 12;
    _longTimer?.cancel();
    _longTimer = Timer(const Duration(milliseconds: 340), () {
      if (!mounted || _dragging || _spotDragging || _downZone != 'bar') return;
      _longPressed = true;
      if (_downParent == 'tools') {
        _setSubmenu(true);
        setState(() => _subHover = 0);
      }
    });
  }

  void _onMove(PointerMoveEvent e, double barWidth) {
    // 按住黄球的手势统一由主页全屏监听接管，手指移到任意高度都不断续
    if (isSpotGesture) return;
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
    if (!_spotCandidate && dx.abs() > 10 && dx.abs() > dy.abs()) {
      // 在其他图标上横滑：整条导航栏按节点滑动切页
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

  /// 主页全屏监听转发：只取 X 轴位移，手指上下大幅移动或移到页面其他位置都不断续
  void handleFullScreenMove(double screenX) {
    if (!isSpotGesture || _downX == null || _downZone != 'bar') return;
    _handleSpotDragMove(screenX - _downX!);
  }

  void _handleSpotDragMove(double dx) {
    final barWidth = _barWidth(context);
    if (dx.abs() <= 6) return;
    _longTimer?.cancel();
    _dragging = true;
    _spotDragging = true;
    // 严格边界：圆盘只在胶囊 + 边缘撑开量内移动，绝不越出屏幕
    _dragX = _clampDragCx(_dragStartX! + dx, barWidth);
    _spotFrom = _spotTo = _dragX!;
    _spotCtrl.value = 1;
    final step = dx - (_lastMoveDx ?? 0);
    _lastMoveDx = dx;
    // 惯性平滑：仅按 X 轴速度驱动胶囊内渐隐尾流
    _flowVelocity = (_flowVelocity * 0.55 + step * 0.45).clamp(-42.0, 42.0);
    final hovered = navParents[_parentAt(_navEdge + _dragX!, barWidth)];
    if (hovered != _lastDragPage) {
      _lastDragPage = hovered;
      _emitSelect(hovered);
    }
    if (mounted) setState(() {});
  }

  /// 主页全屏监听转发松手：与底栏内松手走同一套吸附逻辑
  void handleFullScreenUp() {
    if (!isSpotGesture || _downZone == null) return;
    _onUp();
  }

  void handleFullScreenCancel() {
    _longTimer?.cancel();
    _downZone = null;
    _subHover = -1;
    _spotDragging = false;
    _spotCandidate = false;
    _lastDragPage = null;
    _dragX = null;
    _flowVelocity = 0;
    _lastMoveDx = null;
    if (mounted) setState(() {});
  }

  void _onUp() {
    _longTimer?.cancel();
    if (_downZone == 'dismiss') {
      _downZone = null;
      _setSubmenu(false);
      return;
    }
    if (_downZone != 'bar') return;
    if (_spotDragging) {
      // 松手吸附到最近的槽位并切页（槽位中心与图标、圆盘一致）
      final barWidth = _barWidth(context);
      var nearest = 0;
      var bestDist = double.infinity;
      for (var i = 0; i < navParents.length; i++) {
        final d = (_dragX! - _slotCx(i, barWidth)).abs();
        if (d < bestDist) {
          bestDist = d;
          nearest = i;
        }
      }
      final chosen = navParents[nearest];
      final targetCx = _slotCx(nearest, barWidth);
      _dragX = null;
      _spotDragging = false;
      _spotCandidate = false;
      _downZone = null;
      _downParent = null;
      _dragging = false;
      _longPressed = false;
      _lastDx = null;
      _lastDragPage = null;
      _emitSelect(chosen);
      // 松手立刻从当前拖动位置利落回弹吸附到目标槽位（此时 widget.page 尚未重建完成）
      _animateSpotToCx(targetCx);
      if (mounted) setState(() {});
      return;
    }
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
    _spotCandidate = false;
    _lastDragPage = null;
    _lastDx = null;
    _flowVelocity = 0;
    _lastMoveDx = null;
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    final bottom = 20 + widget.bottomInset;
    const barTop = 94.0; // 164 - 20 - 50
    final reduced = QMotion.reduce.value;
    return SizedBox(
      height: 164 + widget.bottomInset,
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (e) => _onDown(e, _barWidth(context), barTop),
        onPointerMove: (e) {
          if (!isSpotGesture) _onMove(e, _barWidth(context));
        },
        onPointerUp: (e) {
          if (!isSpotGesture) _onUp();
        },
        onPointerCancel: (e) {
          if (!isSpotGesture) handleFullScreenCancel();
        },
        child: Stack(children: [
          // 工具 / 最近子胶囊与黄色鼓包之间的连接颈：切换时高亮贯通，不再断开
          if (_submenu)
            Positioned(
              left: _submenuLeft(MediaQuery.of(context).size.width) + 72,
              bottom: bottom + _navBarHeight - 6,
              width: 24, height: 18,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter, end: Alignment.topCenter,
                    colors: [p.accentWash.withOpacity(0.55), p.accentWash.withOpacity(0.08)],
                  ),
                ),
              ),
            ),
          // 工具子节点胶囊：悬浮在工具父节点正上方，未展开时不占命中区域
          if (_submenu)
            Positioned(
              key: const ValueKey('nav-submenu-position'),
              left: _submenuLeft(MediaQuery.of(context).size.width),
              bottom: bottom + _navBarHeight + 12,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: reduced ? Duration.zero : const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) => Opacity(
                  opacity: reduced ? 1 : v,
                  child: Transform.translate(
                    offset: Offset(0, reduced ? 0 : (1 - v) * 10),
                    child: QGlassSurface(
                      p: p, blur: 12, opacity: 1.0, liveBlur: false,
                      backgroundColor: p.dark ? const Color(0xFF151517) : const Color(0xFFF2F2F6),
                      animated: !reduced,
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
          // 连体胶囊 + 鼓包：50 高胶囊与直径 78 的正圆滑动圆盘用 Path.combine(union)
          // 合成一条连续轮廓。画布铺满整屏，左右鼓起与圆盘绝不被内缩盒子平切；
          // 推到边缘时胶囊端头随挤压同心贴合圆盘，松手 90ms easeOut 利落吸附
          Positioned(
            key: const ValueKey('nav-main-position'),
            left: 0, right: 0,
            bottom: bottom - (_navBumpSize - _navBarHeight) / 2,
            child: LayoutBuilder(builder: (context, con) {
              final screenWidth = con.maxWidth;
              final width = screenWidth - _navEdge * 2;
              return AnimatedBuilder(
                key: const ValueKey('nav-spot-layer'),
                animation: _spotCtrl,
                builder: (context, _) {
                  final cx = _spotX;
                  // 松手后流动惯性随吸附动画衰减归零；拖动中直接跟手
                  final settle = _spotDragging
                      ? 0.0
                      : Curves.easeOutCubic.transform(_spotCtrl.value);
                  final flow = _spotDragging ? _flowVelocity : _flowVelocity * (1 - settle);
                  // 圆盘靠近两端时启动挤压：胶囊端头圆心向圆盘靠拢、半径鼓到圆盘半径，
                  // 与圆盘完全同心贴合；本来 28px 的安全边全部用于鼓起，但绝不越屏
                  final radius = _navBumpSize / 2;
                  final span = _restGap + _navEdge - _dragMargin;
                  final gapLeft = cx - radius;
                  final gapRight = width - (cx + radius);
                  final squeezeLeft = ((_restGap - gapLeft) / span).clamp(0.0, 1.0);
                  final squeezeRight = ((_restGap - gapRight) / span).clamp(0.0, 1.0);
                  final extLeft = _navEdge * squeezeLeft;
                  final extRight = _navEdge * squeezeRight;
                  final activeIdx = navParents.indexOf(parent);
                  return SizedBox(
                    height: _navBumpSize,
                    child: Stack(children: [
                      Positioned.fill(
                        child: CustomPaint(
                          key: const ValueKey('nav-bump-outline'),
                          painter: _NavBumpPainter(
                            p: p, centerX: _navEdge + cx, offsetX: _navEdge,
                            barHeight: _navBarHeight, bumpSize: _navBumpSize,
                            flowVelocity: flow,
                            edgeExtendLeft: extLeft, edgeExtendRight: extRight,
                            squeezeLeft: squeezeLeft, squeezeRight: squeezeRight,
                          ),
                        ),
                      ),
                      // 黄色高亮几何标记：恒定正圆、与鼓包同高，尾流由 painter 在胶囊内绘制
                      Positioned(
                        key: const ValueKey('nav-active-spot'),
                        left: _navEdge + cx - _navSpotSize / 2,
                        top: 0,
                        width: _navSpotSize, height: _navSpotSize,
                        child: const SizedBox.expand(),
                      ),
                      for (var i = 0; i < navParents.length; i++)
                        AnimatedPositioned(
                          key: ValueKey('nav-slot-$i'),
                          duration: reduced ? Duration.zero : const Duration(milliseconds: _navAnimMs),
                          curve: Curves.easeOutCubic,
                          left: _navEdge + _itemCx(i, width, activeIdx) - 22,
                          top: (_navBumpSize - _navBarHeight) / 2,
                          width: 44, height: _navBarHeight,
                          child: _parentItem(navParents[i], parent == navParents[i]),
                        ),
                    ]),
                  );
                },
              );
            }),
          ),
        ]),
      ),
    );
  }

  /// 选中项只显示更大的 SVG、不显示中文；未选中项显示小 SVG + 中文标签。
  /// 保留 nav-parent-$id 稳定 key 供命中测试与无障碍定位。
  Widget _parentItem(String id, bool on) {
    final p = widget.p;
    final reduced = QMotion.reduce.value;
    final color = on ? p.accent : p.label2;
    return Center(
      key: ValueKey('nav-parent-$id'),
      child: SizedBox(
        width: 44, height: _navBarHeight,
        child: on
            ? Center(
                child: AnimatedBuilder(
                  key: const ValueKey('on'),
                  animation: _draws[id]!,
                  builder: (context, _) => QDrawIcon(
                    navIcons[id]!, key: ValueKey('nav-draw-$id'),
                    size: 28, color: color, strokeWidth: 2.2,
                    progress: reduced ? 1 : _draws[id]!.value,
                  ),
                ),
              )
            : Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  QIcon(navIcons[id]!, key: ValueKey('nav-off-$id'),
                      size: 19, color: color, strokeWidth: 1.8),
                  const SizedBox(height: 1),
                  Text(navLabels[id]!, key: ValueKey('nav-label-$id'),
                      textAlign: TextAlign.center,
                      style: QType.tab.copyWith(
                        color: color, fontSize: 10.5, fontWeight: FontWeight.w500)),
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
          height: 48,
          decoration: BoxDecoration(
            color: (active || hover) ? p.accentWash : Colors.transparent,
            borderRadius: BorderRadius.circular(24),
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

/// 把胶囊主体与正圆圆盘合并成同一条连续轮廓：圆盘任何时刻都保持正圆，
/// 绝不压扁拉长成椭圆；画布铺满整屏，左右鼓起绝不被裁切。推到边缘时胶囊端头
/// 圆心向圆盘靠拢、半径鼓到与圆盘相同，union 后端头弧与圆盘严密贴合；
/// 主题高亮直接在连体轮廓内绘制并顶满鼓包上下两端。
class _NavBumpPainter extends CustomPainter {
  final QPalette p;
  /// 圆盘在整屏坐标系中的圆心 X
  final double centerX;
  /// 胶囊在整屏坐标系中的左边缘（固有安全边距）
  final double offsetX;
  final double barHeight;
  final double bumpSize;
  /// 拖动瞬时速度（px/帧），只驱动胶囊内的渐隐尾流；静止时为 0
  final double flowVelocity;
  /// 拖到最左／最右时胶囊向屏幕边缘鼓起的距离
  final double edgeExtendLeft;
  final double edgeExtendRight;
  /// 左右端头挤压程度 0..1：0 为标准胶囊圆角，1 为完全贴合圆盘的同心大弧
  final double squeezeLeft;
  final double squeezeRight;
  const _NavBumpPainter({
    required this.p, required this.centerX, required this.offsetX,
    required this.barHeight, required this.bumpSize,
    this.flowVelocity = 0,
    this.edgeExtendLeft = 0, this.edgeExtendRight = 0,
    this.squeezeLeft = 0, this.squeezeRight = 0,
  });

  /// 恒定正圆圆盘：宽高严格相等，不随速度或位置变形
  Path _circle() => Path()
    ..addOval(Rect.fromCircle(
      center: Offset(centerX, bumpSize / 2),
      radius: bumpSize / 2,
    ));

  /// 胶囊左右边界（含边缘鼓起），始终在整屏画布内，绝不被内缩盒子平切
  double _left(Size size) => offsetX - edgeExtendLeft;
  double _right(Size size) => size.width - offsetX + edgeExtendRight;

  Path _merged(Size size) {
    final cy = size.height / 2;
    final rBar = barHeight / 2;
    final rBump = bumpSize / 2;
    final left = _left(size);
    final right = _right(size);
    final lR = rBar + (rBump - rBar) * squeezeLeft;
    final rR = rBar + (rBump - rBar) * squeezeRight;
    final lCxBase = left + rBar;
    final rCxBase = right - rBar;
    // 挤压到 1 时端头圆心与圆盘完全重合、半径相同，端头弧与圆盘无缝贴合
    final lCx = lCxBase + (centerX - lCxBase) * squeezeLeft;
    final rCx = rCxBase + (centerX - rCxBase) * squeezeRight;
    final span = (rCx - lCx).clamp(1.0, double.infinity);
    final bar = Path()
      ..moveTo(lCx, cy - lR)
      ..cubicTo(lCx + span * 0.2, cy - rBar,
          rCx - span * 0.2, cy - rBar,
          rCx, cy - rR)
      ..arcToPoint(Offset(rCx, cy + rR),
          radius: Radius.circular(rR), clockwise: true)
      ..cubicTo(rCx - span * 0.2, cy + rBar,
          lCx + span * 0.2, cy + rBar,
          lCx, cy + lR)
      ..arcToPoint(Offset(lCx, cy - lR),
          radius: Radius.circular(lR), clockwise: true)
      ..close();
    return Path.combine(PathOperation.union, bar, _circle());
  }

  @override
  void paint(Canvas canvas, Size size) {
    final path = _merged(size);
    final circle = _circle();
    final v = flowVelocity.clamp(-42.0, 42.0);
    final ratio = v.abs() / 42.0;
    final top = (size.height - barHeight) / 2;
    final left = _left(size);
    final right = _right(size);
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
    // 主题高亮裁在连体轮廓内：正圆上下顶满鼓包，流动尾流只留在胶囊主体高度内
    canvas.save();
    canvas.clipPath(path);
    canvas.drawPath(circle, Paint()..color = p.accentWash);
    if (ratio > 0.02) {
      canvas.save();
      canvas.clipRect(Rect.fromLTWH(left, top, right - left, barHeight));
      final tailCx = centerX - v * 1.6;
      final half = bumpSize * 1.1;
      final tailRect = Rect.fromLTRB(tailCx - half, top, tailCx + half, top + barHeight);
      final colors = v > 0
          ? [p.accentWash.withOpacity(0), p.accentWash.withOpacity(0.55 * ratio)]
          : [p.accentWash.withOpacity(0.55 * ratio), p.accentWash.withOpacity(0)];
      canvas.drawRect(tailRect, Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft, end: Alignment.centerRight, colors: colors,
        ).createShader(tailRect));
      canvas.restore();
    }
    canvas.restore();
    canvas.drawPath(path, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = p.dark ? p.glassRimHi.withOpacity(0.22) : p.glassRimHi.withOpacity(0.92));
  }

  @override
  bool shouldRepaint(covariant _NavBumpPainter old) =>
      old.centerX != centerX ||
      old.offsetX != offsetX ||
      old.p != p ||
      old.barHeight != barHeight ||
      old.bumpSize != bumpSize ||
      old.flowVelocity != flowVelocity ||
      old.edgeExtendLeft != edgeExtendLeft ||
      old.edgeExtendRight != edgeExtendRight ||
      old.squeezeLeft != squeezeLeft ||
      old.squeezeRight != squeezeRight;
}

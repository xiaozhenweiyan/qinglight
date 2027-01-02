import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'icons.dart';
import 'motion.dart';
import 'theme.dart';
import 'widgets.dart';

/// 液态玻璃绘制层：沿圆角轮廓流动的折射光边 + 按压涟漪。
/// 光边严格沿 RRect 描边绘制，随圆角自然转弯，绝不用矩形亮带硬裁，
/// 因此不会出现「边界出现在侧边而非角落」的切边。
class QLiquidPainter extends CustomPainter {
  final QPalette p;
  final bool solid;
  final double phase;
  final double press;
  final double ripple;
  final Offset? rippleAt;
  final double radius;
  final bool drawRim;
  final bool showHighlight;

  const QLiquidPainter({
    required this.p,
    required this.solid,
    required this.phase,
    required this.press,
    required this.ripple,
    this.rippleAt,
    this.radius = 999,
    this.drawRim = false,
    // 按钮高光特效已移除，默认不绘制任何流动亮边
    this.showHighlight = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final w = size.width, h = size.height;
    final r = math.min(radius, math.min(w, h) / 2);
    // 与按钮 / 容器外框使用完全相同的 RRect：起止边、圆角半径严格重合
    final outline = Path()..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(r)));

    // 基础描边与流动高光共用同一条轮廓，避免两层描边错位
    if (drawRim) {
      canvas.drawPath(outline, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = solid
            ? p.glassRimHi.withOpacity(0.42)
            : (p.dark ? p.glassRimHi.withOpacity(0.28) : p.glassRimHi.withOpacity(0.95)));
    }

    // 光斑沿轮廓水平扫过；渐变端点限制在按钮真实左右边界内，
    // 保证亮边的起止淡出永远落在按钮的起止边，不会在中间出现半截硬边。
    // 减少动态效果时只保留静态基础描边，不绘制任何流动高光。
    final cx = -0.25 * w + phase * 1.50 * w;
    final span = math.max(48.0, w * 0.32);
    final a = (((cx - span) / w) * 2 - 1).clamp(-1.0, 1.0);
    final b = (((cx + span) / w) * 2 - 1).clamp(-1.0, 1.0);
    final hi = Color.fromRGBO(255, 255, 255, solid ? 0.48 : (p.dark ? 0.72 : 0.96));
    if (showHighlight && b - a > 0.001) {
      // 单层 2px 亮边 shader：保留沿轮廓流动的可见高光，绘制成本减半
      canvas.drawPath(outline, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0 + press * 0.8
        ..shader = LinearGradient(
          begin: Alignment(a, 0), end: Alignment(b, 0),
          colors: [hi.withOpacity(0), hi.withOpacity(0.20), hi, hi.withOpacity(0.20), hi.withOpacity(0)],
          stops: const [0, 0.24, 0.5, 0.76, 1],
        ).createShader(rect));
    }

    // 按压涟漪：从触点扩散，给出明确的「点到了」反馈（仅在按下瞬间出现）
    if (ripple > 0 && ripple < 1 && rippleAt != null) {
      final rad = ripple * math.max(w, h) * 0.95;
      canvas.drawCircle(
        rippleAt!,
        rad,
        Paint()..color = Color.fromRGBO(255, 255, 255, (1 - ripple) * (solid ? 0.20 : 0.26)),
      );
    }
  }

  @override
  bool shouldRepaint(covariant QLiquidPainter old) =>
      old.p != p || old.solid != solid || old.phase != phase ||
      old.press != press || old.ripple != ripple || old.rippleAt != rippleAt ||
      old.radius != radius || old.drawRim != drawRim || old.showHighlight != showHighlight;
}

/// 玻璃按钮：所有按钮统一走这里，具备毛玻璃、流光、按压弹性、涟漪与轻触感。
class QGlassButton extends StatefulWidget {
  final String icon;
  final String text;
  final QPalette p;
  final bool solid;
  final double minWidth;
  final double height;
  final bool compact;
  final TextStyle? textStyle;
  final double iconSize;
  final double iconGap;
  final VoidCallback? onTap;
  const QGlassButton(this.icon, this.text, {
    Key? key, required this.p, this.solid = false, this.minWidth = 88,
    this.height = 44, this.compact = false, this.textStyle, this.onTap,
    this.iconSize = 17, this.iconGap = 8,
  }) : super(key: key);

  @override
  State<QGlassButton> createState() => _QGlassButtonState();
}

class _QGlassButtonState extends State<QGlassButton>
    with TickerProviderStateMixin {
  late final AnimationController _press;
  late final AnimationController _ripple;
  Offset? _touch;
  bool _down = false;

  /// 按钮高光特效已移除，流光恒不运行。
  bool get isFlowing => false;

  @override
  void initState() {
    super.initState();
    _press = AnimationController(vsync: this, duration: const Duration(milliseconds: 180));
    _ripple = AnimationController(vsync: this, duration: const Duration(milliseconds: 460));
  }

  @override
  void dispose() {
    _press.dispose();
    _ripple.dispose();
    super.dispose();
  }

  void _downAt(Offset local) {
    if (widget.onTap == null || QMotion.decorativeOff) return;
    _touch = local;
    _down = true;
    _press.forward();
  }

  void _up() {
    if (!_down) return;
    _down = false;
    _press.reverse();
    if (_touch != null) {
      _ripple
        ..reset()
        ..forward();
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    final reduced = QMotion.reduce.value;
    // 按钮内容只构建一次：流光时钟只驱动 CustomPaint 重绘，绝不重建文字与图标子树
    // 文字允许收缩省略，避免窄按钮或超长文案把 Row 撑爆（视觉外观不变）
    final content = Row(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
      SizedBox(width: widget.compact ? 10 : 16),
      QIcon(widget.icon, size: widget.iconSize,
        color: widget.solid ? p.accentOnFill : p.label,
        strokeWidth: 2),
      SizedBox(width: widget.iconGap),
      Text(widget.text,
        maxLines: 1, overflow: TextOverflow.ellipsis,
        style: (widget.textStyle ?? QType.btn)
            .copyWith(color: widget.solid ? p.accentOnFill : p.label)),
      SizedBox(width: widget.compact ? 10 : 16),
    ]);
    return AnimatedBuilder(
      animation: Listenable.merge([_press, _ripple]),
      child: content,
      builder: (context, child) {
        final scale = reduced ? 1.0 : (1 - 0.045 * _press.value);
        return Transform.scale(
          scale: scale,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => _downAt(d.localPosition),
            onTapUp: (_) => _up(),
            onTapCancel: _up,
            onTap: () {
              if (widget.onTap == null) return;
              // 去掉系统触感平台调用：点击后同一帧直接执行业务逻辑，不等待 Vibrator 服务
              widget.onTap!();
            },
            child: Container(
              constraints: BoxConstraints(minWidth: widget.minWidth, minHeight: widget.height),
              // 不设水平 padding：否则内层 ClipRRect 与流光画布会比按钮外框缩一圈，
              // 造成「光边起止点与按钮起止点对不上」。留白改由 Row 两侧承担。
              decoration: BoxDecoration(
                color: widget.solid
                    ? p.accentFill.withOpacity(0.86 + _press.value * 0.14)
                    : (p.dark
                        ? Colors.white.withOpacity(0.07 + _press.value * 0.06)
                        : Colors.white.withOpacity(0.58 + _press.value * 0.22)),
                borderRadius: BorderRadius.circular(999),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: Stack(alignment: Alignment.center, children: [
                  // 按钮直接使用半透明玻璃色 + 流光描边，避免每个按钮额外触发一次离屏模糊，
                  // 大幅降低大量按钮同时在屏时的合成开销
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: ValueListenableBuilder<double>(
                        valueListenable: QMotion.flow,
                        builder: (context, phase, _) => CustomPaint(
                          painter: QLiquidPainter(
                            p: p, solid: widget.solid,
                            phase: reduced ? 0.5 : phase,
                            press: _press.value, ripple: reduced ? 0 : _ripple.value,
                            rippleAt: _touch,
                            radius: 999, drawRim: true, showHighlight: false,
                          ),
                        ),
                      ),
                    ),
                  ),
                  child!,
                ]),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// 通用玻璃容器：卡片、分组、结果框、Tab Bar 共用。
/// animated=true 时玻璃表面的高光也会缓慢流动。
class QGlassSurface extends StatefulWidget {
  final Widget child;
  final QPalette p;
  final double blur;
  final BorderRadius borderRadius;
  final double opacity;
  final EdgeInsetsGeometry? margin;
  final List<BoxShadow>? shadows;
  final bool animated;
  /// 可选实底颜色：用于需要完全压住底层页面、避免内容穿透重叠的模态弹层。
  final Color? backgroundColor;
  /// 仅固定悬浮层开启低半径实时模糊；滚动列表里的卡片用半透材质模拟，
  /// 避免 Android 上十几个 BackdropFilter 同时触发 saveLayer 导致严重掉帧。
  final bool liveBlur;
  const QGlassSurface({
    Key? key, required this.child, required this.p,
    this.blur = 12, this.borderRadius = const BorderRadius.all(Radius.circular(10)),
    this.opacity = 0.80, this.margin, this.shadows, this.animated = false,
    this.liveBlur = false, this.backgroundColor,
  }) : super(key: key);

  @override
  State<QGlassSurface> createState() => _QGlassSurfaceState();
}

class _QGlassSurfaceState extends State<QGlassSurface> {
  /// 玻璃容器高光特效已移除，流光恒不运行。
  bool get isFlowing => false;

  @override
  Widget build(BuildContext context) => _buildSurface();

  Widget _buildSurface() {
    final p = widget.p;
    final flowing = isFlowing;
    return Container(
        margin: widget.margin,
        // 阴影始终在内容与玻璃层「之下」：深色下不会渗进卡片压暗文字
        decoration: BoxDecoration(
          borderRadius: widget.borderRadius,
          boxShadow: widget.shadows ?? [
            BoxShadow(color: p.glassEdge, blurRadius: 10, offset: const Offset(0, 2)),
          ],
        ),
        child: ClipRRect(
          borderRadius: widget.borderRadius,
          // 流光层放在 BackdropFilter 之外：模糊层永远静态，流光只重绘一层轻量 CustomPaint，
          // 不再每 200ms 触发一次 saveLayer 全层模糊合成（Android 掉帧主因之一）
          child: Stack(children: [
            widget.liveBlur
                ? RepaintBoundary(
                    child: ClipRect(
                      child: BackdropFilter(
                        filter: ImageFilter.blur(
                          sigmaX: math.min(2.0, widget.blur),
                          sigmaY: math.min(2.0, widget.blur),
                        ),
                        child: _surfaceBody(p),
                      ),
                    ),
                  )
                : _surfaceBody(p),
            // 高光特效已移除：不再为静态表面订阅全局流光时钟，避免无意义的逐帧重绘
            if (widget.animated && flowing)
              Positioned.fill(
                child: IgnorePointer(
                  child: RepaintBoundary(
                    child: ValueListenableBuilder<double>(
                      valueListenable: QMotion.flow,
                      builder: (context, phase, _) => CustomPaint(
                        painter: QLiquidPainter(
                          p: p, solid: false, phase: flowing ? phase : 0.5,
                          press: 0, ripple: 0,
                          radius: widget.borderRadius.topLeft.x,
                          showHighlight: false,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ]),
        ),
    );
  }

  Widget _surfaceBody(QPalette p) {
    return Container(
      decoration: BoxDecoration(
        color: widget.backgroundColor ?? (p.dark
            ? Color.fromRGBO(28, 28, 30, math.min(0.94, widget.opacity + 0.14))
            : Color.fromRGBO(247, 247, 250, widget.opacity)),
        borderRadius: widget.borderRadius,
        border: Border.all(
          color: p.dark ? p.glassRimHi.withOpacity(0.16) : p.glassRimHi.withOpacity(0.92),
          width: 0.7,
        ),
      ),
      child: Stack(children: [
        // 静态顶部柔光（同色透明，绝不发灰）
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter, end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withOpacity(p.dark ? 0.05 : 0.16),
                    Colors.white.withOpacity(0),
                  ],
                  stops: const [0, 0.24],
                ),
              ),
            ),
          ),
        ),
        widget.child,
      ]),
    );
  }
}

/// 轻量按压容器：给文字链接、列表行等提供玻璃高亮 + 弹性缩放 + 轻触感。
class QPressable extends StatefulWidget {
  final Widget child;
  final QPalette p;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final BorderRadius borderRadius;
  /// 纯图标按钮的长按名称提示：按住约 350ms 在按钮旁浮出纸感小签
  final String? hint;
  const QPressable({Key? key, required this.child, required this.p, this.onTap, this.onLongPress,
    this.borderRadius = const BorderRadius.all(Radius.circular(10)), this.hint}) : super(key: key);

  @override
  State<QPressable> createState() => _QPressableState();
}

class _QPressableState extends State<QPressable> {
  bool _down = false;
  Timer? _hintTimer;
  OverlayEntry? _hintEntry;

  void _hideHint() {
    _hintTimer?.cancel();
    _hintTimer = null;
    _hintEntry?.remove();
    _hintEntry = null;
  }

  void _showHint() {
    final label = widget.hint;
    if (label == null || label.isEmpty || !mounted || _hintEntry != null) return;
    if (context.findAncestorWidgetOfExactType<Overlay>() == null) return;
    final overlayState = Overlay.of(context);
    final box = context.findRenderObject() as RenderBox?;
    if (overlayState == null || box == null || !box.hasSize) return;
    final pos = box.localToGlobal(Offset.zero);
    final sz = box.size;
    final screen = MediaQuery.of(context).size;
    const halfW = 64.0;
    final left = (pos.dx + sz.width / 2 - halfW).clamp(8.0, (screen.width - halfW * 2).clamp(8.0, double.infinity));
    final top = pos.dy > 56 ? pos.dy - 34 : pos.dy + sz.height + 8;
    final p = widget.p;
    _hintEntry = OverlayEntry(builder: (_) => Positioned(
      left: left, top: top,
      child: IgnorePointer(child: Container(
        width: halfW * 2, height: 28,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: p.dark ? const Color(0xFF24252B) : const Color(0xFFF7F2E7),
          borderRadius: qPaperRadius(7),
          border: Border.all(color: p.hairlineStrong, width: 0.6),
          boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.16), blurRadius: 6, offset: const Offset(0, 2))],
        ),
        child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
          style: QType.sub.copyWith(color: p.label, fontSize: 12, fontWeight: FontWeight.w600)),
      )),
    ));
    overlayState.insert(_hintEntry!);
  }

  @override
  void dispose() {
    _hideHint();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduced = QMotion.reduce.value;
    // 原始指针层负责 350ms 名称签：TapGestureRecognizer 的 onTapDown 要等
    // 手势竞技胜出（约 500ms 长按超时）才回调，直接挂在那里会让提示偏慢。
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) {
        if (!mounted) return;
        if (!_down) setState(() => _down = true);
        _hintTimer?.cancel();
        if (widget.hint != null && widget.hint!.isNotEmpty) {
          _hintTimer = Timer(const Duration(milliseconds: 350), _showHint);
        }
      },
      onPointerUp: (_) {
        if (!mounted) return;
        if (_down) setState(() => _down = false);
        _hideHint();
      },
      onPointerCancel: (_) {
        if (!mounted) return;
        if (_down) setState(() => _down = false);
        _hideHint();
      },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onLongPressStart: (_) {
          if (widget.onLongPress != null) widget.onLongPress!();
          _hintTimer?.cancel();
          _hintTimer = null;
          if (widget.hint != null) _showHint();
        },
        onLongPressEnd: (_) => _hideHint(),
        onLongPressCancel: _hideHint,
        onTap: () {
          if (widget.onTap == null) return;
          _hideHint();
          // 工具格与列表行不触发系统触感调用：少一次平台通道往返，点击即时响应
          widget.onTap!();
        },
        // 按压同时给出轻缩放与底色变化：没有流光高光，但点击一眼能看见反馈
        child: AnimatedScale(
          scale: _down && !reduced ? 0.965 : 1.0,
          duration: reduced ? Duration.zero : const Duration(milliseconds: 90),
          curve: Curves.easeOut,
          child: AnimatedContainer(
            duration: reduced ? Duration.zero : const Duration(milliseconds: 90),
            curve: Curves.easeOut,
            decoration: BoxDecoration(
              borderRadius: widget.borderRadius,
              color: _down
                  ? (widget.p.dark ? Colors.white.withOpacity(0.20) : Colors.black.withOpacity(0.10))
                  : Colors.transparent,
            ),
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// 轻量玻璃 Toast：让复制、清除等无界面跳转的操作有明确反馈。
/// [icon] 为 null 时不显示图标（用于中性提示）；[iconColor] 可区分成功 / 警告 / 错误语义。
class QToast extends StatefulWidget {
  final String text;
  final QPalette p;
  final VoidCallback onDone;
  final bool top;
  final double? bottomOffset;
  final String? icon;
  final Color? iconColor;
  /// 可选操作（如「撤销」）；带操作时停留更久，给用户反应时间
  final String? actionText;
  final VoidCallback? onAction;
  const QToast(this.text, {Key? key, required this.p, required this.onDone,
    this.top = false, this.bottomOffset, this.icon = 'checkCircle', this.iconColor,
    this.actionText, this.onAction})
      : super(key: key);

  @override
  State<QToast> createState() => _QToastState();
}

class _QToastState extends State<QToast> with SingleTickerProviderStateMixin {
  AnimationController? _c;
  Timer? _timer;
  Duration get displayDuration => _c?.duration ?? Duration.zero;
  @override
  void initState() {
    super.initState();
    // 普通提示停留 2.05s；带「撤销」等操作时停留 4.2s，留出充足的点击时间
    final hold = widget.onAction != null
        ? const Duration(milliseconds: 4200)
        : const Duration(milliseconds: 2050);
    _c = AnimationController(vsync: this, duration: hold + const Duration(milliseconds: 150))
      ..forward();
    _c!.addStatusListener((s) {
      if (s == AnimationStatus.dismissed && mounted) widget.onDone();
    });
    _timer = Timer(hold, () {
      if (!mounted) return;
      _c!.reverse();
    });
  }
  @override
  void dispose() {
    _timer?.cancel();
    _c?.dispose();
    super.dispose();
  }

  Widget _card() => QGlassSurface(
    p: widget.p, blur: 18, opacity: 0.88, liveBlur: true,
    borderRadius: BorderRadius.circular(999),
    child: Semantics(
      liveRegion: true,
      label: widget.text,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (widget.icon != null) ...[
              QIcon(widget.icon!, size: 16,
                color: widget.iconColor ?? widget.p.accent, strokeWidth: 2),
              const SizedBox(width: 8),
            ],
            Flexible(child: Text(widget.text, maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: QType.subBold.copyWith(color: widget.p.label))),
            if (widget.actionText != null && widget.onAction != null) ...[
              const SizedBox(width: 10),
              QPressable(
                p: widget.p, borderRadius: BorderRadius.circular(999),
                onTap: () {
                  widget.onDone();
                  widget.onAction!();
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: Text(widget.actionText!,
                    style: QType.subBold.copyWith(color: widget.p.accent)),
                ),
              ),
            ],
          ]),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final edge = widget.top
        ? <String, double>{'top': 56 + mq.padding.top}
        : <String, double>{'bottom': (widget.bottomOffset ?? 176) + mq.padding.bottom};
    return AnimatedBuilder(
      animation: _c!,
      builder: (context, _) {
        final v = _c!.value < 0.2 ? _c!.value / 0.2 : (_c!.value > 0.85 ? (1 - _c!.value) / 0.15 : 1.0);
        return Positioned(
          left: 0, right: 0,
          top: edge['top'], bottom: edge['bottom'],
          child: Center(
            child: Opacity(
              opacity: v.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(0, (1 - v.clamp(0.0, 1.0)) * 10),
                child: _card(),
              ),
            ),
          ),
        );
      },
    );
  }
}

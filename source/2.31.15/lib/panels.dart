import 'package:flutter/material.dart';
import 'glass.dart';
import 'grid_bg.dart';
import 'icons.dart';
import 'motion.dart';
import 'registry.dart';
import 'theme.dart';

/// 工具详情页：从右往左滑入的全屏原生页面，像独立 App 一样拥有
/// 自己的玻璃标题栏、流动地形背景与内容区；支持右滑返回。
/// standalone 的工具由自身渲染完整 App 界面（例如随手记）。
class ToolSheet extends StatefulWidget {
  final QToolSpec tool;
  final String seed;
  final QPalette p;
  final VoidCallback onClose;
  final ValueChanged<String>? onToast;
  /// 由宿主注入的返回键询问：工具可注册自己的返回处理。
  final ValueChanged<bool Function()?>? onBackHandlerChanged;
  const ToolSheet({Key? key, required this.tool, required this.seed, required this.p,
    required this.onClose, this.onToast, this.onBackHandlerChanged}) : super(key: key);

  @override
  State<ToolSheet> createState() => _ToolSheetState();
}

class _ToolSheetState extends State<ToolSheet> with SingleTickerProviderStateMixin {
  late double _width;
  double _dragX = 0;
  late AnimationController _anim;

  @override
  void initState() {
    super.initState();
    _width = 0;
    // 150ms 快速从左至右滑入；由 AnimatedBuilder 只驱动 Transform，
    // 不再每帧 setState 重建整个工具页面（此前卡顿的主因之一）。
    _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 150))
      ..value = 0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _width = MediaQuery.of(context).size.width;
      _anim.forward(from: 0);
    });
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  void _close() {
    if (_width <= 0) {
      widget.onClose();
      return;
    }
    _anim
        .animateTo(0, duration: QMotion.ms(120), curve: Curves.easeInCubic)
        .whenComplete(() { if (mounted) widget.onClose(); });
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    final mq = MediaQuery.of(context);
    final ctx = ToolContext(
      p: p,
      seed: widget.seed,
      onToast: (text) => widget.onToast?.call(text),
      close: _close,
      setBackHandler: widget.onBackHandlerChanged,
    );
    return AnimatedBuilder(
      animation: _anim,
      child: Container(
        width: double.infinity,
        height: double.infinity,
        // 工具页必须有自己独立的背景：此前这里是 transparent，
        // 导致除随手记（standalone）以外的所有工具都直接盖在首页上，
        // 首页的目录列表、底部导航栏都会从工具内容下面透出来。
        child: Stack(children: [
          Positioned.fill(child: QGridBackground(p: p)),
          Column(children: [
            if (!widget.tool.standalone) _appBar(p, mq),
            Expanded(
              child: widget.tool.standalone
                  ? ToolPanel(tool: widget.tool, ctx: ctx)
                  : SingleChildScrollView(
                      padding: EdgeInsets.fromLTRB(24, 8, 24,
                          36 + mq.padding.bottom + mq.viewInsets.bottom),
                      child: ToolPanel(tool: widget.tool, ctx: ctx),
                    ),
            ),
          ]),
        ]),
      ),
      builder: (context, child) {
        final w = _width > 0 ? _width : 1000.0;
        return Transform.translate(
          offset: Offset((w * (1 - _anim.value)).clamp(0.0, w), 0),
          child: child,
        );
      },
    );
  }

  Widget _appBar(QPalette p, MediaQueryData mq) {
    final tool = widget.tool;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragStart: (_) {
        _anim.stop();
        _dragX = 0;
      },
      onHorizontalDragUpdate: (d) {
        _dragX += d.delta.dx;
        if (_dragX > 0 && _width > 0) {
          _anim.value = (1 - _dragX / _width).clamp(0.0, 1.0);
        }
      },
      onHorizontalDragEnd: (d) {
        if (_dragX > _width * 0.28 || (d.primaryVelocity ?? 0) > 550) {
          _close();
        } else {
          _anim.animateTo(1, duration: QMotion.ms(140), curve: Curves.easeOutCubic);
        }
      },
      child: Container(
        decoration: BoxDecoration(
          color: p.dark ? Colors.white.withOpacity(0.055) : Colors.white.withOpacity(0.64),
          border: Border(bottom: BorderSide(color: p.hairline, width: 0.8)),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, mq.padding.top + 8, 16, 8),
          child: SizedBox(height: 48, child: Row(children: [
            Tooltip(message: '返回工具列表',
              child: QPressable(
                key: const ValueKey('tool-back'),
                p: p, onTap: _close, borderRadius: BorderRadius.circular(999),
                child: Container(width: 34, height: 34,
                  decoration: BoxDecoration(color: p.field, borderRadius: BorderRadius.circular(999)),
                  child: Center(child: Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.rotationZ(3.14159265),
                    child: QIcon('chevRight', size: 17, color: p.label2, strokeWidth: 2.2),
                  ))),
              ),
            ),
            const SizedBox(width: 12),
            Container(width: 34, height: 34,
              decoration: BoxDecoration(
                color: p.accentWash, borderRadius: BorderRadius.circular(10),
              ),
              child: Center(child: QIcon(tool.icon, size: 18, color: p.accent, strokeWidth: 1.9))),
            const SizedBox(width: 10),
            Expanded(child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tool.name, style: QType.headline.copyWith(color: p.label), maxLines: 1, overflow: TextOverflow.ellipsis),
                Text('${tool.group} · ${tool.hint}',
                  style: QType.sub.copyWith(color: p.label2, fontSize: 11.5),
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            )),
            Tooltip(message: '完成并返回',
              child: QPressable(
                key: const ValueKey('tool-done'),
                p: p, onTap: _close, borderRadius: BorderRadius.circular(999),
                child: Container(width: 34, height: 34,
                  decoration: BoxDecoration(color: p.accentFill, borderRadius: BorderRadius.circular(999)),
                  child: Center(child: QIcon('checkmark', size: 16, color: p.accentOnFill, strokeWidth: 2.2))),
              ),
            ),
          ])),
        ),
      ),
    );
  }
}

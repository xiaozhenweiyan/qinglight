import 'package:flutter/material.dart';

/// 全局动效开关与共享流光时钟。
///
/// 「减少动态效果」开启后只关闭装饰性动效：
/// - 按钮 / 卡片的流动高光与轮廓光边
/// - 3D 网格背景流动
/// - 按钮按压涟漪与按压缩放
/// - 底部导航栏点击时的描边、滑块与子菜单弹出动效
///
/// 所有玻璃控件共用同一个低频流光时钟，避免几十个独立动画控制器同时占满主线程。
class QMotion {
  static final ValueNotifier<bool> reduce = ValueNotifier<bool>(false);
  static final ValueNotifier<double> flow = ValueNotifier<double>(0.5);

  static bool get reduced => reduce.value;

  /// 装饰性高光 / 流动 / 点击动效是否关闭。
  static bool get decorativeOff => reduce.value;

  /// 正常过渡时长：不受「减少动态效果」影响。
  static Duration ms(int milliseconds) => Duration(milliseconds: milliseconds);

  static Curve easeOut([Curve curve = Curves.easeOutCubic]) => curve;
}

/// 挂在应用树内的共享流光驱动器：单一控制器以约 15 帧推动所有玻璃控件，
/// 随应用销毁自动释放，不会遗留后台定时器。
class QFlowDriver extends StatefulWidget {
  final Widget child;
  const QFlowDriver({Key? key, required this.child}) : super(key: key);

  @override
  State<QFlowDriver> createState() => _QFlowDriverState();
}

class _QFlowDriverState extends State<QFlowDriver> with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  int _step = 0;
  static const int steps = 10;

  @override
  void initState() {
    super.initState();
    // 约 2 帧推动一次流光：视觉依旧柔和，空闲时几乎不占主线程
    _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 5000));
    _c.addListener(() {
      final next = (_c.value * steps).floor() % steps;
      if (next != _step) {
        _step = next;
        QMotion.flow.value = next / steps;
      }
    });
    if (!QMotion.reduce.value) _c.repeat();
  }

  @override
  void didUpdateWidget(covariant QFlowDriver old) {
    super.didUpdateWidget(old);
    if (QMotion.reduce.value && _c.isAnimating) {
      _c.stop();
      QMotion.flow.value = 0.5;
    } else if (!QMotion.reduce.value && !_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

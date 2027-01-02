import 'package:flutter/material.dart';

/// 全局动效开关。
///
/// 按钮高光与 3D 网格波浪特效已按要求彻底移除；
/// 「减少动态效果」仅控制按压涟漪、按压缩放与底部导航点击动效。
/// 共享流光时钟已停用，QMotion.flow 固定为 0.5。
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

/// 流光时钟已停用：按钮高光与网格波浪特效均已移除，不再驱动装饰性重绘。
class _QFlowDriverState extends State<QFlowDriver> {
  @override
  Widget build(BuildContext context) => widget.child;
}

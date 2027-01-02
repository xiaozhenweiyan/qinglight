import 'package:flutter/material.dart';
import 'glass.dart';
import 'icons.dart';
import 'motion.dart';
import 'theme.dart';
import 'update.dart';
import 'version.dart';
import 'widgets.dart';

/// 启动自动检测发现新版本时的选择弹窗。
/// 显示版本号与更新内容，由用户决定「立即更新」或「稍后更新」。
class UpdateChoiceDialog extends StatelessWidget {
  final UpdateInfo info;
  final QPalette p;
  final VoidCallback onUpdate;
  final VoidCallback onLater;

  const UpdateChoiceDialog({
    Key? key,
    required this.info,
    required this.p,
    required this.onUpdate,
    required this.onLater,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: DefaultTextStyle(
        style: TextStyle(
          color: p.label,
          decoration: TextDecoration.none,
          decorationColor: Colors.transparent,
        ),
        child: QGlassSurface(
        p: p,
        blur: 12,
        opacity: 1.0,
        liveBlur: false,
        backgroundColor: p.dark ? const Color(0xFF18181B) : const Color(0xFFFAFAFC),
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  QIcon('arrowClockwise', size: 22, color: p.accent, strokeWidth: 1.9),
                  const SizedBox(width: 10),
                  Text('发现新版本', style: QType.headline.copyWith(color: p.label)),
                ]),
                const SizedBox(height: 6),
                Text(info.versionName, style: QType.subBold.copyWith(color: p.accent)),
                const SizedBox(height: 14),
                Text('更新内容', style: QType.subBold.copyWith(color: p.label2)),
                const SizedBox(height: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 220),
                  child: Scrollbar(
                    thumbVisibility: true,
                    child: SingleChildScrollView(
                      child: SelectableText(
                        info.notes.isEmpty ? '问题修复与体验优化' : info.notes,
                        style: QType.sub.copyWith(color: p.label),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    QButton('clock', '稍后更新', p: p, minWidth: 104, onTap: onLater),
                    const SizedBox(width: 10),
                    QButton('arrowClockwise', '立即更新', p: p, solid: true, minWidth: 104, onTap: onUpdate),
                  ],
                ),
              ],
            ),
          ),
        ),
        ),
      ),
    );
  }
}

/// 弹出更新选择框，返回 true 表示用户选择立即更新。
Future<bool?> showUpdateChoiceDialog(
  BuildContext context, {
  required UpdateInfo info,
  required QPalette p,
}) {
  return showDialog<bool>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.black.withOpacity(0.72),
    builder: (_) => UpdateChoiceDialog(
      info: info,
      p: p,
      onUpdate: () => Navigator.of(context).pop(true),
      onLater: () => Navigator.of(context).pop(false),
    ),
  );
}

/// 手动「检查更新」单弹窗的四个阶段：检测中 / 发现新版 / 已是最新 / 检测失败。
/// 同一弹窗原地切换内容，连点多次也不会叠出多个弹窗。
class UpdateStatusDialog extends StatelessWidget {
  final QPalette p;
  final String phase;
  final UpdateInfo? info;
  final String? error;
  final VoidCallback onUpdate;
  final VoidCallback onLater;
  final VoidCallback onClose;
  final VoidCallback onRetry;

  const UpdateStatusDialog({
    Key? key,
    required this.p,
    required this.phase,
    this.info,
    this.error,
    required this.onUpdate,
    required this.onLater,
    required this.onClose,
    required this.onRetry,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      // 检测中不允许返回键把弹窗关掉，否则状态锁无法释放、检测完也无处展示结果
      onWillPop: () async => phase != 'checking',
      child: Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: DefaultTextStyle(
          style: TextStyle(
            color: p.label,
            decoration: TextDecoration.none,
            decorationColor: Colors.transparent,
          ),
          child: QGlassSurface(
            p: p,
            blur: 12,
            opacity: 1.0,
            liveBlur: false,
            backgroundColor: p.dark ? const Color(0xFF18181B) : const Color(0xFFFAFAFC),
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _header(),
                    const SizedBox(height: 18),
                    _actions(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header() {
    if (phase == 'checking') {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          SizedBox(width: 38, height: 38,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 2 * 3.141592653589793),
              duration: QMotion.ms(700),
              curve: Curves.easeInOut,
              builder: (_, angle, __) => Transform.rotate(
                angle: QMotion.reduce.value ? 0 : angle,
                child: Center(child: QIcon('arrowClockwise', size: 22,
                  color: p.accent, strokeWidth: 2.2)),
              ),
            )),
          const SizedBox(width: 10),
          Text('正在检查更新', style: QType.headline.copyWith(color: p.label)),
        ]),
        const SizedBox(height: 10),
        Text('正在连接更新服务器，马上就好…',
          style: QType.sub.copyWith(color: p.label2)),
      ]);
    }
    if (phase == 'latest') {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          QIcon('checkCircle', size: 22, color: p.success, strokeWidth: 2.2),
          const SizedBox(width: 10),
          Text('已是最新版本', style: QType.headline.copyWith(color: p.label)),
        ]),
        const SizedBox(height: 8),
        Text('当前 $appDisplayVersion ($appBuild)，无需更新',
          style: QType.sub.copyWith(color: p.label2)),
      ]);
    }
    if (phase == 'failed') {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          QIcon('infoCircle', size: 22, color: p.destructive, strokeWidth: 2.2),
          const SizedBox(width: 10),
          Text('检查更新失败', style: QType.headline.copyWith(color: p.label)),
        ]),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 180),
          child: SingleChildScrollView(
            child: Text(error ?? '请检查网络后重试',
              style: QType.sub.copyWith(color: p.label2)),
          ),
        ),
      ]);
    }
    final update = info;
    if (update == null) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        QIcon('arrowClockwise', size: 22, color: p.accent, strokeWidth: 2.2),
        const SizedBox(width: 10),
        Text('发现新版本', style: QType.headline.copyWith(color: p.label)),
      ]),
      const SizedBox(height: 6),
      Text(update.versionName, style: QType.subBold.copyWith(color: p.accent)),
      const SizedBox(height: 14),
      Text('更新内容', style: QType.subBold.copyWith(color: p.label2)),
      const SizedBox(height: 6),
      ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 220),
        child: Scrollbar(
          thumbVisibility: true,
          child: SingleChildScrollView(
            child: SelectableText(
              update.notes.isEmpty ? '问题修复与体验优化' : update.notes,
              style: QType.sub.copyWith(color: p.label),
            ),
          ),
        ),
      ),
    ]);
  }

  Widget _actions() {
    if (phase == 'checking') return const SizedBox.shrink();
    if (phase == 'latest') {
      return Row(mainAxisAlignment: MainAxisAlignment.end, children: [
        QButton('checkmark', '好', p: p, solid: true, minWidth: 96, onTap: onClose),
      ]);
    }
    if (phase == 'failed') {
      return Row(mainAxisAlignment: MainAxisAlignment.end, children: [
        QButton('xmark', '关闭', p: p, minWidth: 96, onTap: onClose),
        const SizedBox(width: 10),
        QButton('arrowClockwise', '重试', p: p, solid: true, minWidth: 96, onTap: onRetry),
      ]);
    }
    return Row(mainAxisAlignment: MainAxisAlignment.end, children: [
      QButton('clock', '稍后更新', p: p, minWidth: 104, onTap: onLater),
      const SizedBox(width: 10),
      QButton('arrowClockwise', '立即更新', p: p, solid: true, minWidth: 104, onTap: onUpdate),
    ]);
  }
}

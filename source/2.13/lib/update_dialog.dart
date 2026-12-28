import 'package:flutter/material.dart';
import 'glass.dart';
import 'icons.dart';
import 'theme.dart';
import 'update.dart';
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
      child: QGlassSurface(
        p: p,
        blur: 20,
        opacity: 0.96,
        liveBlur: true,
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
    builder: (_) => UpdateChoiceDialog(
      info: info,
      p: p,
      onUpdate: () => Navigator.of(context).pop(true),
      onLater: () => Navigator.of(context).pop(false),
    ),
  );
}

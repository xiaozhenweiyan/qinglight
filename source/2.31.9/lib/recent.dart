import 'package:flutter/material.dart';
import 'registry.dart';
import 'theme.dart';
import 'tools.dart';
import 'widgets.dart';

/// 「最近」子节点：集中展示工具使用记录，与「工具」首页严格分离。
class RecentPage extends StatelessWidget {
  final QPalette p;
  final List<Map<String, dynamic>> log;
  final ValueChanged<String> onOpenTool;
  final VoidCallback onClearLog;
  final VoidCallback? onGoTools;
  final double bottomPadding;
  const RecentPage({
    Key? key, required this.p, required this.log, required this.onOpenTool,
    required this.onClearLog, this.onGoTools, this.bottomPadding = 150,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return ListView(
      key: const ValueKey('recent'),
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomPadding),
      children: [
        SectionHead('最近使用',
          actionLabel: log.isEmpty ? null : '清除',
          onAction: log.isEmpty ? null : onClearLog,
          p: p),
        Group(p: p, child: log.isEmpty
            ? EmptyState('recent', '还没有使用记录', '用过的工具会按时间留在这里',
                buttonText: onGoTools != null ? '去逛逛工具' : null,
                onButton: onGoTools, p: p)
            : Column(children: [
                for (int i = 0; i < log.length; i++) ...[
                  if (i > 0) RowDivider(p),
                  _RecentLine(item: log[i], p: p, onTap: onOpenTool),
                ],
              ])),
      ],
    );
  }
}

class _RecentLine extends StatelessWidget {
  final Map<String, dynamic> item;
  final QPalette p;
  final ValueChanged<String> onTap;
  const _RecentLine({Key? key, required this.item, required this.p, required this.onTap})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final id = item['id'] as String? ?? '';
    final t = toolRegistry.byId(id);
    final ts = item['at'] is int ? item['at'] as int : 0;
    final time = fmtTime(DateTime.fromMillisecondsSinceEpoch(ts));
    return ToolRow(tool: t, meta: time, showHint: false, p: p, onTap: () => onTap(t.id));
  }
}

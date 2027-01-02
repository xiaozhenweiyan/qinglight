import 'package:flutter/material.dart';
import 'account.dart';
import 'align.dart';
import 'avatar.dart';
import 'glass.dart';
import 'icons.dart';
import 'layout.dart';
import 'theme.dart';
import 'version.dart';
import 'widgets.dart';

/// 设置页：Telegram 式「居中资料头 → 多组圆角卡片 → 彩色圆角方形图标行 → 底部版本行」。
/// 视觉沿用轻light 居中排版与自动角色配色；所有文字走 [QAlign] 居中。
class SettingsPage extends StatefulWidget {
  final QPalette p;
  final bool dark;
  final int darkMode;
  final bool reduce;
  final bool updating;
  final String accentId;
  final String layout;
  final int toolCount;
  final ValueChanged<int> onPickDarkMode;
  final VoidCallback onToggleReduce;
  final VoidCallback onPickAccent;
  final VoidCallback onPickLayout;
  final VoidCallback onClearLog;
  final VoidCallback onCheckUpdate;
  final VoidCallback onOpenAccount;
  const SettingsPage({
    Key? key,
    required this.p,
    required this.dark,
    required this.darkMode,
    required this.reduce,
    required this.updating,
    required this.accentId,
    required this.layout,
    required this.toolCount,
    required this.onPickDarkMode,
    required this.onToggleReduce,
    required this.onPickAccent,
    required this.onPickLayout,
    required this.onClearLog,
    required this.onCheckUpdate,
    required this.onOpenAccount,
  }) : super(key: key);

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  QPalette get p => widget.p;

  /// 自动配色下按功能角色取协调色；其他配色时统一回到主题强调色。
  Color _tone(String role) => qRoleTone(p, widget.accentId, role);
  Color _wash(String role) => qRoleWash(p, widget.accentId, role);

  @override
  Widget build(BuildContext context) {
    return QAlign.scope(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 178),
        children: [
          // 顶部左右角快捷入口（对应 Telegram 设置页左上、右上圆钮）
          Row(children: [
            QPressable(p: p, borderRadius: BorderRadius.circular(999),
              onTap: widget.onPickLayout,
              child: Container(width: 40, height: 40,
                decoration: BoxDecoration(
                  color: _wash('sky'),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: p.hairline, width: 0.5)),
                child: Center(child: QIcon('squares', size: 19,
                  color: qToneIcon(p, _tone('sky')), strokeWidth: 2.2)))),
            const Spacer(),
            QPressable(p: p, borderRadius: BorderRadius.circular(999),
              onTap: widget.onPickAccent,
              child: Container(width: 40, height: 40,
                decoration: BoxDecoration(
                  color: _wash('plum'),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: p.hairline, width: 0.5)),
                child: Center(child: QIcon('dots', size: 19,
                  color: qToneIcon(p, _tone('plum')), strokeWidth: 2.4)))),
          ]),
          const SizedBox(height: 10),
          // 居中资料头（点击进账号登录 / 注册 / 资料编辑）
          ValueListenableBuilder<QAccount?>(
            valueListenable: AccountStore.current,
            builder: (context, acc, _) => QPressable(
              p: p, key: const ValueKey('settings-profile-head'),
              borderRadius: BorderRadius.circular(18), onTap: widget.onOpenAccount,
              child: Column(children: [
                Container(
                  width: 84, height: 84,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _wash('primary'),
                    border: Border.all(color: p.hairlineStrong.withOpacity(0.5), width: 0.7),
                    boxShadow: [BoxShadow(color: _tone('primary').withOpacity(0.10), blurRadius: 18, offset: const Offset(0, 5))],
                  ),
                  child: Center(child: QAvatarImage.circle(
                    acc?.avatarImage, size: 84,
                    fallback: QIcon(acc?.avatar ?? 'atom', size: 36,
                      color: qToneIcon(p, _tone('primary')), strokeWidth: 2.0),
                  )),
                ),
                const SizedBox(height: 12),
                QAlign.text(acc?.nickname ?? '轻light',
                  style: QType.headline.copyWith(color: p.label, fontSize: 24, height: 30 / 24, letterSpacing: -0.5)),
                const SizedBox(height: 3),
                QAlign.text(acc == null ? '登录 / 注册' : '@${acc.username}',
                  style: QType.sub.copyWith(color: p.label2, fontSize: 13.5)),
              ]),
            ),
          ),
          const SizedBox(height: 20),
          // 第一组：账号与外观
          _groupCard([
            _tileRow('user', '账号', 'pine',
              subtitle: accSubtitle(), onTap: widget.onOpenAccount, chevron: true,
              tileKey: const ValueKey('settings-open-account')),
            _tileRow('sun', '外观模式', 'wheat',
              subtitle: const ['跟随系统', '浅色', '深色'][widget.darkMode],
              onTap: () => widget.onPickDarkMode((widget.darkMode + 1) % 3), chevron: true),
            _tileRow('paintbrush', '主题颜色', 'plum',
              subtitle: widget.accentId == 'custom' ? '自定义' : qAccentById(widget.accentId).name,
              onTap: widget.onPickAccent, chevron: true),
            _tileRow('squares', '工具排列', 'sky',
              subtitle: layoutLabel(widget.layout),
              onTap: widget.onPickLayout, chevron: true),
            _tileRow('bolt', '减少动态效果', 'coral',
              subtitle: widget.reduce ? '已开启' : '已关闭',
              trailing: QAlignSwitch(widget.reduce, onTap: widget.onToggleReduce, p: p),
              onTap: widget.onToggleReduce),
          ]),
          const SizedBox(height: 12),
          // 第二组：数据与更新
          _groupCard([
            _tileRow('arrowClockwise', '检查更新', 'pine',
              subtitle: widget.updating ? '下载中…' : null,
              onTap: widget.onCheckUpdate, chevron: true),
            _tileRow('trash', '清除使用记录', 'coral',
              destructive: true, onTap: widget.onClearLog, chevron: true),
          ]),
          const SizedBox(height: 12),
          // 第三组：版本与工具
          _groupCard([
            _tileRow('infoCircle', '版本', 'primary',
              subtitle: '$appDisplayVersion ($appBuild)'),
            _tileRow('checkCircle', '工具', 'wheat',
              subtitle: '${widget.toolCount} 个'),
          ]),
          const SizedBox(height: 22),
          QAlign.text('轻light 客户端 · $appVersion',
            style: QType.sub.copyWith(color: p.label3, fontSize: 12)),
        ],
      ),
    );
  }

  String accSubtitle() {
    final acc = AccountStore.current.value;
    return acc == null ? '登录 / 注册' : '@${acc.username}';
  }

  Widget _groupCard(List<Widget> children) {
    return QAlign.card(p: p, child: Column(children: [
      for (int i = 0; i < children.length; i++) ...[
        if (i > 0) Divider(height: 0.8, thickness: 0.8, color: p.hairline, indent: 60, endIndent: 16),
        children[i],
      ],
    ]));
  }

  /// Telegram 式彩色圆角方形图标行：左右槽等宽，标题严格居中，带按压反馈。
  Widget _tileRow(String icon, String title, String role, {
    String? subtitle,
    Widget? trailing,
    bool chevron = false,
    bool destructive = false,
    VoidCallback? onTap,
    Key? tileKey,
  }) {
    final tone = destructive ? p.destructive : _tone(role);
    final wash = destructive ? p.destructive.withOpacity(0.16) : _wash(role);
    final iconColor = destructive ? p.destructive : qToneIcon(p, tone);
    final content = Container(
      key: onTap == null ? tileKey : null,
      height: 62,
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
      child: Row(children: [
        SizedBox(width: 54, child: Center(
          child: Container(
            width: 36, height: 36,
            decoration: BoxDecoration(
              color: wash,
              borderRadius: qSoftRadius(11),
              border: Border.all(color: tone.withOpacity(p.dark ? 0.34 : 0.24), width: 0.8),
            ),
            child: Center(child: QIcon(icon, size: 19, color: iconColor, strokeWidth: 2.2)),
          ),
        )),
        Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          QAlign.text(title, style: QType.body.copyWith(
            color: destructive ? p.destructive : p.label, fontSize: 14.5)),
          if (subtitle != null && subtitle.isNotEmpty) ...[
            const SizedBox(height: 2),
            QAlign.text(subtitle, style: QType.sub.copyWith(color: p.label2, fontSize: 11.5)),
          ],
        ])),
        SizedBox(width: 54, child: Align(
          alignment: Alignment.centerRight,
          child: trailing ?? (chevron
              ? QIcon('chevRight', size: 16, color: p.chevron, strokeWidth: 2.1)
              : null),
        )),
      ]),
    );
    return onTap == null
        ? content
        : QPressable(p: p, key: tileKey, borderRadius: qSoftRadius(14), onTap: onTap, child: content);
  }
}

import 'package:flutter/material.dart';
import 'account.dart';
import 'align.dart';
import 'avatar.dart';
import 'glass.dart';
import 'icons.dart';
import 'layout.dart';
import 'theme.dart';
import 'version.dart';

/// 设置页：只参考 Telegram 的「居中资料头 → 三张快捷卡 → 信息卡 → 分段切换 → 分组设置行」排布，
/// 视觉完全沿用轻light 毛玻璃与主题色；所有文字通过 [QAlign] 自动居中对齐。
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
  int _segment = 0;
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
          // 顶部左右角快捷入口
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
          const SizedBox(height: 12),
          // 居中资料头（点击可进入账号登录 / 注册 / 资料编辑）
          ValueListenableBuilder<QAccount?>(
            valueListenable: AccountStore.current,
            builder: (context, acc, _) => QPressable(
              p: p, borderRadius: BorderRadius.circular(18), onTap: widget.onOpenAccount,
              child: Column(children: [
                Container(
                  width: 76, height: 76,
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _wash('primary'),
                    border: Border.all(color: p.hairlineStrong.withOpacity(0.5), width: 0.7),
                    boxShadow: [BoxShadow(color: _tone('primary').withOpacity(0.10), blurRadius: 18, offset: const Offset(0, 5))],
                  ),
                  child: Center(child: QAvatarImage.circle(
                    acc?.avatarImage, size: 76,
                    fallback: QIcon(acc?.avatar ?? 'atom', size: 34,
                      color: qToneIcon(p, _tone('primary')), strokeWidth: 2.0),
                  )),
                ),
                const SizedBox(height: 14),
                QAlign.text(acc?.nickname ?? '轻light',
                  style: QType.headline.copyWith(color: p.label, fontSize: 24, height: 30 / 24, letterSpacing: -0.5)),
                const SizedBox(height: 4),
                QAlign.text(acc == null ? '登录 / 注册' : '@${acc.username}',
                  style: QType.sub.copyWith(color: p.label2, fontSize: 13.5)),
              ]),
            ),
          ),
          const SizedBox(height: 24),
          Row(children: [
            Expanded(child: _actionCard('paintbrush', '主题颜色', widget.onPickAccent, role: 'plum')),
            const SizedBox(width: 10),
            Expanded(child: _actionCard('squares', '工具排列', widget.onPickLayout, role: 'sky')),
            const SizedBox(width: 10),
            Expanded(child: _actionCard(
              widget.darkMode == 0 ? 'sun' : (widget.dark ? 'moon' : 'sun'),
              '外观模式',
              () => widget.onPickDarkMode((widget.darkMode + 1) % 3),
              role: 'wheat',
            )),
          ]),
          const SizedBox(height: 20),
          _infoCard(),
          const SizedBox(height: 20),
          QAlign.segmented(p: p, labels: const ['偏好', '数据', '关于'],
            selected: _segment, onSelect: (i) => setState(() => _segment = i)),
          const SizedBox(height: 18),
          if (_segment == 0) _preferences(),
          if (_segment == 1) _dataSection(),
          if (_segment == 2) _aboutSection(),
        ],
      ),
    );
  }

  Widget _actionCard(String icon, String label, VoidCallback onTap, {String role = 'primary'}) {
    return QPressable(
      p: p, borderRadius: BorderRadius.circular(14), onTap: onTap,
      child: QGlassSurface(
        p: p, blur: 12, opacity: 0.78,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(
          height: 84,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Container(
              width: 40, height: 40,
              decoration: BoxDecoration(
                color: _wash(role),
                borderRadius: BorderRadius.circular(13)),
              child: Center(child: QIcon(icon, size: 21,
                color: qToneIcon(p, _tone(role)), strokeWidth: 2.2)),
            ),
            const SizedBox(height: 8),
            QAlign.text(label, style: QType.sub.copyWith(color: p.label, fontSize: 13.5, fontWeight: FontWeight.w500)),
          ]),
        ),
      ),
    );
  }

  Widget _infoCard() {
    return QAlign.card(p: p, child: Column(children: [
      _infoRow('$appDisplayVersion ($appBuild)', '版本', null),
      Divider(height: 0.5, thickness: 0.5, color: p.hairline, indent: 16, endIndent: 16),
      _infoRow(widget.updating ? '下载中…' : '', '检查更新', widget.onCheckUpdate, role: 'pine'),
    ]));
  }

  Widget _infoRow(String value, String label, VoidCallback? onTap, {String? role}) {
    final tint = role == null ? null : _tone(role);
    final content = Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Stack(alignment: Alignment.center, children: [
        Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
          if (value.isNotEmpty) ...[
            QAlign.text(value, style: QType.body.copyWith(color: p.label, fontSize: 19, fontWeight: FontWeight.w400)),
            const SizedBox(height: 4),
          ],
          QAlign.text(label, style: QType.sub.copyWith(
            color: tint != null ? qToneIcon(p, tint) : p.label2,
            fontSize: 12.5, fontWeight: tint != null ? FontWeight.w500 : FontWeight.w400)),
        ]),
        if (onTap != null)
          Positioned(right: 0, child: QIcon('chevRight', size: 16,
            color: tint ?? p.chevron, strokeWidth: 2.2)),
      ]),
    );
    return onTap == null
        ? content
        : QPressable(p: p, borderRadius: BorderRadius.circular(14), onTap: onTap, child: content);
  }

  Widget _groupCard(List<Widget> children) {
    return QAlign.card(p: p, child: Column(children: [
      for (int i = 0; i < children.length; i++) ...[
        if (i > 0) Divider(height: 0.5, thickness: 0.5, color: p.hairline, indent: 58),
        children[i],
      ],
    ]));
  }

  Widget _preferences() {
    return _groupCard([
      QAlign.row(p: p, icon: 'user', title: '账号', tone: _tone('pine'),
        onTap: widget.onOpenAccount, chevron: true),
      Divider(height: 0.5, thickness: 0.5, color: p.hairline, indent: 58),
      QAlign.row(p: p, icon: 'sun', title: '外观模式', tone: _tone('wheat'),
        subtitle: const ['跟随系统', '浅色', '深色'][widget.darkMode],
        onTap: () => widget.onPickDarkMode((widget.darkMode + 1) % 3), chevron: true),
      QAlign.row(p: p, icon: 'bolt', title: '减少动态效果', tone: _tone('coral'),
        subtitle: widget.reduce ? '已开启' : '已关闭',
        trailing: QAlignSwitch(widget.reduce, onTap: widget.onToggleReduce, p: p),
        onTap: widget.onToggleReduce),
      QAlign.row(p: p, icon: 'paintbrush', title: '主题颜色', tone: _tone('plum'),
        subtitle: widget.accentId == 'custom' ? '自定义' : qAccentById(widget.accentId).name,
        onTap: widget.onPickAccent, chevron: true),
      QAlign.row(p: p, icon: 'squares', title: '工具排列', tone: _tone('sky'),
        subtitle: layoutLabel(widget.layout),
        onTap: widget.onPickLayout, chevron: true),
    ]);
  }

  Widget _dataSection() {
    return _groupCard([
      QAlign.row(p: p, icon: 'trash', title: '清除使用记录',
        destructive: true, onTap: widget.onClearLog, chevron: true),
    ]);
  }

  Widget _aboutSection() {
    return _groupCard([
      QAlign.row(p: p, icon: 'infoCircle', title: '版本', tone: _tone('primary'),
        subtitle: '$appDisplayVersion ($appBuild)'),
      QAlign.row(p: p, icon: 'arrowClockwise', title: '检查更新', tone: _tone('pine'),
        subtitle: widget.updating ? '下载中…' : null,
        onTap: widget.onCheckUpdate, chevron: true),
      QAlign.row(p: p, icon: 'checkCircle', title: '工具', tone: _tone('wheat'),
        subtitle: '${widget.toolCount} 个'),
    ]);
  }
}

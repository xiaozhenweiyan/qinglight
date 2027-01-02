import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'account.dart';
import 'align.dart';
import 'avatar.dart';
import 'glass.dart';
import 'grid_bg.dart';
import 'icons.dart';
import 'layout.dart';
import 'theme.dart';
import 'version.dart';
import 'widgets.dart';

/// 开发者反馈邮箱：在设置「关于」与「反馈邮箱」中展示并支持一键复制。
const String feedbackEmail = 'xiaozhen.weiyan@gmail.com';

/// 设置页：Telegram 式「居中标题与资料头 → 多组圆角卡片 → 彩色圆角方形图标行 → 底部版本行」。
/// 2.31.11：背景铺夜空山景后叠加一层柔和蒙版（只压背景、不模糊 UI），
/// 新增「关于」与反馈邮箱入口，并同步显示网格对齐设置。
/// 视觉沿用轻light 居中排版与自动角色配色；所有文字走 [QAlign] 居中。
class SettingsPage extends StatefulWidget {
  final QPalette p;
  final bool dark;
  final int darkMode;
  final bool reduce;
  final bool updating;
  final String accentId;
  final String layout;
  final String gridAlign;
  final int toolCount;
  final ValueChanged<int> onPickDarkMode;
  final VoidCallback onToggleReduce;
  final VoidCallback onPickAccent;
  final VoidCallback onPickLayout;
  final VoidCallback onClearLog;
  final VoidCallback onCheckUpdate;
  final VoidCallback onOpenAccount;
  final ValueChanged<String> onToast;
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
    required this.onToast,
    this.gridAlign = gridAlignCenter,
  }) : super(key: key);

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _aboutOpen = false;
  QPalette get p => widget.p;

  /// 自动配色下按功能角色取协调色；其他配色时统一回到主题强调色。
  Color _tone(String role) => qRoleTone(p, widget.accentId, role);
  Color _wash(String role) => qRoleWash(p, widget.accentId, role);

  @override
  Widget build(BuildContext context) {
    return QAlign.scope(
      child: Stack(children: [
        // 背景加蒙版：夜空山景原图之上压一层柔和半透明遮罩，
        // 绝不使用 BackdropFilter / ImageFiltered，卡片文字与按钮始终锐利。
        Positioned.fill(child: ColoredBox(color: p.bg)),
        Positioned.fill(child: DecoratedBox(
          key: const ValueKey('settings-backdrop-image'),
          decoration: const BoxDecoration(
            image: DecorationImage(
              image: AssetImage(qBackdropAsset),
              fit: BoxFit.cover,
              alignment: Alignment.center,
            ),
          ),
        )),
        Positioned.fill(child: ColoredBox(
          key: const ValueKey('settings-backdrop-veil'),
          color: p.dark ? const Color(0x990B0D12) : const Color(0xA6FFFFFF),
        )),
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 178),
          children: [
            // Telegram 式居中顶栏 + 左右圆形快捷入口
            QAlign.pageTitle('设置', p: p,
              leading: QPressable(p: p, borderRadius: BorderRadius.circular(999),
                onTap: widget.onPickLayout,
                child: Container(width: 40, height: 40,
                  decoration: BoxDecoration(
                    color: _wash('sky'),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: p.hairline, width: 0.5)),
                  child: Center(child: QIcon('squares', size: 19,
                    color: qToneIcon(p, _tone('sky')), strokeWidth: 2.2)))),
              trailing: QPressable(p: p, borderRadius: BorderRadius.circular(999),
                onTap: widget.onPickAccent,
                child: Container(width: 40, height: 40,
                  decoration: BoxDecoration(
                    color: _wash('plum'),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: p.hairline, width: 0.5)),
                  child: Center(child: QIcon('dots', size: 19,
                    color: qToneIcon(p, _tone('plum')), strokeWidth: 2.4)))),
            ),
            const SizedBox(height: 8),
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
                subtitle: layoutSummary(widget.layout, widget.gridAlign),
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
            // 第三组：关于、版本与反馈
            _groupCard([
              _tileRow('infoCircle', '关于', 'primary',
                subtitle: '版本信息与意见反馈',
                onTap: () => setState(() => _aboutOpen = true), chevron: true,
                tileKey: const ValueKey('settings-about')),
              _tileRow('checkCircle', '版本', 'wheat',
                subtitle: '$appDisplayVersion ($appBuild)'),
              _tileRow('checkList', '工具', 'sky',
                subtitle: '${widget.toolCount} 个'),
              _tileRow('chat', '反馈邮箱', 'pine',
                subtitle: feedbackEmail,
                onTap: () async {
                  widget.onToast('已复制反馈邮箱');
                  await Clipboard.setData(const ClipboardData(text: feedbackEmail));
                }, chevron: true,
                tileKey: const ValueKey('settings-feedback-email')),
            ]),
            const SizedBox(height: 22),
            QAlign.text('轻light 客户端 · $appVersion',
              style: QType.sub.copyWith(color: p.label3, fontSize: 12)),
          ],
        ),
        if (_aboutOpen) Positioned.fill(child: _aboutLayer()),
      ]),
    );
  }

  /// 「关于」弹层：展示版本、工具数与反馈邮箱，支持一键复制邮箱。
  Widget _aboutLayer() {
    void close() { if (mounted) setState(() => _aboutOpen = false); }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: close,
      child: Container(
        color: Colors.black.withOpacity(0.68),
        alignment: Alignment.center,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: GestureDetector(
            onTap: () {},
            child: DefaultTextStyle(
              style: TextStyle(
                color: p.label,
                decoration: TextDecoration.none,
                decorationColor: Colors.transparent,
              ),
              child: QGlassSurface(
                key: const ValueKey('settings-about-card'),
                p: p, blur: 12, opacity: 1.0, liveBlur: false,
                backgroundColor: p.dark ? const Color(0xFF111114) : const Color(0xFFEAEAEF),
                borderRadius: BorderRadius.circular(22),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const SizedBox(height: 22),
                  Container(
                    width: 58, height: 58,
                    decoration: BoxDecoration(
                      color: _wash('primary'), shape: BoxShape.circle,
                      border: Border.all(color: p.hairlineStrong.withOpacity(0.5), width: 0.7)),
                    child: Center(child: QIcon('atom', size: 28,
                      color: qToneIcon(p, _tone('primary')), strokeWidth: 2.0)),
                  ),
                  const SizedBox(height: 10),
                  QAlign.text('轻light', style: QType.headline.copyWith(
                    color: p.label, fontSize: 22, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  QAlign.text('$appDisplayVersion ($appBuild)', style: QType.sub.copyWith(
                    color: p.label2, fontSize: 13)),
                  const SizedBox(height: 4),
                  QAlign.text('内置 ${widget.toolCount} 个工具 · 本地原生运行',
                    style: QType.sub.copyWith(color: p.label3, fontSize: 12)),
                  const SizedBox(height: 16),
                  QInkDivider(p),
                  const SizedBox(height: 14),
                  QAlign.text('意见与建议请发邮件至', style: QType.sub.copyWith(
                    color: p.label2, fontSize: 12.5)),
                  const SizedBox(height: 6),
                  QPressable(
                    p: p, borderRadius: BorderRadius.circular(10),
                    onTap: () async {
                      widget.onToast('已复制反馈邮箱');
                      await Clipboard.setData(const ClipboardData(text: feedbackEmail));
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        QIcon('chat', size: 14, color: p.accent, strokeWidth: 2),
                        const SizedBox(width: 6),
                        Text(feedbackEmail, textAlign: TextAlign.center,
                          style: QType.mono.copyWith(color: p.accent, fontSize: 13.5,
                            decoration: TextDecoration.none)),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
                    child: SizedBox(width: double.infinity,
                      child: QGlassButton('checkmark', '完成', p: p, solid: true,
                        minWidth: 0, height: 44, onTap: close)),
                  ),
                ]),
              ),
            ),
          ),
        ),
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

import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'account.dart';
import 'avatar.dart';
import 'align.dart';
import 'glass.dart';
import 'grid_bg.dart' show qBackdropAsset;
import 'icons.dart';
import 'layout.dart';
import 'theme.dart';
import 'version.dart';
import 'widgets.dart';

/// 轻light 账号页：登录 / 注册 / 头像昵称简介编辑。
/// 像独立 App 一样从右侧滑入，逐层返回可关闭。
class AccountPage extends StatefulWidget {
  final QPalette p;
  final ValueChanged<String> onToast;
  final VoidCallback onClose;
  /// 个人页内的「设置」入口：与底部导航「设置」指向同一个设置页
  final VoidCallback onOpenSettings;
  /// 作为底部导航页面常驻时，留出悬浮导航栏高度；作为独立滑入层时用默认 60
  final double bottomPadding;
  /// 版本号与检查更新入口：个人页与设置页都能直接检查更新
  final String displayVersion;
  final int buildNumber;
  final VoidCallback onCheckUpdate;
  const AccountPage({Key? key, required this.p, required this.onToast, required this.onClose,
    required this.onOpenSettings, required this.onCheckUpdate,
    this.displayVersion = appDisplayVersion, this.buildNumber = appBuild,
    this.bottomPadding = 60})
      : super(key: key);

  @override
  State<AccountPage> createState() => _AccountPageState();
}

class _AccountPageState extends State<AccountPage> with SingleTickerProviderStateMixin {
  final TextEditingController _user = TextEditingController();
  final TextEditingController _pass = TextEditingController();
  final TextEditingController _nick = TextEditingController();
  final TextEditingController _bio = TextEditingController();
  int _mode = 0; // 0 登录 / 1 注册
  bool _editing = false;
  String _error = '';
  QPalette get p => widget.p;

  @override
  void initState() {
    super.initState();
    _nick.addListener(() { if (mounted) setState(() {}); });
    _bio.addListener(() { if (mounted) setState(() {}); });
  }

  @override
  void dispose() {
    _user.dispose();
    _pass.dispose();
    _nick.dispose();
    _bio.dispose();
    super.dispose();
  }

  void _submit() {
    final u = _user.text.trim();
    final pw = _pass.text;
    final err = AccountStore.validateUsername(u) ?? AccountStore.validatePassword(pw);
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    final acc = _mode == 0
        ? AccountStore.login(username: u, password: pw)
        : AccountStore.register(username: u, password: pw, nickname: _nick.text);
    if (acc == null) {
      setState(() => _error = _mode == 0 ? '用户名或密码不正确' : '该用户名已被注册');
      return;
    }
    setState(() {
      _error = '';
      _pass.clear();
      _editing = false;
    });
    widget.onToast(_mode == 0 ? '欢迎回来，${acc.nickname}' : '账号已创建，${acc.nickname}');
  }

  void _startEdit(QAccount acc) {
    _nick.text = acc.nickname;
    _bio.text = acc.bio;
    setState(() => _editing = true);
  }

  void _saveProfile() {
    AccountStore.updateProfile(nickname: _nick.text, bio: _bio.text);
    setState(() => _editing = false);
    widget.onToast('资料已保存');
  }

  Future<void> _pickAvatar() async {
    final bytes = await QAvatarImage.pick();
    if (bytes == null) return;
    final name = await QAvatarImage.save(bytes);
    if (name == null) {
      widget.onToast('图片读取失败');
      return;
    }
    AccountStore.updateProfile(avatarImage: name);
    widget.onToast('头像已更新');
  }

  @override
  Widget build(BuildContext context) {
    return QAlign.scope(
      child: Stack(children: [
        // 只虚化本页自己的夜景山水背景图，绝不使用 BackdropFilter 模糊底层已绘制的
        // 顶部「个人」标题，保证标题始终清晰、背景朦胧透出。
        Positioned.fill(child: ClipRect(child: ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 9, sigmaY: 9),
          child: DecoratedBox(
            decoration: BoxDecoration(
              image: DecorationImage(
                image: const AssetImage(qBackdropAsset),
                fit: BoxFit.cover,
                alignment: Alignment.center,
              ),
            ),
          ),
        ))),
        Positioned.fill(child: DecoratedBox(
          decoration: BoxDecoration(
            color: p.dark ? const Color(0x780E1016) : const Color(0x66F6F1E7),
          ),
        )),
        Positioned.fill(child: ValueListenableBuilder<QAccount?>(
          valueListenable: AccountStore.current,
          builder: (context, acc, _) => ListView(
            padding: EdgeInsets.fromLTRB(20, 16, 20, widget.bottomPadding),
            children: [
              if (acc == null) ..._authView() else ..._profileView(acc),
            ],
          ),
        )),
      ]),
    );
  }

  List<Widget> _authView() {
    return [
      const SizedBox(height: 28),
      Center(child: Container(
        width: 76, height: 76,
        decoration: BoxDecoration(
          shape: BoxShape.circle, color: p.accentWash,
          border: Border.all(color: p.hairlineStrong.withOpacity(0.5), width: 0.7)),
        child: Center(child: QIcon('atom', size: 34, color: p.accent, strokeWidth: 1.8)),
      )),
      const SizedBox(height: 16),
      QAlign.text('登录轻light', style: QType.headline.copyWith(color: p.label, fontSize: 22)),
      const SizedBox(height: 24),
      QAlign.segmented(
        p: p, labels: const ['登录', '注册'], selected: _mode,
        onSelect: (i) => setState(() { _mode = i; _error = ''; }),
      ),
      const SizedBox(height: 22),
      QAlign.card(p: p, child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
        child: Column(children: [
          _field('user', '用户名', _user, hint: '2～20 位中文 / 字母 / 数字'),
          Divider(height: 0.8, thickness: 0.8, color: p.hairline),
          _field('lock', '密码', _pass, hint: '至少 6 位', obscure: true, onSubmitted: (_) => _submit()),
          if (_mode == 1) ...[
            Divider(height: 0.8, thickness: 0.8, color: p.hairline),
            _field('pencil', '昵称（选填）', _nick, hint: '给轻light 起个称呼'),
          ],
        ]),
      )),
      if (_error.isNotEmpty) ...[
        const SizedBox(height: 12),
        QAlign.text(_error, key: const ValueKey('account-error'),
          style: QType.sub.copyWith(color: p.destructive)),
      ],
      const SizedBox(height: 22),
      Center(child: QGlassButton('checkmark', _mode == 0 ? '登录' : '注册并登录',
        key: const ValueKey('account-submit'),
        p: p, solid: true, minWidth: 180, height: 46, onTap: _submit)),
      const SizedBox(height: 22),
      _versionCard(),
    ];
  }

  /// 个人页版本号与检查更新卡片：与设置页的检查更新共用同一个单弹窗锁
  Widget _versionCard() {
    return QAlign.card(p: p, key: const ValueKey('account-version-card'), child: Column(children: [
      QAlign.row(p: p, key: const ValueKey('account-version'),
        icon: 'infoCircle', title: '版本',
        subtitle: '${widget.displayVersion} (${widget.buildNumber})'),
      QInkDivider(p, indent: 58),
      QAlign.row(p: p, key: const ValueKey('account-check-update'),
        icon: 'arrowClockwise', title: '检查更新', chevron: true,
        onTap: widget.onCheckUpdate),
    ]));
  }

  Widget _field(String icon, String label, TextEditingController c, {
    String? hint, bool obscure = false, ValueChanged<String>? onSubmitted,
  }) {
    return SizedBox(
      height: 58,
      child: Row(children: [
        QIcon(icon, size: 17, color: p.label3, strokeWidth: 1.9),
        const SizedBox(width: 12),
        Expanded(child: TextField(
          controller: c,
          obscureText: obscure,
          onSubmitted: onSubmitted,
          style: QType.body.copyWith(color: p.label),
          cursorColor: p.accent,
          decoration: InputDecoration(
            isDense: true, contentPadding: EdgeInsets.zero,
            border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none,
            hintText: hint,
            hintStyle: QType.sub.copyWith(color: p.label3),
          ),
        )),
      ]),
    );
  }

  Widget _profileAction(String icon, String label, VoidCallback onTap, {Key? key}) {
    final radius = qSoftRadius(13);
    return QPressable(
      p: p, key: key, borderRadius: radius, onTap: onTap,
      child: QGlassSurface(
        p: p, blur: 10, opacity: 0.80, borderRadius: radius,
        child: SizedBox(
          height: 62,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            QIcon(icon, size: 18, color: p.accent, strokeWidth: 2.1),
            const SizedBox(height: 6),
            QAlign.text(label, style: QType.sub.copyWith(color: p.label, fontSize: 12.5, fontWeight: FontWeight.w500)),
          ]),
        ),
      ),
    );
  }

  List<Widget> _profileView(QAccount acc) {
    return [
      const SizedBox(height: 20),
      Center(child: Container(
        width: 84, height: 84,
        decoration: BoxDecoration(
          shape: BoxShape.circle, color: p.accentWash,
          border: Border.all(color: p.hairlineStrong.withOpacity(0.6), width: 0.8)),
        child: Center(child: QAvatarImage.circle(
          acc.avatarImage, size: 84,
          fallback: QIcon(acc.avatar, size: 38, color: p.accent, strokeWidth: 1.8),
        )),
      )),
      const SizedBox(height: 14),
      QAlign.text(acc.nickname, key: const ValueKey('account-nickname'),
        style: QType.headline.copyWith(color: p.label, fontSize: 22)),
      const SizedBox(height: 4),
      QAlign.text('@${acc.username}', style: QType.sub.copyWith(color: p.label2)),
      if (acc.bio.isNotEmpty) ...[
        const SizedBox(height: 10),
        QAlign.text(acc.bio, style: QType.body.copyWith(color: p.label2)),
      ],
      const SizedBox(height: 24),
      if (!_editing) ...[
        Row(children: [
          Expanded(child: _profileAction('camera', '更换头像', _pickAvatar)),
          const SizedBox(width: 8),
          Expanded(child: _profileAction('pencil', '编辑资料', () => _startEdit(acc))),
          const SizedBox(width: 8),
          Expanded(child: _profileAction('gear', '设置', widget.onOpenSettings,
            key: const ValueKey('account-settings-entry'))),
        ]),
        const SizedBox(height: 20),
        QAlign.card(p: p, child: Column(children: [
          QAlign.row(p: p, icon: 'calendar', title: '注册时间',
            subtitle: DateTime.fromMillisecondsSinceEpoch(acc.createdAt).toString().substring(0, 10)),
          Divider(height: 0.8, thickness: 0.8, color: p.hairline, indent: 58),
          QAlign.row(p: p, icon: 'logout', title: '退出登录', destructive: true,
            chevron: true, onTap: () {
              AccountStore.logout();
              setState(() { _mode = 0; _error = ''; });
              widget.onToast('已退出登录');
            }),
        ])),
        const SizedBox(height: 12),
        _versionCard(),
      ] else ...[
        QAlign.card(p: p, child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
          child: Column(children: [
            QAlign.text('选择头像', style: QType.subBold.copyWith(color: p.label2)),
            const SizedBox(height: 14),
            Wrap(alignment: WrapAlignment.center, spacing: 12, runSpacing: 12, children: [
              QPressable(
                p: p, borderRadius: BorderRadius.circular(999),
                onTap: _pickAvatar,
                child: Container(
                  width: 52, height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle, color: p.accentWash,
                    border: Border.all(color: p.hairline, width: 0.8),
                  ),
                  child: Center(child: QIcon('camera', size: 22, color: p.accent, strokeWidth: 1.8)),
                ),
              ),
              for (final av in qAvatarChoices)
                QPressable(
                  p: p, borderRadius: BorderRadius.circular(999),
                  onTap: () => AccountStore.updateProfile(avatar: av, avatarImage: ''),
                  child: Container(
                    width: 52, height: 52,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: acc.avatarImage.isEmpty && acc.avatar == av ? p.accentFill : p.accentWash,
                      border: Border.all(
                        color: acc.avatarImage.isEmpty && acc.avatar == av ? p.accentOnFill : p.hairline, width: 0.8),
                    ),
                    child: Center(child: QIcon(av, size: 24,
                      color: acc.avatarImage.isEmpty && acc.avatar == av ? p.accentOnFill : p.accent, strokeWidth: 1.8)),
                  ),
                ),
            ]),
            const SizedBox(height: 18),
            _field('pencil', '昵称', _nick, hint: '输入昵称'),
            Divider(height: 0.8, thickness: 0.8, color: p.hairline),
            _field('chat', '简介', _bio, hint: '一句话介绍自己'),
          ]),
        )),
        const SizedBox(height: 20),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          QGlassButton('checkmark', '保存', p: p, solid: true, minWidth: 120, height: 44,
            onTap: _saveProfile),
          const SizedBox(width: 10),
          QGlassButton('xmark', '取消', p: p, minWidth: 120, height: 44,
            onTap: () => setState(() => _editing = false)),
        ]),
      ],
    ];
  }
}

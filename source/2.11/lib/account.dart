import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'store.dart';

/// 可从相册上传图片，或选择内置 SVG 头像符号。
const List<String> qAvatarChoices = [
  'atom', 'drop', 'compass', 'sun', 'moon', 'bolt', 'hex', 'sparkText',
];

class QAccount {
  final String id;
  final String username;
  final String nickname;
  final String avatar;
  final String avatarImage;
  final String bio;
  final String passHash;
  final String salt;
  final int createdAt;

  const QAccount({
    required this.id,
    required this.username,
    required this.nickname,
    this.avatar = 'atom',
    this.avatarImage = '',
    this.bio = '',
    required this.passHash,
    required this.salt,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'nickname': nickname,
        'avatar': avatar,
        'avatarImage': avatarImage,
        'bio': bio,
        'passHash': passHash,
        'salt': salt,
        'createdAt': createdAt,
      };

  factory QAccount.fromJson(Map<String, dynamic> m) => QAccount(
        id: m['id'] as String? ?? '',
        username: m['username'] as String? ?? '',
        nickname: m['nickname'] as String? ?? '',
        avatar: m['avatar'] as String? ?? 'atom',
        avatarImage: m['avatarImage'] as String? ?? '',
        bio: m['bio'] as String? ?? '',
        passHash: m['passHash'] as String? ?? '',
        salt: m['salt'] as String? ?? '',
        createdAt: m['createdAt'] is int ? m['createdAt'] as int : 0,
      );

  QAccount copyWith({String? nickname, String? avatar, String? avatarImage, String? bio}) => QAccount(
        id: id,
        username: username,
        nickname: nickname ?? this.nickname,
        avatar: avatar ?? this.avatar,
        avatarImage: avatarImage ?? this.avatarImage,
        bio: bio ?? this.bio,
        passHash: passHash,
        salt: salt,
        createdAt: createdAt,
      );
}

class AccountStore {
  static final ValueNotifier<QAccount?> current = ValueNotifier<QAccount?>(null);
  static List<QAccount> _users = [];

  static List<QAccount> get users => List.unmodifiable(_users);

  static Future<void> init() async {
    final raw = Store.get<dynamic>('accounts', []);
    if (raw is List) {
      _users = raw.whereType<Map<String, dynamic>>().map(QAccount.fromJson).toList();
    } else if (raw is String) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _users = decoded.whereType<Map<String, dynamic>>().map(QAccount.fromJson).toList();
        }
      } catch (_) {}
    }
    final sid = Store.get<String>('session', '');
    if (sid.isNotEmpty) {
      final matches = _users.where((u) => u.id == sid);
      if (matches.isNotEmpty) current.value = matches.first;
    }
  }

  static String _hash(String salt, String username, String password) =>
      sha256.convert(utf8.encode('qinglight|$salt|${username.toLowerCase()}|$password')).toString();

  static String? validateUsername(String raw) {
    final s = raw.trim();
    if (s.length < 2 || s.length > 20) return '用户名需要 2～20 个字符';
    if (!RegExp(r'^[\u4e00-\u9fa5A-Za-z0-9_]+$').hasMatch(s)) return '用户名仅支持中文、字母、数字与下划线';
    return null;
  }

  static String? validatePassword(String raw) {
    if (raw.length < 6) return '密码至少需要 6 位';
    return null;
  }

  static QAccount? register({
    required String username,
    required String password,
    String? nickname,
  }) {
    final name = username.trim();
    if (validateUsername(name) != null || validatePassword(password) != null) return null;
    if (_users.any((u) => u.username.toLowerCase() == name.toLowerCase())) return null;
    final salt = DateTime.now().microsecondsSinceEpoch.toString() + name;
    final acc = QAccount(
      id: 'ql_${DateTime.now().microsecondsSinceEpoch}',
      username: name,
      nickname: (nickname ?? '').trim().isEmpty ? name : nickname!.trim(),
      avatar: 'atom',
      passHash: _hash(salt, name, password),
      salt: salt,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
    _users = [..._users, acc];
    current.value = acc;
    _persist();
    return acc;
  }

  static QAccount? login({required String username, required String password}) {
    final name = username.trim();
    for (final u in _users) {
      if (u.username.toLowerCase() == name.toLowerCase() &&
          u.passHash == _hash(u.salt, u.username, password)) {
        current.value = u;
        Store.set('session', u.id);
        return u;
      }
    }
    return null;
  }

  static void logout() {
    current.value = null;
    Store.set('session', '');
  }

  static QAccount? updateProfile({String? nickname, String? avatar, String? avatarImage, String? bio}) {
    final u = current.value;
    if (u == null) return null;
    final next = u.copyWith(
      nickname: nickname == null ? null : (nickname.trim().isEmpty ? u.nickname : nickname.trim()),
      avatar: avatar == null ? null : (qAvatarChoices.contains(avatar) ? avatar : u.avatar),
      avatarImage: avatarImage,
      bio: bio,
    );
    _users = _users.map((x) => x.id == next.id ? next : x).toList();
    current.value = next;
    _persist();
    return next;
  }

  static void _persist() {
    Store.set('accounts', _users.map((u) => u.toJson()).toList());
    Store.set('session', current.value?.id ?? '');
  }
}

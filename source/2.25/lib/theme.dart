import 'package:flutter/material.dart';

class QPalette {
  final bool dark;
  final Color bg, surface, surface2, field, label, label2, label3;
  final Color hairline, hairlineStrong, chevron, accent, accentLine, accentWash;
  final Color accentFill, accentOnFill, destructive, success;
  final Color glassBg, glassSheen, glassRimHi, glassRimLo, glassEdge, glassSelected;

  const QPalette({
    required this.dark,
    required this.bg, required this.surface, required this.surface2, required this.field,
    required this.label, required this.label2, required this.label3,
    required this.hairline, required this.hairlineStrong, required this.chevron,
    required this.accent, required this.accentLine, required this.accentWash,
    required this.accentFill, required this.accentOnFill, required this.destructive, required this.success,
    required this.glassBg, required this.glassSheen, required this.glassRimHi,
    required this.glassRimLo, required this.glassEdge, required this.glassSelected,
  });

  QPalette copyWith({
    bool? dark,
    Color? bg, Color? surface, Color? surface2, Color? field,
    Color? label, Color? label2, Color? label3,
    Color? hairline, Color? hairlineStrong, Color? chevron,
    Color? accent, Color? accentLine, Color? accentWash,
    Color? accentFill, Color? accentOnFill, Color? destructive, Color? success,
    Color? glassBg, Color? glassSheen, Color? glassRimHi,
    Color? glassRimLo, Color? glassEdge, Color? glassSelected,
  }) => QPalette(
    dark: dark ?? this.dark,
    bg: bg ?? this.bg, surface: surface ?? this.surface,
    surface2: surface2 ?? this.surface2, field: field ?? this.field,
    label: label ?? this.label, label2: label2 ?? this.label2, label3: label3 ?? this.label3,
    hairline: hairline ?? this.hairline, hairlineStrong: hairlineStrong ?? this.hairlineStrong,
    chevron: chevron ?? this.chevron,
    accent: accent ?? this.accent, accentLine: accentLine ?? this.accentLine,
    accentWash: accentWash ?? this.accentWash, accentFill: accentFill ?? this.accentFill,
    accentOnFill: accentOnFill ?? this.accentOnFill,
    destructive: destructive ?? this.destructive, success: success ?? this.success,
    glassBg: glassBg ?? this.glassBg, glassSheen: glassSheen ?? this.glassSheen,
    glassRimHi: glassRimHi ?? this.glassRimHi, glassRimLo: glassRimLo ?? this.glassRimLo,
    glassEdge: glassEdge ?? this.glassEdge, glassSelected: glassSelected ?? this.glassSelected,
  );

  static const light = QPalette(
    dark: false,
    bg: Color(0xFFF2F2F7), surface: Color(0xFFFFFFFF), surface2: Color(0xFFF9F9FB),
    field: Color(0x1A787880), label: Color(0xFF000000), label2: Color(0xFF6E6E73),
    label3: Color(0xFF636368), hairline: Color(0x2E3C3C43), hairlineStrong: Color(0x573C3C43),
    chevron: Color(0x573C3C43), accent: Color(0xFFA84607), accentLine: Color(0xFFD96812),
    accentWash: Color(0x1FD96812), accentFill: Color(0xFFB54D08), accentOnFill: Color(0xFFFFFFFF),
    destructive: Color(0xFFC62828), success: Color(0xFF1E7E43),
    glassBg: Color(0xBDFAFADC), glassSheen: Color(0x8AFFFFFF), glassRimHi: Color(0xF5FFFFFF),
    glassRimLo: Color(0x1FFFFFFF), glassEdge: Color(0x14000000), glassSelected: Color(0x12000000),
  );

  static const darkP = QPalette(
    dark: true,
    bg: Color(0xFF000000), surface: Color(0xFF1C1C1E), surface2: Color(0xFF242426),
    field: Color(0x2E787880), label: Color(0xFFFFFFFF), label2: Color(0xFFA1A1A6),
    label3: Color(0xFF8E8E93), hairline: Color(0x8C545458), hairlineStrong: Color(0x998C8C91),
    chevron: Color(0x57EBEBF5), accent: Color(0xFFFF9F4A), accentLine: Color(0xFFFF9F4A),
    accentWash: Color(0x2EFF9F4A), accentFill: Color(0xFFFF9F4A), accentOnFill: Color(0xFF000000),
    destructive: Color(0xFFFF6961), success: Color(0xFF5DD88B),
    glassBg: Color(0xB3262628), glassSheen: Color(0x12FFFFFF), glassRimHi: Color(0x57FFFFFF),
    glassRimLo: Color(0x0AFFFFFF), glassEdge: Color(0x4D000000), glassSelected: Color(0x24FFFFFF),
  );

  /// 以主题色派生强调色系：浅色用沉稳一档、深色用明亮一档，
  /// 与系统分组底色、文字、玻璃层保持原有对比关系。
  static QPalette fromAccent(bool dark, QAccent accent) {
    final base = dark ? QPalette.darkP : QPalette.light;
    if (accent.id == 'orange') return base;
    final c = Color(dark ? accent.dark : accent.light);
    final hsl = HSLColor.fromColor(c);
    final line = hsl.withLightness((hsl.lightness + 0.06).clamp(0.0, 1.0)).toColor();
    final onFill = c.computeLuminance() > 0.42
        ? const Color(0xFF000000)
        : const Color(0xFFFFFFFF);
    return base.copyWith(
      accent: c,
      accentLine: line,
      accentWash: c.withOpacity(dark ? 0.20 : 0.12),
      accentFill: c,
      accentOnFill: onFill,
    );
  }

  /// 背景色与按钮色完全分离：背景色影响底板、文字与网格线；按钮色影响强调色、图标与高亮。
  /// [bgRgb] 为空时跟随系统的浅色 / 深色背景。
  static QPalette fromColors(bool dark, int? bgRgb, int buttonRgb) {
    final sys = dark ? QPalette.darkP : QPalette.light;
    if (bgRgb == null) return fromHex(dark, buttonRgb);

    final bg = Color(0xFF000000 | (bgRgb & 0xFFFFFF));
    final bgDark = bg.computeLuminance() < 0.34;
    final c = _deriveAccent(Color(0xFF000000 | (buttonRgb & 0xFFFFFF)), bgDark);
    final line = HSLColor.fromColor(c).withLightness(
      (HSLColor.fromColor(c).lightness + 0.06).clamp(0.0, 1.0),
    ).toColor();
    final onFill = c.computeLuminance() > 0.42
        ? const Color(0xFF000000)
        : const Color(0xFFFFFFFF);

    return QPalette(
      dark: bgDark,
      bg: bg,
      surface: _mix(bg, bgDark ? Colors.white : Colors.black, bgDark ? 0.07 : 0.04),
      surface2: _mix(bg, bgDark ? Colors.white : Colors.black, bgDark ? 0.11 : 0.07),
      field: (bgDark ? Colors.white : Colors.black).withOpacity(bgDark ? 0.09 : 0.055),
      label: bgDark ? const Color(0xFFFFFFFF) : const Color(0xFF000000),
      // 辅助文字与分隔线在自定义背景上提高一档对比度，保持原有层级关系但更易读
      label2: (bgDark ? Colors.white : Colors.black).withOpacity(bgDark ? 0.72 : 0.70),
      label3: (bgDark ? Colors.white : Colors.black).withOpacity(bgDark ? 0.56 : 0.56),
      hairline: (bgDark ? Colors.white : Colors.black).withOpacity(0.18),
      hairlineStrong: (bgDark ? Colors.white : Colors.black).withOpacity(0.28),
      chevron: (bgDark ? Colors.white : Colors.black).withOpacity(0.48),
      accent: c,
      accentLine: line,
      accentWash: c.withOpacity(bgDark ? 0.20 : 0.12),
      accentFill: c,
      accentOnFill: onFill,
      destructive: bgDark ? const Color(0xFFFF6961) : const Color(0xFFC62828),
      success: bgDark ? const Color(0xFF5DD88B) : const Color(0xFF1E7E43),
      glassBg: bgDark ? const Color(0xB3262628) : const Color(0xBDFAFADC),
      glassSheen: bgDark ? const Color(0x12FFFFFF) : const Color(0x8AFFFFFF),
      glassRimHi: bgDark ? const Color(0x57FFFFFF) : const Color(0xF5FFFFFF),
      glassRimLo: bgDark ? const Color(0x0AFFFFFF) : const Color(0x1FFFFFFF),
      glassEdge: bgDark ? const Color(0x4D000000) : const Color(0x14000000),
      glassSelected: bgDark ? const Color(0x24FFFFFF) : const Color(0x12000000),
    );
  }

  static Color _mix(Color a, Color b, double t) {
    final ar = ((a.value >> 16) & 0xFF).toDouble();
    final ag = ((a.value >> 8) & 0xFF).toDouble();
    final ab = (a.value & 0xFF).toDouble();
    final br = ((b.value >> 16) & 0xFF).toDouble();
    final bg = ((b.value >> 8) & 0xFF).toDouble();
    final bb = (b.value & 0xFF).toDouble();
    return Color.fromRGBO(
      (ar * (1 - t) + br * t).round(),
      (ag * (1 - t) + bg * t).round(),
      (ab * (1 - t) + bb * t).round(),
      1,
    );
  }

  static Color _deriveAccent(Color raw, bool bgDark) {
    final hsl = HSLColor.fromColor(raw);
    // 深色背景保证按钮与高亮可见；浅色背景压暗保证对比度
    final l = bgDark
        ? hsl.lightness.clamp(0.48, 0.74)
        : hsl.lightness.clamp(0.30, 0.50);
    return hsl.withLightness(l).toColor();
  }

  /// 由用户自选的任意颜色派生整套强调色系，
  /// 浅色下压暗、深色下提亮，保证与文字和玻璃层的对比度。
  static QPalette fromHex(bool dark, int rgb) {
    final base = dark ? QPalette.darkP : QPalette.light;
    final raw = Color(0xFF000000 | (rgb & 0xFFFFFF));
    final hsl = HSLColor.fromColor(raw);
    final tuned = dark
        ? hsl.withLightness(hsl.lightness.clamp(0.56, 0.78))
        : hsl.withLightness(hsl.lightness.clamp(0.28, 0.48));
    final c = tuned.toColor();
    final line = tuned.withLightness((tuned.lightness + 0.06).clamp(0.0, 1.0)).toColor();
    final onFill = c.computeLuminance() > 0.42
        ? const Color(0xFF000000)
        : const Color(0xFFFFFFFF);
    return base.copyWith(
      accent: c,
      accentLine: line,
      accentWash: c.withOpacity(dark ? 0.20 : 0.12),
      accentFill: c,
      accentOnFill: onFill,
    );
  }
}

/// 预设主题色：浅色 / 深色分别给出与系统语义对比度相称的色值。
class QAccent {
  final String id;
  final String name;
  final int light;
  final int dark;
  const QAccent(this.id, this.name, this.light, this.dark);
}

const List<QAccent> Q_ACCENTS = [
  QAccent('auto', '自动', 0xFFB5622E, 0xFFF0A868),
  QAccent('orange', '橙', 0xFFA84607, 0xFFFF9F4A),
  QAccent('blue', '蓝', 0xFF0A66C2, 0xFF0A84FF),
  QAccent('indigo', '靛', 0xFF5E5CE6, 0xFF8E8CFF),
  QAccent('purple', '紫', 0xFF8944AB, 0xFFBF5AF2),
  QAccent('pink', '粉', 0xFFC2185B, 0xFFFF6488),
  QAccent('red', '红', 0xFFC62828, 0xFFFF6961),
  QAccent('green', '绿', 0xFF1E7E43, 0xFF30D158),
  QAccent('teal', '青', 0xFF0E7C86, 0xFF40C8E0),
];

QAccent qAccentById(String id) =>
    Q_ACCENTS.firstWhere((a) => a.id == id, orElse: () => Q_ACCENTS.first);

/// 自动配色的语义色板：取自夜空山景原图的晚霞琥珀、夜空蓝、暮紫、松青、赭珊瑚与灯火金。
/// 默认配色下不同功能按钮各自取一色，避免所有按钮都挤在一种橙色里。
const Map<String, int> _autoDarkTones = {
  'primary': 0xFFF0A868,
  'sky': 0xFF7FC0E8,
  'plum': 0xFFB79BE0,
  'pine': 0xFF7FD4BC,
  'coral': 0xFFF09A87,
  'wheat': 0xFFE6C274,
};
const Map<String, int> _autoLightTones = {
  'primary': 0xFFB5622E,
  'sky': 0xFF2F6FA3,
  'plum': 0xFF6B4C9E,
  'pine': 0xFF2A8A70,
  'coral': 0xFFB45340,
  'wheat': 0xFF9A7324,
};

Color qAutoTone(QPalette p, String role) => Color(
    (p.dark ? _autoDarkTones : _autoLightTones)[role] ??
        (p.dark ? _autoDarkTones : _autoLightTones)['primary']!);

/// 图标色在深色底托上略提亮、在浅色底托上略压深，保证细线也清晰。
Color qToneIcon(QPalette p, Color tone) => p.dark
    ? Color.lerp(tone, Colors.white, 0.16)!
    : Color.lerp(tone, Colors.black, 0.22)!;

/// 自动配色的全部语义色，用于色板预览小圆点。
List<Color> qAutoToneColors(QPalette p) => (p.dark ? _autoDarkTones : _autoLightTones)
    .values.map((v) => Color(v)).toList();

/// 自动配色下按角色取色；手动单色 / 自定义配色时统一回退到主题强调色。
Color qRoleTone(QPalette p, String accentId, String role) =>
    qIsAutoAccent(accentId) ? qAutoTone(p, role) : p.accent;

/// 语义色对应的图标底托色（低透明度，不用渐变与高光）。
Color qRoleWash(QPalette p, String accentId, String role) =>
    qRoleTone(p, accentId, role).withOpacity(p.dark ? 0.20 : 0.14);

/// 是否使用自动多色配色。
bool qIsAutoAccent(String id) => id == 'auto';

/// 四色配色方案：背景两档 + 按钮 / 高亮两档，背景色与按钮色独立可换。
class QColorScheme {
  final String id;
  final String name;
  final int bg;
  final int surface;
  final int button;
  final int highlight;
  const QColorScheme(this.id, this.name, this.bg, this.surface, this.button, this.highlight);
}

const List<QColorScheme> Q_COLOR_SCHEMES = [
  QColorScheme('velvetRed', '黑红丝绒', 0xFF1A1A1A, 0xFF330000, 0xFF7C0A02, 0xFFB22222),
  QColorScheme('blackGold', '黑金贵族', 0xFF111111, 0xFF222222, 0xFFB8860B, 0xFF8B6914),
  QColorScheme('chocolate', '黑棕巧克力', 0xFF1A120B, 0xFF2C1810, 0xFF5D4037, 0xFF3E2723),
  QColorScheme('purpleNight', '黑紫暗夜', 0xFF1A1A2E, 0xFF2D2D4A, 0xFF4B0082, 0xFF800080),
  QColorScheme('grayLace', '黑灰蕾丝', 0xFF1C1C1C, 0xFF2E2E2E, 0xFF808080, 0xFFA9A949),
];

QColorScheme qSchemeById(String id) =>
    Q_COLOR_SCHEMES.firstWhere((s) => s.id == id, orElse: () => Q_COLOR_SCHEMES.first);

/// 与原型一致的排版与栅格
/// 字重统一降一档：Android 中文字体 w600 会落到 Bold，显得过粗；
/// 用 w500 / w400 配合字号与色彩层次，才接近原型的清秀质感。
class QType {
  static const headline = TextStyle(fontSize: 16, height: 22 / 16, fontWeight: FontWeight.w500, letterSpacing: -0.32);
  static const body = TextStyle(fontSize: 16, height: 22 / 16, fontWeight: FontWeight.w400, letterSpacing: -0.32);
  static const sub = TextStyle(fontSize: 13, height: 18 / 13, fontWeight: FontWeight.w400, letterSpacing: -0.06);
  static const subBold = TextStyle(fontSize: 13, height: 18 / 13, fontWeight: FontWeight.w500, letterSpacing: -0.06);
  static const btn = TextStyle(fontSize: 15, height: 20 / 15, fontWeight: FontWeight.w500, letterSpacing: -0.20);
  static const mono = TextStyle(fontFamily: 'monospace', fontSize: 14, height: 21 / 14, letterSpacing: 0);
  static const monoSmall = TextStyle(fontFamily: 'monospace', fontSize: 12.5, height: 19 / 12.5, letterSpacing: 0);
  static const tab = TextStyle(fontSize: 10, height: 14 / 10, fontWeight: FontWeight.w500, letterSpacing: 0.04);
}

class QMetrics {
  static const double pageInset = 16;
  static const double titleInset = 24; // 分组标题与面板内容轴
  static const double labelExtra = 6;  // 字段标题在 24px 基础上再内缩
  static const double rowHeight = 60;
  static const double radius = 10;
}

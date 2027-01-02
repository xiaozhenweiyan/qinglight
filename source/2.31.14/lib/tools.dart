import 'dart:convert';
import 'dart:math';

class QTool {
  final String id, name, group, hint, icon;
  const QTool(this.id, this.name, this.group, this.hint, this.icon);
}

const List<QTool> TOOLS = [
  QTool('json', 'JSON 格式化', '文本', '缩进、压缩与校验', 'braces'),
  QTool('count', '字数统计', '文本', '字符、词与行数', 'textAlign'),
  QTool('case', '大小写转换', '文本', '首字母、全大写、全小写', 'textformat'),
  QTool('base64', 'Base64', '编码', '文本编码与解码', 'lock'),
  QTool('url', 'URL 编解码', '编码', '链接与参数转义', 'link'),
  QTool('timestamp', '时间戳', '时间', '秒 / 毫秒与日期互转', 'clock'),
  QTool('color', '颜色调色台', '设计', 'HEX / RGB 调色与互补色', 'drop'),
  QTool('password', '密码生成', '其他', '自定义长度的随机密码', 'key'),
];

const List<String> GROUPS = ['文本', '编码', '时间', '设计', '其他'];

QTool byId(String id) => TOOLS.firstWhere((t) => t.id == id, orElse: () => TOOLS.first);

class Result {
  final bool ok;
  final String? text;
  final String? err;
  final String? hex;
  const Result.ok(this.text, {this.hex}) : ok = true, err = null;
  const Result.err(this.err) : ok = false, text = null, hex = null;
}

String _p(int n) => n.toString().padLeft(2, '0');

Result fmtJSON(String raw, {bool minify = false}) {
  try {
    final obj = jsonDecode(raw);
    return Result.ok(minify ? jsonEncode(obj) : const JsonEncoder.withIndent('  ').convert(obj));
  } catch (e) {
    var msg = e is FormatException ? e.message : e.toString();
    msg = msg.split('\n').first.replaceFirst(RegExp(r'\s*\(at character \d+\)\s*$'), '');
    return Result.err('JSON 语法有误：$msg');
  }
}

Result fmtStamp(String raw) {
  final s = raw.trim();
  if (RegExp(r'^\d{9,13}$').hasMatch(s)) {
    final ms = s.length <= 10 ? int.parse(s) * 1000 : int.parse(s);
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return Result.ok('${d.year}-${_p(d.month)}-${_p(d.day)} ${_p(d.hour)}:${_p(d.minute)}:${_p(d.second)}');
  }
  var d = DateTime.tryParse(s.replaceFirst(' ', 'T'));
  if (d == null) {
    final m = RegExp(r'(\d{4})-(\d{1,2})-(\d{1,2})(?:[ T](\d{1,2}):(\d{1,2})(?::(\d{1,2}))?)?').firstMatch(s);
    if (m != null) {
      d = DateTime(
        int.parse(m.group(1)!), int.parse(m.group(2)!), int.parse(m.group(3)!),
        int.parse(m.group(4) ?? '0'), int.parse(m.group(5) ?? '0'), int.parse(m.group(6) ?? '0'),
      );
    }
  }
  if (d == null) return Result.err('无法识别的时间');
  final sec = (d.millisecondsSinceEpoch / 1000).floor();
  return Result.ok('$sec 秒 · ${d.millisecondsSinceEpoch} 毫秒');
}

Result fmtColor(String raw) {
  var s = raw.trim();
  if (!RegExp(r'^#?([0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$').hasMatch(s)) {
    return Result.err('请输入 3 / 6 / 8 位 HEX 颜色');
  }
  if (s.startsWith('#')) s = s.substring(1);
  if (s.length == 3) s = s.split('').map((c) => c + c).join();
  final r = int.parse(s.substring(0, 2), radix: 16);
  final g = int.parse(s.substring(2, 4), radix: 16);
  final b = int.parse(s.substring(4, 6), radix: 16);
  return Result.ok('rgb($r, $g, $b)', hex: '#${s.substring(0, 6).toUpperCase()}');
}

Result fmtCount(String raw) {
  final chars = raw.runes.length;
  final words = RegExp(r'[A-Za-z0-9_]+|[\u4e00-\u9fff]').allMatches(raw).length;
  final lines = raw.isEmpty ? 0 : const LineSplitter().convert(raw).length;
  final bytes = utf8.encode(raw).length;
  return Result.ok('$chars 字符 · $words 词 / 字 · $lines 行 · $bytes 字节');
}

Result detect(String raw) {
  final s = raw.trim();
  if (s.isEmpty) return const Result.err('');
  if ((s.startsWith('{') && s.endsWith('}')) || (s.startsWith('[') && s.endsWith(']'))) {
    return fmtJSON(s);
  }
  if (RegExp(r'^\d{9,13}$').hasMatch(s)) return fmtStamp(s);
  if (RegExp(r'^#?([0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$').hasMatch(s)) return fmtColor(s);
  if (RegExp(r'^https?://', caseSensitive: false).hasMatch(s)) {
    try {
      final u = Uri.parse(s);
      final path = u.path == '/' ? '' : u.path;
      return Result.ok('${u.host}$path${u.hasQuery ? '?${u.query}' : ''}');
    } catch (_) {}
  }
  return fmtCount(raw);
}

String encodeURIComponent(String s) {
  final buf = StringBuffer();
  for (final byte in utf8.encode(s)) {
    final c = String.fromCharCode(byte);
    if (RegExp(r'[A-Za-z0-9\-_.!~*\x27()]').hasMatch(c)) {
      buf.write(c);
    } else {
      buf.write('%${byte.toRadixString(16).toUpperCase().padLeft(2, '0')}');
    }
  }
  return buf.toString();
}

String decodeURIComponent(String s) {
  try {
    return Uri.decodeComponent(s);
  } catch (_) {
    throw const FormatException('无法解码');
  }
}

String base64EncodeText(String s) => base64Encode(utf8.encode(s));
String base64DecodeText(String s) => utf8.decode(base64.decode(s.trim()));

String titleCase(String s) => s.replaceAllMapped(RegExp(r'\b\w'), (m) => m.group(0)!.toUpperCase());

String generatePassword(int length) {
  const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789!@#\$%&*';
  final rnd = Random.secure();
  return List.generate(length, (_) => chars[rnd.nextInt(chars.length)]).join();
}

String fmtTime(DateTime t) => '${_p(t.hour)}:${_p(t.minute)}';

// ============ 日常工具通用计算 ============

String _num(double v) {
  if (v.isNaN || v.isInfinite) throw const FormatException('结果无效');
  if (v == 0) return '0';
  if (v == v.roundToDouble() && v.abs() < 1e15) return v.toStringAsFixed(0);
  return v.toStringAsFixed(6).replaceAll(RegExp(r'\.?0+$'), '');
}

String reverseText(String s) =>
    String.fromCharCodes(s.runes.toList().reversed);

String cleanLines(String s) => s
    .split('\n')
    .map((l) => l.trim())
    .where((l) => l.isNotEmpty)
    .join('\n');

String dedupeLines(String s) {
  final seen = <String>{};
  final out = <String>[];
  for (final line in cleanLines(s).split('\n')) {
    if (seen.add(line)) out.add(line);
  }
  return out.join('\n');
}

String textToHex(String s) => utf8
    .encode(s)
    .map((b) => b.toRadixString(16).toUpperCase().padLeft(2, '0'))
    .join(' ');

String hexToText(String s) {
  final clean = s.replaceAll(RegExp(r'[\s,，]'), '').replaceAll('0x', '').replaceAll('0X', '');
  if (clean.isEmpty || clean.length.isOdd || !RegExp(r'^[0-9a-fA-F]+$').hasMatch(clean)) {
    throw const FormatException('请输入成对的十六进制字符');
  }
  final bytes = <int>[];
  for (int i = 0; i < clean.length; i += 2) {
    bytes.add(int.parse(clean.substring(i, i + 2), radix: 16));
  }
  try {
    return utf8.decode(bytes);
  } catch (_) {
    throw const FormatException('不是有效的 UTF-8 文本');
  }
}

const Map<String, String> _morseTable = {
  'A': '.-', 'B': '-...', 'C': '-.-.', 'D': '-..', 'E': '.', 'F': '..-.',
  'G': '--.', 'H': '....', 'I': '..', 'J': '.---', 'K': '-.-', 'L': '.-..',
  'M': '--', 'N': '-.', 'O': '---', 'P': '.--.', 'Q': '--.-', 'R': '.-.',
  'S': '...', 'T': '-', 'U': '..-', 'V': '...-', 'W': '.--', 'X': '-..-',
  'Y': '-.--', 'Z': '--..',
  '0': '-----', '1': '.----', '2': '..---', '3': '...--', '4': '....-',
  '5': '.....', '6': '-....', '7': '--...', '8': '---..', '9': '----.',
};
final Map<String, String> _morseReverse = {
  for (final e in _morseTable.entries) e.value: e.key
};

String toMorse(String s) => s.toUpperCase().trim().split(RegExp(r'\s+')).map((word) {
  final out = <String>[];
  for (final ch in word.runes) {
    final code = _morseTable[String.fromCharCode(ch)];
    if (code == null) throw const FormatException('仅支持字母与数字');
    out.add(code);
  }
  return out.join(' ');
}).join(' / ');

String fromMorse(String s) => s.trim().split(' / ').map((word) {
  final out = StringBuffer();
  for (final code in word.split(' ')) {
    if (code.isEmpty) continue;
    final ch = _morseReverse[code];
    if (ch == null) throw const FormatException('摩斯码格式有误');
    out.write(ch);
  }
  return out.toString();
}).join(' ');

DateTime? _parseDate(String raw) {
  final s = raw.trim();
  var d = DateTime.tryParse(s.replaceFirst(' ', 'T'));
  if (d == null) {
    final m = RegExp(r'(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})').firstMatch(s);
    if (m != null) {
      d = DateTime(
        int.parse(m.group(1)!), int.parse(m.group(2)!), int.parse(m.group(3)!),
      );
    }
  }
  return d;
}

String dateDays(String raw) {
  final parts = raw.trim().split(RegExp(r'[,，\s]+')).where((x) => x.isNotEmpty).toList();
  if (parts.length == 1) {
    final d = _parseDate(parts[0]);
    if (d == null) throw const FormatException('无法识别日期');
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = d.difference(today).inDays;
    return diff == 0 ? '就是今天' : (diff > 0 ? '还有 $diff 天' : '已过去 ${-diff} 天');
  }
  if (parts.length >= 2) {
    final a = _parseDate(parts[0]);
    final b = _parseDate(parts[1]);
    if (a == null || b == null) throw const FormatException('无法识别日期，用逗号分隔两个日期');
    final diff = b.difference(a).inDays;
    return '相隔 ${diff.abs()} 天 · 约 ${(diff.abs() / 7).toStringAsFixed(1)} 周';
  }
  throw const FormatException('请输入日期');
}

class _ExprParser {
  final String s;
  int i = 0;
  _ExprParser(this.s);

  void _ws() {
    while (i < s.length && (s[i] == ' ' || s[i] == '\t')) i++;
  }

  double parse() {
    final v = _add();
    _ws();
    if (i != s.length) throw const FormatException('表达式末尾有多余字符');
    return v;
  }

  double _add() {
    var v = _mul();
    while (true) {
      _ws();
      if (i < s.length && (s[i] == '+' || s[i] == '-')) {
        final op = s[i++];
        final r = _mul();
        v = op == '+' ? v + r : v - r;
      } else {
        return v;
      }
    }
  }

  double _mul() {
    var v = _pow();
    while (true) {
      _ws();
      if (i < s.length && (s[i] == '*' || s[i] == '/' || s[i] == '%')) {
        final op = s[i++];
        final r = _pow();
        if ((op == '/' || op == '%') && r == 0) throw const FormatException('不能除以 0');
        v = op == '*' ? v * r : (op == '/' ? v / r : v % r);
      } else {
        return v;
      }
    }
  }

  double _pow() {
    final v = _unary();
    _ws();
    if (i < s.length && s[i] == '^') {
      i++;
      return pow(v, _pow()).toDouble();
    }
    return v;
  }

  double _unary() {
    _ws();
    if (i < s.length && s[i] == '-') { i++; return -_unary(); }
    if (i < s.length && s[i] == '+') { i++; return _unary(); }
    return _primary();
  }

  double _primary() {
    _ws();
    if (i < s.length && s[i] == '(') {
      i++;
      final v = _add();
      _ws();
      if (i >= s.length || s[i] != ')') throw const FormatException('括号未闭合');
      i++;
      return v;
    }
    final start = i;
    while (i < s.length && ((s.codeUnitAt(i) >= 48 && s.codeUnitAt(i) <= 57) || s[i] == '.')) i++;
    if (i == start) throw const FormatException('表达式格式有误');
    final n = double.tryParse(s.substring(start, i));
    if (n == null) throw const FormatException('数字格式有误');
    return n;
  }
}

String calcExpr(String raw) => _num(_ExprParser(raw.replaceAll('×', '*').replaceAll('÷', '/')).parse());

List<double> _twoNums(String raw) {
  final parts = raw.trim().split(RegExp(r'[\s,，/]+')).where((x) => x.isNotEmpty).toList();
  if (parts.length < 2) throw const FormatException('请输入两个数字，用空格或逗号隔开');
  final a = double.tryParse(parts[0]);
  final b = double.tryParse(parts[1]);
  if (a == null || b == null) throw const FormatException('请检查输入的数字');
  return [a, b];
}

String percentRatio(String s) {
  final n = _twoNums(s);
  if (n[0] == 0) throw const FormatException('基数不能为 0');
  return '${_num(n[1] / n[0] * 100)}%';
}

String percentOf(String s) {
  final n = _twoNums(s);
  return _num(n[0] * n[1] / 100);
}

String percentGrowth(String s) {
  final n = _twoNums(s);
  if (n[0] == 0) throw const FormatException('原值不能为 0');
  return '${_num((n[1] - n[0]) / n[0] * 100)}%';
}

double _oneNum(String s) {
  final v = double.tryParse(s.trim());
  if (v == null) throw const FormatException('请输入一个数字');
  return v;
}

String oneNumber(String s) => _num(_oneNum(s));

String kmToMile(String s) => '${_num(_oneNum(s) * 0.621371)} 英里';
String kgToJin(String s) => '${_num(_oneNum(s) * 2)} 斤';
String cToF(String s) => '${_num(_oneNum(s) * 9 / 5 + 32)} ℉';
String mToFoot(String s) => '${_num(_oneNum(s) * 3.28084)} 英尺';
String cmToInch(String s) => '${_num(_oneNum(s) / 2.54)} 英寸';

// 反向换算：单位工具可一键翻转方向，不必重新输入或猜按钮
String mileToKm(String s) => '${_num(_oneNum(s) / 0.621371)} 公里';
String jinToKg(String s) => '${_num(_oneNum(s) / 2)} 公斤';
String fToC(String s) => '${_num((_oneNum(s) - 32) * 5 / 9)} ℃';
String footToM(String s) => '${_num(_oneNum(s) / 3.28084)} 米';
String inchToCm(String s) => '${_num(_oneNum(s) * 2.54)} 厘米';

String complementColor(String raw) {
  final r = fmtColor(raw);
  if (!r.ok) throw FormatException(r.err ?? '颜色有误');
  final hex = r.hex!;
  final cr = 255 - int.parse(hex.substring(1, 3), radix: 16);
  final cg = 255 - int.parse(hex.substring(3, 5), radix: 16);
  final cb = 255 - int.parse(hex.substring(5, 7), radix: 16);
  final out = '#${cr.toRadixString(16).padLeft(2, '0').toUpperCase()}'
      '${cg.toRadixString(16).padLeft(2, '0').toUpperCase()}'
      '${cb.toRadixString(16).padLeft(2, '0').toUpperCase()}';
  return '$out · rgb($cr, $cg, $cb)';
}

String grayColor(String raw) {
  final r = fmtColor(raw);
  if (!r.ok) throw FormatException(r.err ?? '颜色有误');
  final hex = r.hex!;
  final v = (int.parse(hex.substring(1, 3), radix: 16) * 0.299 +
      int.parse(hex.substring(3, 5), radix: 16) * 0.587 +
      int.parse(hex.substring(5, 7), radix: 16) * 0.114).round();
  final h = v.toRadixString(16).padLeft(2, '0').toUpperCase();
  return '#$h$h$h · rgb($v, $v, $v)';
}

String randomPick(String raw) {
  final options = cleanLines(raw).split('\n');
  if (options.isEmpty) throw const FormatException('请每行输入一个选项');
  return options[Random.secure().nextInt(options.length)];
}

String splitBill(String raw) {
  final n = _twoNums(raw.replaceAll('¥', '').replaceAll('元', ''));
  final amount = n[0];
  final people = n[1].round();
  if (amount < 0 || people < 1) throw const FormatException('金额需非负、人数至少 1');
  final each = amount / people;
  return '每人 ¥${each.toStringAsFixed(2)} · $people 人合计 ¥${amount.toStringAsFixed(2)}';
}

// ============ 日常工具 ============

/// percent=true 时第二个数为百分比（80 = 8 折，1 = 0.1 折）；
/// 兼容旧版「299 8」折数写法（8 = 8 折）。
String discountPrice(String raw, {bool percent = false}) {
  final n = _twoNums(raw.replaceAll('¥', '').replaceAll('￥', '').replaceAll('元', ''));
  final price = n[0];
  final d = n[1];
  if (price < 0 || d <= 0 || d > 100) throw const FormatException('请输入原价与折扣（如 299 8）');
  final rate = percent ? d / 100 : (d > 10 ? d / 100 : (d <= 1 ? d : d / 10));
  final finalPrice = price * rate;
  return '折后 ¥${finalPrice.toStringAsFixed(2)} · 省 ¥${(price - finalPrice).toStringAsFixed(2)}';
}

/// 一笔优惠的报价快照：折扣、满减与方案比价共用同一套口径。
class DiscountQuote {
  final double original;
  final double paid;
  final double saved;
  /// 满减未达门槛时的凑单差额；已达门槛为 0
  final double gap;
  final bool reached;

  const DiscountQuote({
    required this.original,
    required this.paid,
    required this.saved,
    this.gap = 0,
    this.reached = true,
  });

  /// 省钱比例，0 ~ 1
  double get saveRate => original > 0 ? (saved / original).clamp(0.0, 1.0) : 0;

  /// 等效折数（如 8 折、7.5 折）；未生效时返回「未生效」
  String get foldLabel {
    if (!reached || original <= 0) return '未生效';
    final fold = paid / original * 10;
    final rounded = fold.roundToDouble();
    final text = (fold - rounded).abs() < 0.05
        ? rounded.toStringAsFixed(0)
        : fold.toStringAsFixed(1);
    return '$text 折';
  }

  /// 每消费 ¥100 实际省下的钱
  String get perHundredSaved => (saveRate * 100).toStringAsFixed(2);
}

/// 按百分比折扣报价：percent = 80 表示 8 折
DiscountQuote quotePercent(double price, double percent) {
  final rate = (percent / 100).clamp(0.0, 1.0);
  final paid = price * rate;
  return DiscountQuote(
    original: price,
    paid: paid,
    saved: price - paid,
    reached: true,
  );
}

/// 按满减报价：满 threshold 减 off，减免额不会超过原价
DiscountQuote quoteReduction(double price, double threshold, double off) {
  final reached = price >= threshold && threshold > 0 && off > 0;
  final saved = reached ? (off > price ? price : off) : 0.0;
  return DiscountQuote(
    original: price,
    paid: price - saved,
    saved: saved,
    gap: reached ? 0 : (threshold - price).clamp(0.0, double.infinity),
    reached: reached,
  );
}

String bmiValue(String raw) {
  final n = _twoNums(raw);
  final cm = n[0], kg = n[1];
  if (cm <= 0 || kg <= 0) throw const FormatException('请输入身高（厘米）与体重（公斤）');
  final m = cm / 100;
  final bmi = kg / (m * m);
  String level;
  if (bmi < 18.5) level = '偏瘦';
  else if (bmi < 24) level = '正常';
  else if (bmi < 28) level = '偏重';
  else level = '肥胖';
  return 'BMI ${bmi.toStringAsFixed(1)} · $level';
}

const List<String> _cnDigits = ['零', '壹', '贰', '叁', '肆', '伍', '陆', '柒', '捌', '玖'];
const List<String> _cnUnits = ['', '拾', '佰', '仟'];

String _cnSection(int n) {
  final buf = StringBuffer();
  var zero = false;
  var div = 1000;
  for (int i = 3; i >= 0; i--, div ~/= 10) {
    final d = (n ~/ div) % 10;
    final unit = _cnUnits[i];
    if (d == 0) {
      if (buf.isNotEmpty) zero = true;
    } else {
      if (zero) { buf.write('零'); zero = false; }
      buf.write('${_cnDigits[d]}$unit');
    }
  }
  return buf.toString();
}

String rmbUpper(String raw) {
  final s = raw.trim()
      .replaceAll('¥', '').replaceAll('￥', '').replaceAll('元', '')
      .replaceAll(',', '').replaceAll('，', '')
      .replaceAll(' ', '').replaceAll('\u00A0', '');
  final m = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$').firstMatch(s);
  if (m == null) throw const FormatException('请输入金额，如 1234.56');
  final intPart = int.parse(m.group(1)!);
  if (intPart > 999999999999) throw const FormatException('金额过大');
  final jiao = m.group(2) != null && m.group(2)!.isNotEmpty ? int.parse(m.group(2)!.padRight(2, '0')[0]) : 0;
  final fen = m.group(2) != null && m.group(2)!.length > 1 ? int.parse(m.group(2)!.padRight(2, '0')[1]) : 0;

  final buf = StringBuffer();
  if (intPart == 0) {
    buf.write('零元');
  } else {
    final groups = <int>[];
    var n = intPart;
    while (n > 0) { groups.add(n % 10000); n ~/= 10000; }
    const bigUnits = ['', '万', '亿', '兆'];
    var needZero = false;
    for (int i = groups.length - 1; i >= 0; i--) {
      final sec = groups[i];
      if (sec == 0) { needZero = true; continue; }
      if (needZero && buf.isNotEmpty) buf.write('零');
      needZero = false;
      buf.write('${_cnSection(sec)}${bigUnits[i]}');
    }
    buf.write('元');
  }
  if (jiao == 0 && fen == 0) {
    buf.write('整');
  } else {
    if (jiao > 0) {
      buf.write('${_cnDigits[jiao]}角');
    } else {
      // 角位为零而分位非零时，元后必须补「零」，如「壹元零伍分」
      buf.write('零');
    }
    if (fen > 0) buf.write('${_cnDigits[fen]}分');
  }
  return buf.toString();
}

String countdownText(DateTime target, [DateTime? now]) {
  final d = target.difference(now ?? DateTime.now());
  if (d.inSeconds <= 0) return '时间已到';
  final days = d.inDays;
  final hours = d.inHours % 24;
  final minutes = d.inMinutes % 60;
  final seconds = d.inSeconds % 60;
  if (days > 0) return '$days 天 ${_p(hours)}:${_p(minutes)}:${_p(seconds)}';
  return '${_p(hours)}:${_p(minutes)}:${_p(seconds)}';
}


// ============ 文本类工具增强（2.31.11） ============

/// 给非空行加行号；[skipBlank] 为 true 时空行不编号但保留行位置。
String numberLines(String s, {bool skipBlank = true}) {
  final lines = const LineSplitter().convert(s);
  var n = 0;
  return lines.map((l) {
    if (skipBlank && l.trim().isEmpty) return l;
    n++;
    return '$n. $l';
  }).join('\n');
}

/// 逐行反转字符但保持行序，适合多行密文与排版调试。
String reverseEachLine(String s) =>
    const LineSplitter().convert(s).map(reverseText).join('\n');

/// 按空白切词后倒序输出，保留中文词组与英文单词完整性。
String reverseWords(String s) => s
    .trim()
    .split(RegExp(r'\s+'))
    .where((w) => w.isNotEmpty)
    .toList()
    .reversed
    .join(' ');

/// 压缩行内连续空白（含全角空格与制表符），保留段落换行。
String squeezeSpaces(String s) => const LineSplitter()
    .convert(s)
    .map((l) => l.replaceAll(RegExp(r'[\s\u3000]+'), ' ').trim())
    .join('\n');

/// 只删除每行行尾空白，保留空行与行首缩进。
String trimLineEnds(String s) => const LineSplitter()
    .convert(s)
    .map((l) => l.replaceFirst(RegExp(r'[ \t\u3000]+$'), ''))
    .join('\n');

/// 忽略大小写与首尾空白按行去重，保留首次出现的原始写法。
String dedupeLinesIgnoreCase(String s) {
  final seen = <String>{};
  final out = <String>[];
  for (final line in cleanLines(s).split('\n')) {
    if (seen.add(line.toLowerCase())) out.add(line);
  }
  return out.join('\n');
}

/// 统计一段文本里重复出现的非空行（按原文精确比较）。
String duplicateLines(String s) {
  final counts = <String, int>{};
  for (final line in cleanLines(s).split('\n')) {
    counts[line] = (counts[line] ?? 0) + 1;
  }
  final out = counts.entries.where((e) => e.value > 1)
      .map((e) => '${e.key} ×${e.value}').toList();
  return out.isEmpty ? '没有重复行' : out.join('\n');
}

/// 拆分标识符与自然语言词：中文按连续词组成词，英文按驼峰 / 数字边界再切分，
/// 这样「helloWorld 测试」与「hello_world test」都能得到干净的单词序列。
List<String> _textWords(String s) {
  final out = <String>[];
  for (final m in RegExp(r'[A-Za-z0-9]+|[\u4e00-\u9fff]+').allMatches(s)) {
    final w = m.group(0)!;
    if (RegExp(r'^[A-Za-z0-9]+$').hasMatch(w)) {
      out.addAll(w.split(RegExp(
          r'(?<=[a-z0-9])(?=[A-Z])|(?<=[A-Z])(?=[A-Z][a-z])|(?<=[A-Za-z])(?=[0-9])|(?<=[0-9])(?=[A-Za-z])')));
    } else {
      out.add(w);
    }
  }
  return out.where((e) => e.isNotEmpty).toList();
}

String snakeCase(String s) => _textWords(s).map((w) => w.toLowerCase()).join('_');

String camelCase(String s) {
  final w = _textWords(s).map((v) => v.toLowerCase()).toList();
  if (w.isEmpty) return '';
  return w.first + w.skip(1).map((v) => v.isEmpty ? '' : v[0].toUpperCase() + v.substring(1)).join();
}

String sentenceCase(String s) {
  var capNext = true;
  final buf = StringBuffer();
  for (final unit in s.runes) {
    final ch = String.fromCharCode(unit);
    if (capNext && RegExp(r'[A-Za-z]').hasMatch(ch)) {
      buf.write(ch.toUpperCase());
      capNext = false;
    } else {
      buf.write(ch.toLowerCase());
      if (RegExp(r'[.!?。！？\n]').hasMatch(ch)) capNext = true;
    }
  }
  return buf.toString();
}

/// 详细文本指标：字符、中文、英文单词、行、非空行、段落与 UTF-8 字节。
/// 返回 [图标, 名称, 数值] 三元组列表，供字数统计面板直接渲染。
List<List<String>> countDetails(String raw) {
  final chars = raw.runes.length;
  final han = RegExp(r'[\u4e00-\u9fff]').allMatches(raw).length;
  final latin = RegExp(r'[A-Za-z0-9_]+').allMatches(raw).length;
  final lines = raw.isEmpty ? 0 : const LineSplitter().convert(raw).length;
  final nonEmpty = cleanLines(raw).isEmpty ? 0 : cleanLines(raw).split('\n').length;
  final paragraphs = raw.trim().isEmpty
      ? 0
      : raw.trim().split(RegExp(r'\n\s*\n')).where((p) => p.trim().isNotEmpty).length;
  final bytes = utf8.encode(raw).length;
  final noSpace = raw.replaceAll(RegExp(r'\s'), '').runes.length;
  return [
    ['number', '字符总数', '$chars'],
    ['textAlign', '不含空白', '$noSpace'],
    ['textformat', '中文字', '$han'],
    ['textformat', '英文 / 数字词', '$latin'],
    ['textAlign', '总行数', '$lines'],
    ['checkList', '非空行', '$nonEmpty'],
    ['docText', '段落数', '$paragraphs'],
    ['docOnDoc', 'UTF-8 字节', '$bytes'],
  ];
}

/// JSON 结构统计：对象、数组、键与文本行数，帮助快速校验大段数据。
Result jsonStats(String raw) {
  final base = fmtJSON(raw);
  if (!base.ok) return base;
  final data = jsonDecode(raw);
  var objects = 0, arrays = 0, keys = 0, scalars = 0;
  void walk(dynamic node) {
    if (node is Map) {
      objects++;
      keys += node.length;
      for (final v in node.values) { walk(v); }
    } else if (node is List) {
      arrays++;
      for (final v in node) { walk(v); }
    } else {
      scalars++;
    }
  }
  walk(data);
  return Result.ok('对象 $objects · 数组 $arrays · 键 $keys · 值 $scalars');
}

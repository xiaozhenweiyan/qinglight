import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'chrono.dart';
import 'glass.dart';
import 'icons.dart';
import 'notes_app.dart';
import 'pickers.dart';
import 'pomodoro.dart';
import 'registry.dart';
import 'theme.dart';
import 'tools.dart';
import 'visual_tools.dart';
import 'widgets.dart';

String _ok(Result r) {
  if (r.ok) return r.text ?? '';
  throw FormatException(r.err ?? '无法处理');
}

/// 内置工具注册表。
/// 每个工具只通过 toolRegistry.register(...) 注入一次；
/// 首页、布局、搜索、最近、弹层均从注册表自动派生，不写任何 id 分支。
/// 分类由每个工具的 group 字段决定，新增分类会自动出现在目录里。
void registerBuiltInTools(ToolRegistry reg) {
  reg
    // ============ 日常（置顶） ============
    ..register(QToolSpec(
      'note', '随手记', '日常', '本机保存的笔记列表', 'note',
      keywords: ['备忘', '笔记', '记录', '随手记', '记事'],
      build: (ctx) => NotesApp(ctx: ctx),
      standalone: true,
    ))
    ..register(QToolSpec(
      'hourglass', '计时与秒表', '日常', '倒计时沙漏与机械秒表', 'hourglass',
      keywords: ['倒计时', '秒表', '计时', '计次', '沙漏', '时间', '剩余', '天数', '目标', '日期', '秒数'],
      build: (ctx) => ChronoPanel(ctx: ctx),
    ))
    ..register(QToolSpec(
      'discount', '折扣计算', '日常', '原价与折扣，算出折后价', 'percent',
      keywords: ['折扣', '打折', '原价', '省钱', '价格'],
      build: (ctx) => _DiscountPanel(ctx: ctx),
    ))
    ..register(QToolSpec(
      'bmi', 'BMI 计算', '日常', '身高体重与体型区间', 'calc',
      keywords: ['bmi', '身高', '体重', '体型', '健康'],
      build: (ctx) => _BmiPanel(ctx: ctx),
    ))
    ..register(QToolSpec(
      'rmb', '金额大写', '日常', '数字金额转人民币大写', 'rmb',
      keywords: ['大写', '金额', '人民币', '财务', '报销'],
      build: (ctx) => _RmbPanel(ctx: ctx),
    ))
    ..register(QToolSpec(
      'pomodoro', '番茄钟', '日常', '专注与休息交替，机械定时器', 'tomato',
      keywords: ['番茄钟', '番茄', '专注', '休息', 'pomodoro', '计时', '番茄工作法'],
      build: (ctx) => PomodoroPanel(ctx: ctx),
    ))
    // ============ 文本（2.31.11 全部增强） ============
    ..register(QToolSpec(
      'json', 'JSON 格式化', '文本', '缩进、压缩、校验与结构统计', 'braces',
      keywords: ['格式化', '缩进', '压缩', '校验', 'json', '统计', '转义'],
      form: ToolForm(
        fieldIcon: 'docText', fieldLabel: '输入', hint: '粘贴 JSON 内容',
        live: true,
        actions: [
          ToolAction('textAlign', '格式化', (s) => _ok(fmtJSON(s)), solid: true, minWidth: 74),
          ToolAction('compress', '压缩', (s) => _ok(fmtJSON(s, minify: true)), minWidth: 74),
          ToolAction('number', '统计', (s) => _ok(jsonStats(s)), minWidth: 74),
          ToolAction('docText', '转义', jsonEncode, minWidth: 74),
        ],
      ),
      instant: (s) => ((s.startsWith('{') && s.endsWith('}')) ||
              (s.startsWith('[') && s.endsWith(']')))
          ? fmtJSON(s)
          : null,
    ))
    ..register(QToolSpec(
      'count', '字数统计', '文本', '字符、词、段落与字节明细', 'textAlign',
      keywords: ['字数', '字符', '行数', '字节', '统计', '段落', '中文'],
      build: (ctx) => _CountPanel(ctx: ctx),
      instant: (raw) => fmtCount(raw),
      fallback: true,
    ))
    ..register(QToolSpec(
      'case', '大小写转换', '文本', '首字母、大小写、下划线与驼峰', 'textformat',
      keywords: ['大小写', '大写', '小写', '首字母', '驼峰', '下划线', '句首'],
      form: ToolForm(
        fieldIcon: 'textformat', fieldLabel: '文本', hint: '粘贴要转换的文字',
        actions: [
          ToolAction('textformat', '首字母', titleCase, solid: true, minWidth: 74),
          ToolAction('arrowUpRight', '大写', (s) => s.toUpperCase(), minWidth: 74),
          ToolAction('textAlign', '小写', (s) => s.toLowerCase(), minWidth: 74),
          ToolAction('textformat', '句首', sentenceCase, minWidth: 74),
          ToolAction('textformat', '下划线', snakeCase, minWidth: 74),
          ToolAction('textformat', '驼峰', camelCase, minWidth: 74),
        ],
      ),
    ))
    ..register(QToolSpec(
      'reverse', '文本反转', '文本', '整段、逐行与按词倒序', 'swap',
      keywords: ['反转', '倒序', '倒着', '逐行', '词序'],
      form: ToolForm(
        fieldIcon: 'textformat', fieldLabel: '文本', hint: '输入要反转的文字',
        actions: [
          ToolAction('swap', '反转', reverseText, solid: true, minWidth: 88),
          ToolAction('textAlign', '逐行反转', reverseEachLine, minWidth: 88),
          ToolAction('shuffle', '按词倒序', reverseWords, minWidth: 88),
        ],
      ),
    ))
    ..register(QToolSpec(
      'trim', '清理空行', '文本', '去空行、压空格与去行尾空白', 'eraser',
      keywords: ['空行', '清理', '空白', '整理', '空格', '缩进'],
      form: ToolForm(
        fieldIcon: 'eraser', fieldLabel: '文本', hint: '粘贴含空行或多余空格的文本',
        actions: [
          ToolAction('eraser', '清理空行', cleanLines, solid: true, minWidth: 84),
          ToolAction('compress', '压缩空格', squeezeSpaces, minWidth: 84),
          ToolAction('textAlign', '去行尾空', trimLineEnds, minWidth: 84),
        ],
      ),
    ))
    ..register(QToolSpec(
      'dedupe', '文本去重', '文本', '按行去重、忽略大小写与查重', 'docOnDoc',
      keywords: ['去重', '重复', '行', '查重'],
      form: ToolForm(
        fieldIcon: 'docOnDoc', fieldLabel: '文本', hint: '每行一条，自动去掉重复项',
        actions: [
          ToolAction('docOnDoc', '去重', dedupeLines, solid: true, minWidth: 84),
          ToolAction('textformat', '忽略大小写', dedupeLinesIgnoreCase, minWidth: 96),
          ToolAction('number', '查重', duplicateLines, minWidth: 74),
        ],
      ),
    ))
    ..register(QToolSpec(
      'replace', '文本替换', '文本', '查找并批量替换，可区分大小写', 'swap',
      keywords: ['替换', '查找', '批量', '改字'],
      build: (ctx) => _ReplacePanel(ctx: ctx),
    ))
    ..register(QToolSpec(
      'numberLines', '行号标注', '文本', '批量加行号或清除行号', 'listNum',
      keywords: ['行号', '编号', '序号', '列表'],
      form: ToolForm(
        fieldIcon: 'listNum', fieldLabel: '文本', hint: '每行一条，自动加上序号',
        actions: [
          ToolAction('listNum', '加行号', numberLines, solid: true, minWidth: 84),
          ToolAction('eraser', '清行号',
            (s) => s.replaceAllMapped(RegExp(r'^\s*\d+[.)、]\s*', multiLine: true), (_) => ''),
            minWidth: 84),
        ],
      ),
    ))
    // ============ 编码 ============
    ..register(QToolSpec(
      'base64', 'Base64', '编码', '文本编码与解码', 'lock',
      keywords: ['base64', '编码', '解码'],
      form: ToolForm(
        fieldIcon: 'lock', fieldLabel: '文本或 Base64', hint: '粘贴文本或 Base64 字符串',
        actions: [
          ToolAction('lock', '编码', base64EncodeText, solid: true),
          ToolAction('lockOpen', '解码', base64DecodeText),
        ],
      ),
    ))
    ..register(QToolSpec(
      'url', 'URL 编解码', '编码', '链接与参数转义', 'link',
      keywords: ['url', '链接', '编码', '解码', '参数'],
      form: ToolForm(
        fieldIcon: 'link', fieldLabel: 'URL 或参数', hint: '粘贴链接或需转义的参数',
        actions: [
          ToolAction('lock', '编码', encodeURIComponent, solid: true),
          ToolAction('lockOpen', '解码', decodeURIComponent),
        ],
      ),
      instant: (s) {
        if (!RegExp(r'^https?://', caseSensitive: false).hasMatch(s)) return null;
        try {
          final u = Uri.parse(s);
          final path = u.path == '/' ? '' : u.path;
          return Result.ok('${u.host}$path${u.hasQuery ? '?${u.query}' : ''}');
        } catch (_) {
          return null;
        }
      },
    ))
    ..register(QToolSpec(
      'hex', '十六进制', '编码', 'UTF-8 文本与 HEX 互转', 'hex',
      keywords: ['hex', '十六进制', '字节', '编码'],
      form: ToolForm(
        fieldIcon: 'hex', fieldLabel: '文本或 HEX', hint: '输入文字或类似 48 65 6C 6C 6F',
        actions: [
          ToolAction('lock', '转 HEX', textToHex, solid: true),
          ToolAction('lockOpen', '转文本', hexToText),
        ],
      ),
    ))
    ..register(QToolSpec(
      'morse', '摩斯电码', '编码', '字母数字的点和划互转', 'morse',
      keywords: ['摩斯', '电码', 'morse'],
      form: ToolForm(
        fieldIcon: 'morse', fieldLabel: '文本或电码', hint: '输入 SOS 或 ... --- ...',
        actions: [
          ToolAction('lock', '转电码', toMorse, solid: true),
          ToolAction('lockOpen', '转文本', fromMorse),
        ],
      ),
    ))
    // ============ 时间 ============
    ..register(QToolSpec(
      'timestamp', '时间戳', '时间', '秒 / 毫秒与日期互转', 'clock',
      keywords: ['时间戳', '时间', '日期', '秒', '毫秒'],
      build: (ctx) => _TimestampPanel(ctx: ctx),
      instant: (s) => RegExp(r'^\d{9,13}$').hasMatch(s) ? fmtStamp(s) : null,
    ))
    ..register(QToolSpec(
      'datediff', '日期间隔', '时间', '距今天数或两个日期相差', 'date',
      keywords: ['日期', '天数', '间隔', '倒计时', '相差'],
      build: (ctx) => _DateDiffPanel(ctx: ctx),
    ))
    // ============ 计算 ============
    ..register(QToolSpec(
      'calc', '计算器', '计算', '四则、括号与乘方运算', 'calc',
      keywords: ['计算', '算式', '加减乘除', '计算器'],
      build: (ctx) => _CalcPanel(ctx: ctx),
    ))
    ..register(QToolSpec(
      'percent', '百分比', '计算', '占比、求百分比与增长率', 'percent',
      keywords: ['百分比', '占比', '增长率', '%'],
      build: (ctx) => _PercentPanel(ctx: ctx),
    ))
    ..register(QToolSpec(
      'unit', '单位换算', '计算', '常用长度、重量与温度', 'swap',
      keywords: ['单位', '换算', '公里', '英里', '斤', '温度', '华氏'],
      build: (ctx) => _UnitPanel(ctx: ctx),
    ))
    // ============ 设计（2.31.12：合并颜色与互补色，新增像素与拼豆） ============
    ..register(QToolSpec(
      'color', '颜色调色台', '设计', 'HEX / RGB 调色与互补色', 'drop',
      keywords: ['颜色', '颜色转换', '互补色', '反相', '灰度', 'hex', 'rgb', '色值', '色号', '调色'],
      build: (ctx) => _ColorPanel(ctx: ctx),
      instant: (s) => RegExp(r'^#?([0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$').hasMatch(s)
          ? fmtColor(s)
          : null,
    ))
    ..register(QToolSpec(
      'pixel', '像素转化', '设计', '图片转无锯齿像素画', 'squares',
      keywords: ['像素', '像素画', '图片', '马赛克', '像素风', '转化'],
      build: (ctx) => PixelConvertPanel(ctx: ctx),
    ))
    ..register(QToolSpec(
      'bead', '拼豆转化', '设计', '图片转拼豆色号图纸与用量', 'table',
      keywords: ['拼豆', '豆子', '图纸', '色号', '图片', '手工'],
      build: (ctx) => BeadConvertPanel(ctx: ctx),
    ))
    // ============ 效率 ============
    ..register(QToolSpec(
      'password', '密码生成', '效率', '自定义长度的随机密码', 'key',
      keywords: ['密码', '随机', '生成', '口令'],
      build: (ctx) => _PasswordPanel(ctx: ctx),
    ))
    ..register(QToolSpec(
      'pick', '随机抽选', '效率', '从多行选项里随机挑一个', 'shuffle',
      keywords: ['随机', '抽选', '抽签', '决定', '选择'],
      form: ToolForm(
        fieldIcon: 'shuffle', fieldLabel: '选项', hint: '每行写一个选项',
        multiLine: true,
        actions: [ToolAction('shuffle', '抽一个', randomPick, solid: true)],
      ),
    ))
    ..register(QToolSpec(
      'split', 'AA 分账', '效率', '按人数均摊金额', 'split',
      keywords: ['aa', '分账', '均摊', '转账', '金额'],
      build: (ctx) => _SplitPanel(ctx: ctx),
    ));
}

class _CountPanel extends StatefulWidget {
  final ToolContext ctx;
  const _CountPanel({Key? key, required this.ctx}) : super(key: key);
  @override
  State<_CountPanel> createState() => _CountPanelState();
}

class _CountPanelState extends State<_CountPanel> {
  late final TextEditingController _in;
  @override
  void initState() {
    super.initState();
    _in = TextEditingController(text: widget.ctx.seed);
  }
  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }
  @override
  Widget build(BuildContext context) {
    final p = widget.ctx.p;
    final rows = countDetails(_in.text);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      FieldLabel('textAlign', '粘贴文本（实时统计）', p: p, first: true),
      FieldBox(controller: _in, onChanged: (_) => setState(() {}), p: p,
        multiLine: true, minHeight: 96),
      const SizedBox(height: 10),
      QGlassButton('docOnDoc', '复制统计', p: p, minWidth: 0, height: 40,
        onTap: () async {
          final text = rows.map((r) => '${r[1]}：${r[2]}').join('\n');
          widget.ctx.onToast('已复制统计结果');
          await Clipboard.setData(ClipboardData(text: text));
        }),
      const SizedBox(height: 10),
      Group(p: p, bottomGap: 20, child: Column(children: [
        for (final r in rows) KVRow(r[0], r[1], r[2], p: p),
      ])),
    ]);
  }
}

/// 文本替换：查找 + 替换双输入，支持区分大小写开关、命中次数统计与一键复制。
class _ReplacePanel extends StatefulWidget {
  final ToolContext ctx;
  const _ReplacePanel({Key? key, required this.ctx}) : super(key: key);
  @override
  State<_ReplacePanel> createState() => _ReplacePanelState();
}

class _ReplacePanelState extends State<_ReplacePanel> {
  late final TextEditingController _text;
  late final TextEditingController _from;
  late final TextEditingController _to;
  bool _caseSensitive = false;
  ToolContext get ctx => widget.ctx;
  QPalette get p => ctx.p;

  @override
  void initState() {
    super.initState();
    _text = TextEditingController(text: ctx.seed);
    _from = TextEditingController();
    _to = TextEditingController();
  }

  @override
  void dispose() {
    _text.dispose();
    _from.dispose();
    _to.dispose();
    super.dispose();
  }

  int get _hits {
    final from = _from.text;
    if (from.isEmpty || _text.text.isEmpty) return 0;
    final src = _caseSensitive ? _text.text : _text.text.toLowerCase();
    final needle = _caseSensitive ? from : from.toLowerCase();
    return src.split(needle).length - 1;
  }

  String get _output {
    final from = _from.text;
    if (from.isEmpty || _text.text.isEmpty) return _text.text;
    if (!_caseSensitive) {
      return _text.text.replaceAllMapped(
        RegExp(RegExp.escape(from), caseSensitive: false),
        (_) => _to.text,
      );
    }
    return _text.text.replaceAll(from, _to.text);
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    FieldLabel('docText', '原文', p: p, first: true),
    FieldBox(key: const ValueKey('replace-input'), controller: _text,
      onChanged: (_) => setState(() {}), p: p, multiLine: true, minHeight: 96),
    const SizedBox(height: 10),
    FieldLabel('search', '查找内容', p: p),
    FieldBox(key: const ValueKey('replace-from'), controller: _from,
      onChanged: (_) => setState(() {}), p: p, hint: '输入要查找的文字'),
    const SizedBox(height: 10),
    FieldLabel('swap', '替换为', p: p),
    FieldBox(key: const ValueKey('replace-to'), controller: _to,
      onChanged: (_) => setState(() {}), p: p, hint: '留空表示删除查找到的内容'),
    const SizedBox(height: 10),
    Row(children: [
      QPressable(p: p, borderRadius: BorderRadius.circular(999),
        onTap: () => setState(() => _caseSensitive = !_caseSensitive),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: _caseSensitive ? p.accentWash : p.field,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: _caseSensitive ? p.accentLine : p.hairline, width: 0.8),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            QIcon('textformat', size: 13,
              color: _caseSensitive ? p.accent : p.label3, strokeWidth: 2),
            const SizedBox(width: 5),
            Text('区分大小写：${_caseSensitive ? '开' : '关'}',
              style: QType.sub.copyWith(
                color: _caseSensitive ? p.accent : p.label2, fontSize: 12)),
          ]),
        ),
      ),
      const Spacer(),
      Text('命中 $_hits 处', style: QType.sub.copyWith(color: p.label3, fontSize: 12)),
    ]),
    const SizedBox(height: 14),
    QResultCard(
      key: const ValueKey('replace-result'),
      title: '替换结果',
      value: _from.text.isEmpty ? '' : _output,
      hint: '填入查找内容后自动显示替换结果',
      ctx: ctx,
    ),
  ]);
}

/// 颜色调色台：合并「颜色转换」与「互补色」，新增 HEX / RGB 直接输入调色。
/// 知道色号的人可以直接输入看效果，也可以拖动色轮选色，并一键复制原色 / 互补色 / 灰度色。
class _ColorPanel extends StatefulWidget {
  final ToolContext ctx;
  const _ColorPanel({Key? key, required this.ctx}) : super(key: key);
  @override
  State<_ColorPanel> createState() => _ColorPanelState();
}

class _ColorPanelState extends State<_ColorPanel> {
  late final TextEditingController _hex;
  late final TextEditingController _r;
  late final TextEditingController _g;
  late final TextEditingController _b;
  Color _color = const Color(0xFFB54D08);
  String? _copied;
  String? _inputError;

  ToolContext get ctx => widget.ctx;
  QPalette get p => ctx.p;

  Color get _inverse => Color.fromARGB(
      255, 255 - _color.red, 255 - _color.green, 255 - _color.blue);
  Color get _gray {
    final v = (_color.red * 0.299 + _color.green * 0.587 + _color.blue * 0.114).round();
    return Color.fromARGB(255, v, v, v);
  }

  String get _hsl {
    final h = HSLColor.fromColor(_color);
    return 'hsl(${h.hue.round()}°, ${(h.saturation * 100).round()}%, ${(h.lightness * 100).round()}%)';
  }

  @override
  void initState() {
    super.initState();
    final seed = ctx.seed.trim();
    final m = RegExp(r'^#?([0-9a-fA-F]{6})$').firstMatch(seed);
    final rgb = RegExp(r'^rgb\(\s*(\d{1,3})\s*,\s*(\d{1,3})\s*,\s*(\d{1,3})\s*\)$')
        .firstMatch(seed);
    if (m != null) {
      _color = Color(0xFF000000 | int.parse(m.group(1)!, radix: 16));
    } else if (rgb != null) {
      _color = Color.fromRGBO(
        int.parse(rgb.group(1)!).clamp(0, 255),
        int.parse(rgb.group(2)!).clamp(0, 255),
        int.parse(rgb.group(3)!).clamp(0, 255),
        1,
      );
    }
    _hex = TextEditingController(text: QColorPicker.hexOf(_color));
    _r = TextEditingController(text: '${_color.red}');
    _g = TextEditingController(text: '${_color.green}');
    _b = TextEditingController(text: '${_color.blue}');
  }

  @override
  void dispose() {
    _hex.dispose();
    _r.dispose();
    _g.dispose();
    _b.dispose();
    super.dispose();
  }

  void _apply(Color c, {bool syncFields = true}) {
    if (!mounted) return;
    setState(() {
      _color = c;
      _copied = null;
      _inputError = null;
      if (syncFields) {
        _hex.text = QColorPicker.hexOf(c);
        _r.text = '${c.red}';
        _g.text = '${c.green}';
        _b.text = '${c.blue}';
      }
    });
  }

  void _fromHex(String s) {
    final r = fmtColor(s);
    if (!r.ok || r.hex == null) {
      if (mounted) setState(() => _inputError = r.err ?? '色号格式有误');
      return;
    }
    _apply(Color(0xFF000000 | int.parse(r.hex!.substring(1), radix: 16)));
  }

  void _fromRgb() {
    final cr = int.tryParse(_r.text.trim());
    final cg = int.tryParse(_g.text.trim());
    final cb = int.tryParse(_b.text.trim());
    if (cr == null || cg == null || cb == null ||
        cr < 0 || cr > 255 || cg < 0 || cg > 255 || cb < 0 || cb > 255) {
      if (mounted) setState(() => _inputError = 'R / G / B 请填 0~255 的整数');
      return;
    }
    if (!mounted) return;
    setState(() {
      _color = Color.fromRGBO(cr, cg, cb, 1);
      _hex.text = QColorPicker.hexOf(_color);
      _copied = null;
      _inputError = null;
    });
  }

  Future<void> _copy(String key, Color c) async {
    final text = QColorPicker.hexOf(c);
    if (mounted) setState(() => _copied = key);
    ctx.onToast('已复制 $text');
    await Clipboard.setData(ClipboardData(text: text));
  }

  Widget _colorCard(String key, String title, Color c) {
    final done = _copied == key;
    return QPressable(
      p: p,
      key: ValueKey('complement-card-$key'),
      borderRadius: BorderRadius.circular(QMetrics.radius),
      onTap: () => _copy(key, c),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: p.field,
          borderRadius: BorderRadius.circular(QMetrics.radius),
          border: Border.all(color: p.hairline, width: 0.6),
        ),
        child: Row(children: [
          Container(width: 40, height: 40,
            decoration: BoxDecoration(
              color: c, borderRadius: BorderRadius.circular(10),
              border: Border.all(color: p.hairlineStrong, width: 0.8))),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: QType.sub.copyWith(color: p.label2, fontSize: 12)),
            const SizedBox(height: 2),
            Text(QColorPicker.hexOf(c),
              style: QType.mono.copyWith(color: p.label, fontSize: 15)),
            Text(QColorPicker.rgbOf(c),
              style: QType.monoSmall.copyWith(color: p.label3, fontSize: 11)),
          ])),
          QIcon(done ? 'checkmark' : 'docOnDoc', size: 15,
            color: done ? p.success : p.accent, strokeWidth: 2),
        ]),
      ),
    );
  }

  Widget _rgbInput(String label, TextEditingController controller, Key key) => Expanded(
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: QType.sub.copyWith(color: p.label3, fontSize: 11)),
      const SizedBox(height: 4),
      FieldBox(key: key, controller: controller, p: p,
        minHeight: 42, onChanged: (_) => _fromRgb()),
    ]),
  );

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    FieldLabel('drop', '输入色号或拖动色轮调色', p: p, first: true),
    Group(p: p, bottomGap: 14, child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            key: const ValueKey('color-tool-preview'),
            width: 52, height: 52,
            decoration: BoxDecoration(
              color: _color, borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.hairlineStrong, width: 0.8)),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(QColorPicker.hexOf(_color),
              style: QType.mono.copyWith(color: p.label, fontSize: 17)),
            const SizedBox(height: 2),
            Text('${QColorPicker.rgbOf(_color)} · $_hsl',
              style: QType.monoSmall.copyWith(color: p.label2, fontSize: 11)),
          ])),
        ]),
        const SizedBox(height: 12),
        Text('HEX 色号（支持 #F97316 / #F73 / F97316）',
          style: QType.sub.copyWith(color: p.label3, fontSize: 11)),
        const SizedBox(height: 4),
        FieldBox(
          key: const ValueKey('color-hex-input'),
          controller: _hex, p: p, hint: '#B54D08',
          onChanged: _fromHex,
        ),
        const SizedBox(height: 10),
        Text('RGB 通道（0~255）',
          style: QType.sub.copyWith(color: p.label3, fontSize: 11)),
        const SizedBox(height: 4),
        Row(children: [
          _rgbInput('R 红', _r, const ValueKey('color-r-input')),
          const SizedBox(width: 8),
          _rgbInput('G 绿', _g, const ValueKey('color-g-input')),
          const SizedBox(width: 8),
          _rgbInput('B 蓝', _b, const ValueKey('color-b-input')),
        ]),
        if (_inputError != null) ...[
          const SizedBox(height: 8),
          Text(_inputError!, style: QType.sub.copyWith(color: p.destructive, fontSize: 12)),
        ],
      ]),
    )),
    FieldLabel('paintbrush', '色轮与预设色（拖动或点选）', p: p),
    Group(p: p, bottomGap: 14, child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      child: QColorPicker(
        key: const ValueKey('color-tool-picker'),
        color: _color,
        onChanged: (c) => _apply(c),
        wheelKey: const ValueKey('color-tool-wheel'),
        onToast: ctx.onToast,
        p: p,
      ),
    )),
    FieldLabel('invert', '点色卡一键复制', p: p),
    _colorCard('origin', '原色', _color),
    const SizedBox(height: 8),
    _colorCard('inverse', '互补色', _inverse),
    const SizedBox(height: 8),
    _colorCard('gray', '灰度色', _gray),
    const SizedBox(height: 12),
    QResultCard(
      key: const ValueKey('color-tool-result'),
      ctx: ctx,
      title: '完整色值',
      value: '${QColorPicker.hexOf(_color)} · ${QColorPicker.rgbOf(_color)} · $_hsl',
      hint: '输入色号或点选颜色后自动显示',
    ),
  ]);
}

class _PasswordPanel extends StatefulWidget {
  final ToolContext ctx;
  const _PasswordPanel({Key? key, required this.ctx}) : super(key: key);
  @override
  State<_PasswordPanel> createState() => _PasswordPanelState();
}

class _PasswordPanelState extends State<_PasswordPanel> {
  int _len = 16;
  String _out = '';
  ToolContext get ctx => widget.ctx;
  QPalette get p => ctx.p;

  @override
  void initState() {
    super.initState();
    _gen();
  }
  void _gen() => setState(() => _out = generatePassword(_len));
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    FieldLabel('key', '长度', p: p, first: true),
    Group(p: p, bottomGap: 0, child: KVRow('number', '字符数', '$_len', p: p)),
    Padding(
      padding: const EdgeInsets.fromLTRB(0, 16, 0, 4),
      child: Slider(
        value: _len.toDouble(), min: 8, max: 40, divisions: 32,
        activeColor: p.accentFill, inactiveColor: p.field,
        onChanged: (v) => setState(() { _len = v.round(); _gen(); }),
      ),
    ),
    ButtonRow(children: [
      QButton('arrowClockwise', '重新生成', p: p, solid: true, onTap: _gen),
      QButton('docOnDoc', '复制', p: p, onTap: () async {
        await Clipboard.setData(ClipboardData(text: _out));
        ctx.onToast('已复制到剪贴板');
      }),
    ]),
    FieldLabel('key', '密码', p: p),
    OutputBox(_out, p: p, minHeight: 60, large: true),
  ]);
}

/// 折扣计算：原价单独输入，折扣用滑块 + 快捷档位选择；
/// 支持「按折扣 / 满减凑单 / 方案比价」三种场景与纸感明细账单。
class _DiscountPanel extends StatefulWidget {
  final ToolContext ctx;
  const _DiscountPanel({Key? key, required this.ctx}) : super(key: key);
  @override
  State<_DiscountPanel> createState() => _DiscountPanelState();
}

class _DiscountPanelState extends State<_DiscountPanel> {
  late final TextEditingController _price;
  late final TextEditingController _qtyInput;
  /// 80 表示 8 折（80%），与 discountPrice 的百分比规则一致
  int _off = 80;
  int _mode = 0; // 0 按折扣 / 1 满减 / 2 比一比
  int _qty = 1;
  int _threshold = 300;
  int _cut = 50;

  static const Map<String, int> _quick = {
    '5折': 50, '6折': 60, '7折': 70, '7.5折': 75, '8折': 80,
    '8.5折': 85, '9折': 90, '9.5折': 95, '原价': 100,
  };
  static const Map<String, List<int>> _fullQuick = {
    '满200减30': [200, 30],
    '满300减50': [300, 50],
    '满500减100': [500, 100],
    '满1000减200': [1000, 200],
  };
  static final List<int> _thresholds = [for (var v = 50; v <= 2000; v += 50) v];
  static final List<int> _cuts = [for (var v = 10; v <= 300; v += 10) v];
  static final List<int> _qtys = [for (var v = 1; v <= 99; v++) v];
  /// 滚轮默认 1..99；直接输入超过 99 时把当前件数追加为末项，输入不设上限
  List<int> get _qtyOptions => _qty > 99 ? [..._qtys, _qty] : _qtys;

  ToolContext get ctx => widget.ctx;
  QPalette get p => ctx.p;

  @override
  void initState() {
    super.initState();
    _price = TextEditingController(text: ctx.seed);
    _qtyInput = TextEditingController(text: '1');
  }
  @override
  void dispose() {
    _price.dispose();
    _qtyInput.dispose();
    super.dispose();
  }

  /// 直接输入件数失焦或提交后只收敛空值 / 非正数，不设上限
  void _normalizeQty() {
    final n = int.tryParse(_qtyInput.text.replaceAll(',', '').trim());
    final next = (n == null || n < 1) ? 1 : n;
    _qty = next;
    _qtyInput.text = '$next';
    _qtyInput.selection = TextSelection.fromPosition(TextPosition(offset: _qtyInput.text.length));
    setState(() {});
  }

  String get _offLabel => _off % 10 == 0 ? '${_off ~/ 10}折' : '${_off / 10}折';
  String get _offText => _off % 10 == 0 ? '${_off ~/ 10} 折' : '${_off / 10} 折';
  String get _fullLabel => '满$_threshold减$_cut';

  /// 原价清洗：去掉货币符号与千分位，避免逗号被拆成第二个参数。
  String get _cleanPrice => _price.text.trim()
      .replaceAll('¥', '').replaceAll('￥', '').replaceAll('元', '')
      .replaceAll(',', '').replaceAll('，', '').trim();

  double? get _parsedPrice => double.tryParse(_cleanPrice);

  String get _value {
    final s = _cleanPrice;
    if (s.isEmpty) return '';
    try {
      return discountPrice('$s $_off', percent: true);
    } catch (_) {
      return '';
    }
  }

  String? get _error {
    final s = _cleanPrice;
    if (s.isEmpty) return null;
    try {
      discountPrice('$s $_off', percent: true);
      return null;
    } catch (e) {
      return e is FormatException ? e.message : '请检查原价';
    }
  }

  static String _money(num v) => '¥${v.toStringAsFixed(2)}';

  DiscountQuote? get _percentQuote {
    final price = _parsedPrice;
    if (price == null || price < 0 || _error != null) return null;
    return quotePercent(price, _off.toDouble());
  }

  DiscountQuote? get _reductionQuote {
    final price = _parsedPrice;
    if (price == null || price < 0 || _error != null) return null;
    return quoteReduction(price, _threshold.toDouble(), _cut.toDouble());
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    _modeBar(),
    FieldLabel('number', '原价（元）', p: p, first: true),
    FieldBox(
      key: const ValueKey('discount-price-input'),
      controller: _price, onChanged: (_) => setState(() {}), p: p,
      hint: '例如 299',
    ),
    if (_mode == 0 || _mode == 2) ...[
      FieldLabel('percent', '折扣（滑动选择）', p: p),
      _percentControls(),
    ],
    if (_mode == 1 || _mode == 2) ...[
      FieldLabel('tag', _mode == 1 ? '满减规则' : '满减方案（对比用）', p: p),
      _reductionControls(),
    ],
    const SizedBox(height: 10),
    if (_mode == 0) ...[
      QResultCard(title: '折后价', value: _value, error: _error,
        hint: '输入原价，滑动选择折扣后自动计算', ctx: ctx, large: true),
      if (_percentQuote != null) ...[
        const SizedBox(height: 12),
        _billCard(_percentQuote!, qty: _qty),
      ],
    ] else if (_mode == 1) _reductionResult()
    else _compareResult(),
  ]);

  Widget _modeBar() {
    final tabs = ['按折扣', '满减凑单', '比一比'];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        for (var i = 0; i < tabs.length; i++) ...[
          if (i > 0) const SizedBox(width: 22),
          QPressable(
            key: ValueKey('discount-mode-$i'),
            p: p, borderRadius: BorderRadius.circular(6),
            onTap: () => setState(() => _mode = i),
            child: Semantics(
              selected: _mode == i,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(2, 4, 2, 4),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(tabs[i], style: QType.headline.copyWith(
                    color: _mode == i ? p.accent : p.label2,
                    fontSize: 16, fontWeight: _mode == i ? FontWeight.w700 : FontWeight.w500)),
                  const SizedBox(height: 5),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: _mode == i ? 26 : 0, height: 2, color: p.accent,
                  ),
                ]),
              ),
            ),
          ),
        ],
      ]),
      const SizedBox(height: 8),
      QInkDivider(p),
    ]);
  }

  Widget _percentControls() {
    return QPaperCard(p: p, child: Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
        child: Row(children: [
          Text('当前 $_offText', style: QType.subBold.copyWith(color: p.accent)),
          const Spacer(),
          Text('立减 ${100 - _off}%', style: QType.sub.copyWith(color: p.label2)),
        ]),
      ),
      SizedBox(
        height: 36,
        child: Slider(
          key: const ValueKey('discount-slider'),
          value: _off.toDouble(), min: 1, max: 100, divisions: 99,
          label: _offText,
          activeColor: p.accentFill, inactiveColor: p.field,
          onChanged: (v) => setState(() => _off = v.round()),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
        child: QChoiceChips(
          options: _quick.keys.toList(),
          selected: _offLabel,
          onSelected: (k) => setState(() => _off = _quick[k]!),
          p: p,
        ),
      ),
      if (_mode == 0) ...[
        QInkDivider(p, indent: 10),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 14, 0),
          child: Row(children: [
            Text('购买件数', style: QType.subBold.copyWith(color: p.label2, fontSize: 12.5)),
            const Spacer(),
            Container(
              width: 48, height: 28,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                color: p.field, borderRadius: BorderRadius.circular(6),
                border: Border.all(color: p.hairline, width: 0.6)),
              child: TextField(
                key: const ValueKey('discount-qty-input'),
                controller: _qtyInput,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                onChanged: (v) {
                  final n = int.tryParse(v.replaceAll(',', '').trim());
                  if (n != null && n >= 1) setState(() => _qty = n);
                },
                onSubmitted: (_) => _normalizeQty(),
                style: QType.monoSmall.copyWith(
                  color: p.accent, fontSize: 13, fontWeight: FontWeight.w700),
                decoration: const InputDecoration(
                  isDense: true, contentPadding: EdgeInsets.zero,
                  border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none),
              ),
            ),
            const SizedBox(width: 4),
            Text('件', style: QType.sub.copyWith(color: p.label3, fontSize: 11.5)),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 4),
          child: QWheelColumn(
            key: const ValueKey('discount-qty-wheel'),
            wheelKey: const ValueKey('discount-qty-wheel-inner'),
            items: [for (final n in _qtyOptions) '$n 件'],
            selected: _qty > 99 ? 99 : _qty - 1,
            onSelected: (i) => setState(() {
              _qty = _qtyOptions[i];
              _qtyInput.text = '$_qty';
            }),
            p: p, height: 64, itemExtent: 26,
          ),
        ),
      ],
    ]));
  }

  Widget _reductionControls() {
    return QPaperCard(p: p, child: Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
        child: QChoiceChips(
          options: _fullQuick.keys.toList(),
          selected: _fullLabel,
          onSelected: (k) => setState(() {
            _threshold = _fullQuick[k]![0];
            _cut = _fullQuick[k]![1];
          }),
          p: p,
        ),
      ),
      if (_mode == 1) ...[
        QInkDivider(p, indent: 10),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          child: Row(children: [
            Expanded(child: QWheelColumn(
              key: const ValueKey('discount-threshold-wheel'),
              wheelKey: const ValueKey('discount-threshold-wheel-inner'),
              label: '满 · 元',
              items: [for (final v in _thresholds) '$v'],
              selected: _thresholds.indexOf(_threshold).clamp(0, _thresholds.length - 1),
              onSelected: (i) => setState(() => _threshold = _thresholds[i]),
              p: p, height: 102, itemExtent: 34,
            )),
            const SizedBox(width: 10),
            Expanded(child: QWheelColumn(
              key: const ValueKey('discount-cut-wheel'),
              wheelKey: const ValueKey('discount-cut-wheel-inner'),
              label: '减 · 元',
              items: [for (final v in _cuts) '$v'],
              selected: _cuts.indexOf(_cut).clamp(0, _cuts.length - 1),
              onSelected: (i) => setState(() => _cut = _cuts[i]),
              p: p, height: 102, itemExtent: 34,
            )),
          ]),
        ),
      ],
    ]));
  }

  /// 纸感明细账单：原价 / 实付 / 省下 + 每百元省多少 + 多件合计
  Widget _billCard(DiscountQuote q, {int qty = 1}) {
    final totalPaid = q.paid * qty;
    final totalSaved = q.saved * qty;
    return QPaperCard(
      p: p,
      stripe: p.accent.withOpacity(0.85),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('账单明细', style: QType.tab.copyWith(
            color: p.label3, fontSize: 10, fontWeight: FontWeight.w700, letterSpacing: 1.1)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('原价', style: QType.sub.copyWith(color: p.label3, fontSize: 11)),
              const SizedBox(height: 3),
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
                child: Text(_money(q.original), style: QType.monoSmall.copyWith(
                  color: p.label2, fontSize: 14, fontWeight: FontWeight.w700))),
            ])),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('实付', style: QType.sub.copyWith(color: p.label3, fontSize: 11)),
              const SizedBox(height: 3),
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
                child: Text(_money(q.paid), style: QType.monoSmall.copyWith(
                  color: p.label, fontSize: 14, fontWeight: FontWeight.w700))),
            ])),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('省下', style: QType.sub.copyWith(color: p.label3, fontSize: 11)),
              const SizedBox(height: 3),
              FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft,
                child: Text(_money(q.saved), style: QType.monoSmall.copyWith(
                  color: p.accent, fontSize: 14, fontWeight: FontWeight.w700))),
            ])),
          ]),
          const SizedBox(height: 10),
          QInkDivider(p),
          const SizedBox(height: 8),
          Text('每 ¥100 省 ${q.perHundredSaved} · 等效 ${q.foldLabel}',
            style: QType.sub.copyWith(color: p.label2, fontSize: 11.5)),
          if (qty > 1) ...[
            const SizedBox(height: 4),
            Text('$qty 件合计 ${_money(totalPaid)} · 共省 ${_money(totalSaved)}',
              style: QType.subBold.copyWith(color: p.accent, fontSize: 11.5)),
          ],
        ]),
      ),
    );
  }

  Widget _reductionResult() {
    final q = _reductionQuote;
    final price = _parsedPrice;
    final value = q == null ? '' : '实付 ${_money(q.paid)} · 省 ${_money(q.saved)}';
    final error = price == null && _cleanPrice.isNotEmpty ? '请输入有效原价' : _error;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      QResultCard(title: '实付金额', value: value, error: error,
        hint: '输入原价并设置满减后自动计算', ctx: ctx, large: true),
      if (q != null) ...[
        const SizedBox(height: 12),
        QPaperCard(p: p, stripe: q.reached ? p.accent : p.label3.withOpacity(0.5), child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(_fullLabel, style: QType.headline.copyWith(
                color: q.reached ? p.accent : p.label2, fontWeight: FontWeight.w700)),
              const Spacer(),
              Text(q.reached ? '已满足' : '未达门槛', style: QType.subBold.copyWith(
                color: q.reached ? p.success : p.label3, fontSize: 12)),
            ]),
            const SizedBox(height: 10),
            QInkDivider(p),
            const SizedBox(height: 9),
            if (q.reached)
              Text('省 ${_money(q.saved)} · 等效 ${q.foldLabel} · 每 ¥100 省 ${q.perHundredSaved}',
                style: QType.sub.copyWith(color: p.label2, fontSize: 12))
            else
              Text('还差 ${_money(q.gap)} 可减 ${_money(_cut)}，凑单后实付 ${_money(q.original - (_cut > q.original ? q.original : _cut.toDouble()))}',
                style: QType.sub.copyWith(color: p.label2, fontSize: 12)),
          ]),
        )),
      ],
    ]);
  }

  Widget _compareResult() {
    final a = _percentQuote;
    final b = _reductionQuote;
    if (a == null || b == null) {
      return QResultCard(title: '方案对比', value: '', error: _error,
        hint: '输入原价后同时对比折扣与满减', ctx: ctx);
    }
    final aBetter = a.saved >= b.saved;
    final diff = (a.saved - b.saved).abs();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      FieldLabel('split', '两种方案对比', p: p),
      QPaperCard(p: p, stripe: aBetter ? p.accent : p.success, child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(children: [
          Expanded(child: _compareColumn('$_offText', '按折扣', a, aBetter)),
          Container(width: 0.6, height: 74,
            color: p.dark ? Colors.white.withOpacity(0.12) : Colors.black.withOpacity(0.12)),
          const SizedBox(width: 12),
          Expanded(child: _compareColumn(_fullLabel, '按满减', b, !aBetter)),
        ]),
      )),
      const SizedBox(height: 10),
      QPaperCard(p: p, child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
        child: Text(
          diff < 0.005
              ? '两种方案省得一样多'
              : '${aBetter ? "选 $_offText" : "选 $_fullLabel"}更省 ${_money(diff)}'
                  + (b.reached ? '' : '（满减还差 ${_money(b.gap)}）'),
          style: QType.subBold.copyWith(
            color: diff < 0.005 ? p.label2 : p.accent, fontSize: 12.5),
        ),
      )),
    ]);
  }

  Widget _compareColumn(String title, String tag, DiscountQuote q, bool better) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(mainAxisSize: MainAxisSize.min, children: [
        Text(tag, style: QType.tab.copyWith(color: p.label3, fontSize: 10, fontWeight: FontWeight.w700)),
        const SizedBox(width: 5),
        Text(title, style: QType.subBold.copyWith(
          color: better ? p.accent : p.label2, fontSize: 12.5, fontWeight: FontWeight.w700)),
        if (better) ...[
          const SizedBox(width: 5),
          Text('更省', style: QType.tab.copyWith(color: p.accent, fontSize: 10, fontWeight: FontWeight.w700)),
        ],
      ]),
      const SizedBox(height: 6),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(_money(q.paid), style: QType.mono.copyWith(
          color: p.label, fontSize: 20, fontWeight: FontWeight.w700)),
      ),
      const SizedBox(height: 3),
      Text(q.reached
          ? '省 ${_money(q.saved)} · ${q.foldLabel}'
          : '差 ${_money(q.gap)} · 未生效',
        maxLines: 1, overflow: TextOverflow.ellipsis,
        style: QType.sub.copyWith(color: p.label3, fontSize: 11)),
    ]);
  }
}

/// BMI：身高与体重各用一列滚轮，彻底告别「170 65」一框两参数。
class _BmiPanel extends StatefulWidget {
  final ToolContext ctx;
  const _BmiPanel({Key? key, required this.ctx}) : super(key: key);
  @override
  State<_BmiPanel> createState() => _BmiPanelState();
}

class _BmiPanelState extends State<_BmiPanel> {
  int _height = 170;
  int _weight = 65;
  QPalette get p => widget.ctx.p;

  double get _bmi {
    final m = _height / 100;
    return m > 0 ? _weight / (m * m) : 0;
  }
  int get _bmiIndex {
    final b = _bmi;
    if (b < 18.5) return 0;
    if (b < 24) return 1;
    if (b < 28) return 2;
    return 3;
  }
  String get _bmiLevel => const ['偏瘦', '正常', '偏重', '肥胖'][_bmiIndex];
  String get _idealText {
    final m = _height / 100;
    final lo = 18.5 * m * m;
    final hi = 23.9 * m * m;
    return '理想 ${lo.toStringAsFixed(1)}–${hi.toStringAsFixed(1)} kg';
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    FieldLabel('number', '身高与体重（滚动选择）', p: p, first: true),
    Group(p: p, bottomGap: 0, child: Padding(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      child: Row(children: [
        Expanded(child: QWheelColumn(
          key: const ValueKey('bmi-height-wheel'),
          label: '身高 · cm',
          items: List.generate(121, (i) => '${100 + i}'),
          selected: _height - 100,
          onSelected: (v) => setState(() => _height = 100 + v),
          p: p,
        )),
        const SizedBox(width: 10),
        Expanded(child: QWheelColumn(
          key: const ValueKey('bmi-weight-wheel'),
          label: '体重 · kg',
          items: List.generate(171, (i) => '${30 + i}'),
          selected: _weight - 30,
          onSelected: (v) => setState(() => _weight = 30 + v),
          p: p,
        )),
      ]),
    )),
    const SizedBox(height: 14),
    QResultCard(title: 'BMI 结果', value: bmiValue('$_height $_weight'),
      ctx: widget.ctx, large: true),
    const SizedBox(height: 10),
    Group(p: p, bottomGap: 0, child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('区间位置', style: QType.subBold.copyWith(color: p.label2, fontSize: 12.5)),
          const Spacer(),
          Text(_idealText, style: QType.sub.copyWith(color: p.accent, fontSize: 11.5)),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          for (var i = 0; i < 4; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(child: Container(
              height: _bmiIndex == i ? 8 : 5,
              decoration: BoxDecoration(
                color: _bmiIndex == i ? p.accent : p.accentLine.withOpacity(0.55),
                borderRadius: BorderRadius.circular(2),
              ),
            )),
          ],
        ]),
        const SizedBox(height: 6),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          for (final lv in const ['偏瘦', '正常', '偏重', '肥胖'])
            Text(lv, style: QType.sub.copyWith(
              color: p.label3, fontSize: 10.5,
              fontWeight: lv == _bmiLevel ? FontWeight.w700 : FontWeight.w400)),
        ]),
      ]),
    )),
    const SizedBox(height: 4),
    Group(p: p, bottomGap: 0, child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          QIcon('infoCircle', size: 15, color: p.label2, strokeWidth: 1.9),
          const SizedBox(width: 7),
          Text('区间参考', style: QType.subBold.copyWith(color: p.label2)),
        ]),
        const SizedBox(height: 6),
        Text('<18.5 偏瘦  ·  18.5–23.9 正常',
          style: QType.sub.copyWith(color: p.label, fontSize: 12.5)),
        const SizedBox(height: 3),
        Text('24–27.9 偏重  ·  ≥28 肥胖',
          style: QType.sub.copyWith(color: p.label, fontSize: 12.5)),
      ]),
    )),
  ]);
}

/// AA 分账：金额单独输入，人数滚动选择，实时显示人均与总额。
class _SplitPanel extends StatefulWidget {
  final ToolContext ctx;
  const _SplitPanel({Key? key, required this.ctx}) : super(key: key);
  @override
  State<_SplitPanel> createState() => _SplitPanelState();
}

class _SplitPanelState extends State<_SplitPanel> {
  late final TextEditingController _amount;
  int _people = 3;
  ToolContext get ctx => widget.ctx;
  QPalette get p => ctx.p;

  @override
  void initState() {
    super.initState();
    _amount = TextEditingController(text: ctx.seed);
  }
  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  String get _clean => _amount.text.trim().replaceAll('¥', '').replaceAll('元', '').trim();
  String get _value {
    if (_clean.isEmpty) return '';
    try {
      return splitBill('$_clean $_people');
    } catch (_) {
      return '';
    }
  }
  String? get _error {
    if (_clean.isEmpty) return null;
    try {
      splitBill('$_clean $_people');
      return null;
    } catch (e) {
      return e is FormatException ? e.message : '请检查金额';
    }
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    FieldLabel('split', '总金额（元）', p: p, first: true),
    FieldBox(
      key: const ValueKey('split-amount-input'),
      controller: _amount, onChanged: (_) => setState(() {}), p: p,
      hint: '例如 235.5',
    ),
    FieldLabel('user', '参与人数（滚动选择）', p: p),
    Group(p: p, bottomGap: 0, child: Padding(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      child: QWheelColumn(
        key: const ValueKey('split-people-wheel'),
        label: '人',
        items: List.generate(30, (i) => '${i + 1}'),
        selected: _people - 1,
        onSelected: (v) => setState(() => _people = v + 1),
        p: p,
      ),
    )),
    ButtonRow(children: [
      QButton('split', '计算', p: p, solid: true, onTap: () {
        setState(() {});
        if (_error == null && _value.isNotEmpty) ctx.onToast('已按 $_people 人均摊');
      }),
    ]),
    QResultCard(title: '每人应付', value: _value, error: _error,
      hint: '输入总金额后自动计算', ctx: ctx, large: true),
  ]);
}

/// 百分比：基数与比较值各自独立输入，三种结果同时给出，不再拼「200 50」。
class _PercentPanel extends StatefulWidget {
  final ToolContext ctx;
  const _PercentPanel({Key? key, required this.ctx}) : super(key: key);
  @override
  State<_PercentPanel> createState() => _PercentPanelState();
}

class _PercentPanelState extends State<_PercentPanel> {
  late final TextEditingController _a, _b;
  QPalette get p => widget.ctx.p;

  @override
  void initState() {
    super.initState();
    _a = TextEditingController(text: widget.ctx.seed);
    _b = TextEditingController();
  }
  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  String _run(String Function(String) fn, String raw) {
    if (_a.text.trim().isEmpty || raw.trim().isEmpty) return '—';
    try {
      return fn('${_a.text.trim()} $raw');
    } catch (e) {
      return e is FormatException ? e.message : '无法计算';
    }
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    FieldLabel('number', '基数 / 原值', p: p, first: true),
    FieldBox(key: const ValueKey('percent-a-input'),
      controller: _a, onChanged: (_) => setState(() {}), p: p, hint: '例如 200'),
    FieldLabel('percent', '比较值 / 百分比', p: p),
    FieldBox(key: const ValueKey('percent-b-input'),
      controller: _b, onChanged: (_) => setState(() {}), p: p, hint: '例如 50（占比）或 250（增长后）'),
    const SizedBox(height: 14),
    Group(p: p, bottomGap: 0, child: Column(children: [
      KVRow('percent', '占比', _run(percentRatio, _b.text), p: p),
      RowDivider(p),
      KVRow('calc', '求百分比', _run(percentOf, _b.text), p: p),
      RowDivider(p),
      KVRow('swap', '增长率', _run(percentGrowth, _b.text), p: p),
    ])),
  ]);
}

class _UnitPair {
  final String label, forward, reverse;
  final String Function(String) fn, inv;
  const _UnitPair(this.label, this.forward, this.reverse, this.fn, this.inv);
}

const List<_UnitPair> _unitPairs = [
  _UnitPair('公里⇄英里', '公里→英里', '英里→公里', kmToMile, mileToKm),
  _UnitPair('公斤⇄斤', '公斤→斤', '斤→公斤', kgToJin, jinToKg),
  _UnitPair('℃⇄℉', '℃→℉', '℉→℃', cToF, fToC),
  _UnitPair('米⇄英尺', '米→英尺', '英尺→米', mToFoot, footToM),
  _UnitPair('厘米⇄英寸', '厘米→英寸', '英寸→厘米', cmToInch, inchToCm),
];

/// 单位换算：先选换算对，再一键翻转方向，结果实时更新。
class _UnitPanel extends StatefulWidget {
  final ToolContext ctx;
  const _UnitPanel({Key? key, required this.ctx}) : super(key: key);
  @override
  State<_UnitPanel> createState() => _UnitPanelState();
}

class _UnitPanelState extends State<_UnitPanel> {
  late final TextEditingController _value;
  int _idx = 0;
  bool _reversed = false;
  ToolContext get ctx => widget.ctx;
  QPalette get p => ctx.p;

  @override
  void initState() {
    super.initState();
    _value = TextEditingController(text: ctx.seed);
  }
  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  String get _valueText => _value.text.trim();
  String get _result {
    if (_valueText.isEmpty) return '';
    try {
      return (_reversed ? _unitPairs[_idx].inv : _unitPairs[_idx].fn)(_valueText);
    } catch (_) {
      return '';
    }
  }
  String? get _error {
    if (_valueText.isEmpty) return null;
    try {
      (_reversed ? _unitPairs[_idx].inv : _unitPairs[_idx].fn)(_valueText);
      return null;
    } catch (e) {
      return e is FormatException ? e.message : '请检查数值';
    }
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    FieldLabel('number', '数值', p: p, first: true),
    FieldBox(key: const ValueKey('unit-value-input'),
      controller: _value, onChanged: (_) => setState(() {}), p: p, hint: '例如 10'),
    FieldLabel('swap', '换算方式', p: p),
    Group(p: p, bottomGap: 0, child: Padding(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        QChoiceChips(
          options: _unitPairs.map((e) => e.label).toList(),
          selected: _unitPairs[_idx].label,
          onSelected: (k) => setState(() =>
              _idx = _unitPairs.indexWhere((e) => e.label == k).clamp(0, _unitPairs.length - 1)),
          p: p,
        ),
        const SizedBox(height: 8),
        Row(children: [
          Text('当前：${_reversed ? _unitPairs[_idx].reverse : _unitPairs[_idx].forward}',
            style: QType.subBold.copyWith(color: p.accent)),
          const Spacer(),
          QPressable(
            p: p, borderRadius: BorderRadius.circular(999),
            onTap: () => setState(() => _reversed = !_reversed),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                QIcon('swap', size: 13, color: p.accent, strokeWidth: 2),
                const SizedBox(width: 4),
                Text('反向', style: QType.sub.copyWith(color: p.accent, fontSize: 12)),
              ]),
            ),
          ),
        ]),
      ]),
    )),
    const SizedBox(height: 14),
    QResultCard(title: '换算结果', value: _result, error: _error,
      hint: '输入数值后自动换算', ctx: ctx, large: true),
  ]);
}

/// 日期间隔：年 / 月 / 日滚轮选择，区分「距今天数」与「两日期相隔」，
/// 不必再手打「2026-01-01, 2026-12-27」并记住逗号格式。
class _DateDiffPanel extends StatefulWidget {
  final ToolContext ctx;
  const _DateDiffPanel({Key? key, required this.ctx}) : super(key: key);
  @override
  State<_DateDiffPanel> createState() => _DateDiffPanelState();
}

class _DateDiffPanelState extends State<_DateDiffPanel> {
  String _mode = '距今天数';
  DateTime _today = _dayOnly(DateTime.now());
  DateTime _a = _dayOnly(DateTime.now());
  DateTime _b = _dayOnly(DateTime.now().add(const Duration(days: 7)));
  QPalette get p => widget.ctx.p;

  static DateTime _dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);
  static String _fmt(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  String get _result {
    try {
      return _mode == '距今天数'
          ? dateDays(_fmt(_a))
          : dateDays('${_fmt(_a)}, ${_fmt(_b)}');
    } catch (e) {
      return e is FormatException ? e.message : '日期有误';
    }
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    FieldLabel('date', '计算方式', p: p, first: true),
    QChoiceChips(
      options: const ['距今天数', '两日期相隔'],
      selected: _mode,
      onSelected: (v) => setState(() => _mode = v),
      p: p,
    ),
    const SizedBox(height: 12),
    Group(p: p, bottomGap: 0, child: Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      child: Column(children: [
        QDateWheel(
          key: const ValueKey('datediff-wheel-a'),
          prefix: _mode == '距今天数' ? '目标日期' : '起始日期',
          date: _a, onChanged: (d) => setState(() => _a = d), p: p,
        ),
        if (_mode == '两日期相隔') ...[
          const SizedBox(height: 12),
          RowDivider(p),
          const SizedBox(height: 12),
          QDateWheel(
            key: const ValueKey('datediff-wheel-b'),
            prefix: '结束日期',
            date: _b, onChanged: (d) => setState(() => _b = d), p: p,
          ),
        ],
      ]),
    )),
    const SizedBox(height: 8),
    Align(
      alignment: Alignment.centerRight,
      child: QPressable(
        p: p, borderRadius: BorderRadius.circular(999),
        onTap: () => setState(() {
          _today = _dayOnly(DateTime.now());
          _a = _today;
          if (_mode == '两日期相隔') _b = _today;
        }),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            QIcon('calendar', size: 13, color: p.accent, strokeWidth: 2),
            const SizedBox(width: 4),
            Text('设为今天', style: QType.sub.copyWith(color: p.accent, fontSize: 12)),
          ]),
        ),
      ),
    ),
    const SizedBox(height: 6),
    QResultCard(title: '间隔结果', value: _result,
      ctx: widget.ctx, large: true),
  ]);
}

/// 金额大写：只输入一个金额，配常用金额一键填入，实时显示中文大写，无需点「转换」。
class _RmbPanel extends StatefulWidget {
  final ToolContext ctx;
  const _RmbPanel({Key? key, required this.ctx}) : super(key: key);
  @override
  State<_RmbPanel> createState() => _RmbPanelState();
}

class _RmbPanelState extends State<_RmbPanel> {
  late final TextEditingController _amount;
  String _pickedQuick = '';
  static const List<String> _quick = ['100', '500', '1234.56', '10000', '88888.88'];
  ToolContext get ctx => widget.ctx;
  QPalette get p => ctx.p;

  @override
  void initState() {
    super.initState();
    _amount = TextEditingController(text: ctx.seed);
  }
  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  String get _value {
    if (_amount.text.trim().isEmpty) return '';
    try {
      return rmbUpper(_amount.text);
    } catch (_) {
      return '';
    }
  }
  String? get _error {
    if (_amount.text.trim().isEmpty) return null;
    try {
      rmbUpper(_amount.text);
      return null;
    } catch (e) {
      return e is FormatException ? e.message : '请检查金额';
    }
  }
  /// 票据核对：千分位小写与元 / 角 / 分拆分，和大写结果并排便于核对
  String get _breakdown {
    final s = _amount.text.trim().replaceAll(',', '');
    final m = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$').firstMatch(s);
    if (m == null) return '';
    final intPart = int.tryParse(m.group(1)!);
    if (intPart == null) return '';
    final cents = (m.group(2) ?? '').padRight(2, '0');
    final fmt = intPart.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+$)'),
      (mm) => '${mm.group(1)},',
    );
    return '¥$fmt.$cents · 整数 $intPart 元 / 角 ${cents[0]} / 分 ${cents[1]}';
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    FieldLabel('rmb', '金额（元）', p: p, first: true),
    FieldBox(
      key: const ValueKey('rmb-amount-input'),
      controller: _amount,
      onChanged: (_) => setState(() => _pickedQuick = ''), p: p,
      hint: '例如 1234.56',
    ),
    const SizedBox(height: 10),
    QChoiceChips(
      options: _quick,
      selected: _pickedQuick,
      onSelected: (v) => setState(() {
        _amount.text = v;
        _pickedQuick = v;
      }),
      p: p,
    ),
    const SizedBox(height: 14),
    QResultCard(title: '人民币大写', value: _value, error: _error,
      hint: '输入金额或点常用金额，自动显示大写', ctx: ctx, large: true),
    if (_breakdown.isNotEmpty) ...[
      const SizedBox(height: 10),
      QPaperCard(p: p, stripe: p.accent.withOpacity(0.6),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('票据核对', style: QType.subBold.copyWith(color: p.label2, fontSize: 12.5)),
            const SizedBox(height: 5),
            Text(_breakdown, style: QType.monoSmall.copyWith(color: p.label, fontSize: 12)),
          ]),
        )),
    ],
  ]);
}

/// 时间戳：点「设为现在」或滚动年月日时分秒，秒 / 毫秒一键切换，全程零输入。
class _TimestampPanel extends StatefulWidget {
  final ToolContext ctx;
  const _TimestampPanel({Key? key, required this.ctx}) : super(key: key);
  @override
  State<_TimestampPanel> createState() => _TimestampPanelState();
}

class _TimestampPanelState extends State<_TimestampPanel> {
  DateTime _date = DateTime.now();
  bool _millis = false;
  QPalette get p => widget.ctx.p;

  static String _fmt(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')} '
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}:${d.second.toString().padLeft(2, '0')}';

  String get _stamp => _millis
      ? '${_date.millisecondsSinceEpoch} 毫秒'
      : '${_date.millisecondsSinceEpoch ~/ 1000} 秒';

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    FieldLabel('clock', '单位', p: p, first: true),
    QChoiceChips(
      options: const ['秒', '毫秒'],
      selected: _millis ? '毫秒' : '秒',
      onSelected: (v) => setState(() => _millis = v == '毫秒'),
      p: p,
    ),
    const SizedBox(height: 10),
    ButtonRow(children: [
      QButton('clock', '设为现在', p: p, solid: true,
        onTap: () => setState(() => _date = DateTime.now())),
    ]),
    FieldLabel('calendar', '滚动选择时间', p: p),
    Group(p: p, bottomGap: 14, child: Padding(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      child: QDateTimeWheel(
        key: const ValueKey('timestamp-wheel'),
        date: _date,
        onChanged: (d) => setState(() => _date = d),
        p: p,
      ),
    )),
    QResultCard(title: '时间戳', value: _stamp, ctx: widget.ctx, large: true),
    const SizedBox(height: 6),
    QResultCard(title: '可读时间', value: _fmt(_date), ctx: widget.ctx),
  ]);
}

/// 计算器：保留算式输入，同时提供一眼可点的大按键，输入与按键实时同步结果。
class _CalcPanel extends StatefulWidget {
  final ToolContext ctx;
  const _CalcPanel({Key? key, required this.ctx}) : super(key: key);
  @override
  State<_CalcPanel> createState() => _CalcPanelState();
}

class _CalcPanelState extends State<_CalcPanel> {
  late final TextEditingController _expr;
  static const List<List<String>> _keys = [
    ['7', '8', '9', '÷'],
    ['4', '5', '6', '×'],
    ['1', '2', '3', '−'],
    ['0', '.', '(', ')'],
    ['C', '⌫', '+', '='],
  ];
  ToolContext get ctx => widget.ctx;
  QPalette get p => ctx.p;

  @override
  void initState() {
    super.initState();
    _expr = TextEditingController(text: ctx.seed);
  }
  @override
  void dispose() {
    _expr.dispose();
    super.dispose();
  }

  String get _result {
    if (_expr.text.trim().isEmpty) return '';
    try {
      return calcExpr(_expr.text);
    } catch (_) {
      return '';
    }
  }
  String? get _error {
    if (_expr.text.trim().isEmpty) return null;
    try {
      calcExpr(_expr.text);
      return null;
    } catch (e) {
      return e is FormatException ? e.message : '算式有误';
    }
  }

  void _tap(String k) {
    if (k == 'C') {
      setState(() => _expr.clear());
    } else if (k == '⌫') {
      setState(() => _expr.text = _expr.text.substring(0, _expr.text.length - 1));
    } else if (k == '=') {
      final r = _result;
      if (r.isEmpty) {
        ctx.onToast(_error ?? '还没有可计算的结果');
      } else {
        // 把结果回填算式，可直接接着按下一个运算符连续计算
        setState(() => _expr.text = r);
        ctx.onToast('= $r');
      }
    } else {
      setState(() => _expr.text += k);
    }
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    FieldLabel('calc', '算式（可直接输入或点按键）', p: p, first: true),
    FieldBox(
      key: const ValueKey('calc-expr-input'),
      controller: _expr, onChanged: (_) => setState(() {}), p: p,
      hint: '(12 + 8) * 3 / 4',
    ),
    const SizedBox(height: 6),
    // 2.31.11：输出框上移到按键区上方，输入时不用往下翻就能一眼看到结果
    QResultCard(
      key: const ValueKey('calc-result-card'),
      title: '结果', value: _result, error: _error,
      hint: '点按键或输入算式后自动计算', ctx: ctx, large: true),
    const SizedBox(height: 14),
    Group(p: p, bottomGap: 14, child: Padding(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
      child: Column(children: [
        for (final row in _keys)
          Padding(padding: const EdgeInsets.only(bottom: 8), child: Row(children: [
            for (final k in row) ...[
              if (k != row.first) const SizedBox(width: 8),
              Expanded(child: QPressable(
                p: p,
                key: ValueKey('calc-key-$k'),
                borderRadius: BorderRadius.circular(12),
                onTap: () => _tap(k),
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(
                    color: (k == '=' || k == 'C') ? p.accentFill : p.field,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Text(k, style: QType.subBold.copyWith(
                    color: (k == '=' || k == 'C') ? p.accentOnFill : p.label,
                    fontSize: 18)),
                ),
              )),
            ],
          ])),
      ]),
    )),
  ]);
}

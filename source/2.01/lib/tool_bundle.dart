import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'notes_app.dart';
import 'registry.dart';
import 'store.dart';
import 'theme.dart';
import 'tools.dart';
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
      'countdown', '倒计时', '日常', '距目标日期还剩多少时间', 'hourglass',
      keywords: ['倒计时', '剩余', '天数', '目标', '日期'],
      form: ToolForm(
        fieldIcon: 'calendar', fieldLabel: '目标日期',
        hint: '2027-01-01 00:00',
        multiLine: false,
        actions: [
          ToolAction('hourglass', '计算', (s) {
            final d = _targetDate(s);
            return countdownText(d);
          }, solid: true),
          ToolAction('calendar', '下个月', (_) {
            final now = DateTime.now();
            final d = DateTime(now.year, now.month + 1, now.day);
            return countdownText(d);
          }, fillInput: (_) {
            final now = DateTime.now();
            final d = DateTime(now.year, now.month + 1, now.day);
            return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')} 00:00';
          }),
        ],
        outputIcon: 'hourglass', outputLabel: '剩余时间',
      ),
    ))
    ..register(QToolSpec(
      'stopwatch', '秒表', '日常', '开始、暂停、计次与复位', 'stopwatch',
      keywords: ['秒表', '计时', '计次', '秒数'],
      build: (ctx) => _StopwatchPanel(ctx: ctx),
    ))
    ..register(QToolSpec(
      'discount', '折扣计算', '日常', '原价与折扣，算出折后价', 'percent',
      keywords: ['折扣', '打折', '原价', '省钱', '价格'],
      form: ToolForm(
        fieldIcon: 'number', fieldLabel: '原价与折扣',
        hint: '例如 299 8，表示 299 元打 8 折',
        multiLine: false,
        actions: [ToolAction('percent', '计算', discountPrice, solid: true)],
      ),
    ))
    ..register(QToolSpec(
      'bmi', 'BMI 计算', '日常', '身高体重与体型区间', 'calc',
      keywords: ['bmi', '身高', '体重', '体型', '健康'],
      form: ToolForm(
        fieldIcon: 'number', fieldLabel: '身高与体重',
        hint: '例如 170 65（厘米 公斤）',
        multiLine: false,
        actions: [ToolAction('calc', '计算', bmiValue, solid: true)],
      ),
    ))
    ..register(QToolSpec(
      'rmb', '金额大写', '日常', '数字金额转人民币大写', 'rmb',
      keywords: ['大写', '金额', '人民币', '财务', '报销'],
      form: ToolForm(
        fieldIcon: 'rmb', fieldLabel: '金额',
        hint: '例如 1234.56',
        multiLine: false,
        actions: [ToolAction('rmb', '转换', rmbUpper, solid: true)],
      ),
    ))
    // ============ 文本 ============
    ..register(QToolSpec(
      'json', 'JSON 格式化', '文本', '缩进、压缩与校验', 'braces',
      keywords: ['格式化', '缩进', '压缩', '校验', 'json'],
      form: ToolForm(
        fieldIcon: 'docText', fieldLabel: '输入', hint: '粘贴 JSON 内容',
        live: true,
        actions: [
          ToolAction('textAlign', '格式化', (s) => _ok(fmtJSON(s)), solid: true),
          ToolAction('compress', '压缩', (s) => _ok(fmtJSON(s, minify: true))),
        ],
      ),
      instant: (s) => ((s.startsWith('{') && s.endsWith('}')) ||
              (s.startsWith('[') && s.endsWith(']')))
          ? fmtJSON(s)
          : null,
    ))
    ..register(QToolSpec(
      'count', '字数统计', '文本', '字符、词与行数', 'textAlign',
      keywords: ['字数', '字符', '行数', '字节', '统计'],
      build: (ctx) => _CountPanel(ctx: ctx),
      instant: (raw) => fmtCount(raw),
      fallback: true,
    ))
    ..register(QToolSpec(
      'case', '大小写转换', '文本', '首字母、全大写、全小写', 'textformat',
      keywords: ['大小写', '大写', '小写', '首字母'],
      form: ToolForm(
        fieldIcon: 'textformat', fieldLabel: '文本', hint: '粘贴要转换的文字',
        actions: [
          ToolAction('textformat', '首字母', titleCase, solid: true),
          ToolAction('arrowUpRight', '大写', (s) => s.toUpperCase()),
          ToolAction('textAlign', '小写', (s) => s.toLowerCase()),
        ],
      ),
    ))
    ..register(QToolSpec(
      'reverse', '文本反转', '文本', '倒序排列字符', 'swap',
      keywords: ['反转', '倒序', '倒着'],
      form: ToolForm(
        fieldIcon: 'textformat', fieldLabel: '文本', hint: '输入要反转的文字',
        actions: [ToolAction('swap', '反转', reverseText, solid: true)],
      ),
    ))
    ..register(QToolSpec(
      'trim', '清理空行', '文本', '去除首尾空白与空行', 'eraser',
      keywords: ['空行', '清理', '空白', '整理'],
      form: ToolForm(
        fieldIcon: 'eraser', fieldLabel: '文本', hint: '粘贴含空行或多余空格的文本',
        actions: [ToolAction('eraser', '清理', cleanLines, solid: true)],
      ),
    ))
    ..register(QToolSpec(
      'dedupe', '文本去重', '文本', '按行去重并保留顺序', 'docOnDoc',
      keywords: ['去重', '重复', '行'],
      form: ToolForm(
        fieldIcon: 'docOnDoc', fieldLabel: '文本', hint: '每行一条，自动去掉重复项',
        actions: [ToolAction('docOnDoc', '去重', dedupeLines, solid: true)],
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
      form: ToolForm(
        fieldIcon: 'clock', fieldLabel: '时间戳或日期', hint: '1766769312 或 2026-12-26 18:00',
        multiLine: false,
        actions: [
          ToolAction('clock', '现在', (s) => _ok(fmtStamp(s)), solid: true,
            fillInput: (_) => (DateTime.now().millisecondsSinceEpoch ~/ 1000).toString()),
        ],
        outputIcon: 'calendar', outputLabel: '转换',
      ),
      instant: (s) => RegExp(r'^\d{9,13}$').hasMatch(s) ? fmtStamp(s) : null,
    ))
    ..register(QToolSpec(
      'datediff', '日期间隔', '时间', '距今天数或两个日期相差', 'date',
      keywords: ['日期', '天数', '间隔', '倒计时', '相差'],
      form: ToolForm(
        fieldIcon: 'date', fieldLabel: '日期', hint: '2026-12-27，或 2026-01-01, 2026-12-27',
        multiLine: false,
        actions: [
          ToolAction('calendar', '计算', dateDays, solid: true),
          ToolAction('clock', '今天', (_) => dateDays(''), solid: false,
            fillInput: (_) {
              final d = DateTime.now();
              return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
            }),
        ],
      ),
    ))
    // ============ 计算 ============
    ..register(QToolSpec(
      'calc', '计算器', '计算', '四则、括号与乘方运算', 'calc',
      keywords: ['计算', '算式', '加减乘除', '计算器'],
      form: ToolForm(
        fieldIcon: 'calc', fieldLabel: '算式', hint: '(12 + 8) * 3 / 4',
        multiLine: false, live: true,
        actions: [ToolAction('calc', '计算', calcExpr, solid: true)],
      ),
    ))
    ..register(QToolSpec(
      'percent', '百分比', '计算', '占比、求百分比与增长率', 'percent',
      keywords: ['百分比', '占比', '增长率', '%'],
      form: ToolForm(
        fieldIcon: 'percent', fieldLabel: '两个数字', hint: '例如 200 50，用空格或逗号隔开',
        multiLine: false,
        actions: [
          ToolAction('percent', '占比', percentRatio, solid: true),
          ToolAction('calc', '求百分比', percentOf),
          ToolAction('swap', '增长率', percentGrowth),
        ],
      ),
    ))
    ..register(QToolSpec(
      'unit', '单位换算', '计算', '常用长度、重量与温度', 'swap',
      keywords: ['单位', '换算', '公里', '英里', '斤', '温度', '华氏'],
      form: ToolForm(
        fieldIcon: 'swap', fieldLabel: '数值', hint: '输入一个数字，再点要换算的单位',
        multiLine: false,
        actions: [
          ToolAction('swap', '公里→英里', kmToMile, solid: true),
          ToolAction('swap', '公斤→斤', kgToJin),
          ToolAction('swap', '℃→℉', cToF),
          ToolAction('swap', '米→英尺', mToFoot),
          ToolAction('swap', '厘米→英寸', cmToInch),
        ],
      ),
    ))
    // ============ 设计 ============
    ..register(QToolSpec(
      'color', '颜色转换', '设计', 'HEX 与 RGB 互转', 'drop',
      keywords: ['颜色', 'hex', 'rgb', '色值'],
      build: (ctx) => _ColorPanel(ctx: ctx),
      instant: (s) => RegExp(r'^#?([0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$').hasMatch(s)
          ? fmtColor(s)
          : null,
    ))
    ..register(QToolSpec(
      'complement', '互补色', '设计', '反相色与灰度色值', 'invert',
      keywords: ['互补色', '反相', '灰度', '颜色'],
      form: ToolForm(
        fieldIcon: 'invert', fieldLabel: 'HEX 颜色', hint: '例如 #B54D08',
        multiLine: false,
        actions: [
          ToolAction('invert', '互补色', complementColor, solid: true),
          ToolAction('drop', '灰度', grayColor),
        ],
      ),
      instant: (s) => RegExp(r'^#?([0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})$').hasMatch(s)
          ? Result.ok(complementColor(s), hex: fmtColor(s).hex)
          : null,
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
      form: ToolForm(
        fieldIcon: 'split', fieldLabel: '金额与人数', hint: '例如 235.5 3',
        multiLine: false,
        actions: [ToolAction('split', '计算', splitBill, solid: true)],
      ),
    ));
}

DateTime _targetDate(String raw) {
  final s = raw.trim();
  if (s.isEmpty) throw const FormatException('请输入目标日期');
  final m = RegExp(r'(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})(?:[ T](\d{1,2}):(\d{1,2}))?').firstMatch(s);
  if (m == null) throw const FormatException('日期格式如 2027-01-01 00:00');
  return DateTime(
    int.parse(m.group(1)!), int.parse(m.group(2)!), int.parse(m.group(3)!),
    int.parse(m.group(4) ?? '0'), int.parse(m.group(5) ?? '0'),
  );
}

class _StopwatchPanel extends StatefulWidget {
  final ToolContext ctx;
  const _StopwatchPanel({Key? key, required this.ctx}) : super(key: key);
  @override
  State<_StopwatchPanel> createState() => _StopwatchPanelState();
}

class _StopwatchPanelState extends State<_StopwatchPanel> {
  Timer? _timer;
  DateTime? _start;
  int _elapsed = 0;
  final List<int> _laps = [];
  ToolContext get ctx => widget.ctx;
  QPalette get p => ctx.p;

  bool get _running => _timer != null;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  static String _fmt(int ms) {
    final m = ms ~/ 60000;
    final s = (ms ~/ 1000) % 60;
    final c = (ms ~/ 10) % 100;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}.${c.toString().padLeft(2, '0')}';
  }

  void _toggle() {
    if (_running) {
      _elapsed = DateTime.now().difference(_start!).inMilliseconds;
      _timer?.cancel();
      _timer = null;
    } else {
      _start = DateTime.now().subtract(Duration(milliseconds: _elapsed));
      _timer = Timer.periodic(const Duration(milliseconds: 33), (_) {
        if (!mounted) return;
        setState(() => _elapsed = DateTime.now().difference(_start!).inMilliseconds);
      });
    }
    setState(() {});
  }

  void _reset() {
    _timer?.cancel();
    _timer = null;
    _start = null;
    _elapsed = 0;
    _laps.clear();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    FieldLabel('stopwatch', '秒表', p: p, first: true),
    Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 28),
      decoration: BoxDecoration(color: p.field, borderRadius: BorderRadius.circular(12)),
      child: Text(_fmt(_elapsed), textAlign: TextAlign.center,
        style: QType.mono.copyWith(color: p.label, fontSize: 38, height: 48 / 38)),
    ),
    const SizedBox(height: 14),
    ButtonRow(children: [
      QButton(_running ? 'bolt' : 'stopwatch', _running ? '暂停' : '开始', p: p,
        solid: true, onTap: _toggle),
      QButton('clock', '计次', p: p, onTap: () {
        if (!_running && _elapsed == 0) { ctx.onToast('请先开始计时'); return; }
        setState(() => _laps.insert(0, _elapsed));
      }),
      QButton('arrowClockwise', '复位', p: p, onTap: _reset),
    ]),
    if (_laps.isNotEmpty) ...[
      FieldLabel('clock', '计次记录', p: p),
      Group(p: p, child: Column(children: [
        for (int i = 0; i < _laps.length; i++) ...[
          if (i > 0) RowDivider(p),
          KVRow('stopwatch', '第 ${_laps.length - i} 次', _fmt(_laps[i]), p: p),
        ],
      ])),
    ],
  ]);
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
    final r = fmtCount(_in.text).text!;
    final parts = r.split(' · ');
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      FieldLabel('textAlign', '粘贴文本', p: p, first: true),
      FieldBox(controller: _in, onChanged: (_) => setState(() {}), p: p,
        multiLine: true, minHeight: 96),
      const SizedBox(height: 8),
      Group(p: p, bottomGap: 20, child: Column(children: [
        KVRow('number', '字符', parts[0], p: p),
        KVRow('textformat', '词 / 字', parts[1], p: p),
        KVRow('textAlign', '行数', parts[2], p: p),
        KVRow('docText', 'UTF-8 字节', parts[3], p: p),
      ])),
    ]);
  }
}

class _ColorPanel extends StatefulWidget {
  final ToolContext ctx;
  const _ColorPanel({Key? key, required this.ctx}) : super(key: key);
  @override
  State<_ColorPanel> createState() => _ColorPanelState();
}

class _ColorPanelState extends State<_ColorPanel> {
  late final TextEditingController _in;
  String _out = '';
  String _status = '';
  String _hex = '#B54D08';
  ToolContext get ctx => widget.ctx;
  QPalette get p => ctx.p;

  @override
  void initState() {
    super.initState();
    _in = TextEditingController(text: ctx.seed.isEmpty ? '#B54D08' : ctx.seed);
    _run();
  }
  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }
  void _run() {
    final r = fmtColor(_in.text);
    if (r.ok) {
      setState(() {
        _hex = r.hex!;
        _out = r.text!;
        _status = '已更新';
      });
    } else {
      setState(() {
        _hex = '';
        _out = '';
        _status = r.err ?? '';
      });
    }
  }
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    FieldLabel('drop', 'HEX 颜色', p: p, first: true),
    Row(children: [
      Container(width: 30, height: 30, margin: const EdgeInsets.only(right: 12),
        decoration: BoxDecoration(
          color: _hex.isEmpty ? Colors.transparent : Color(int.parse('FF${_hex.substring(1)}', radix: 16)),
          borderRadius: BorderRadius.circular(7),
          border: Border.all(color: p.hairline, width: 0.5),
        )),
      Expanded(child: FieldBox(controller: _in, onChanged: (_) => _run(), p: p, hint: '#B54D08')),
    ]),
    ButtonRow(children: [
      QButton('docOnDoc', '复制 RGB', p: p, solid: true, minWidth: 152, onTap: () async {
        if (_out.isEmpty) { ctx.onToast('还没有可复制的结果'); return; }
        await Clipboard.setData(ClipboardData(text: _out));
        ctx.onToast('已复制到剪贴板');
      }),
    ]),
    ResultBar('paintbrush', 'RGB', status: _status, isError: _out.isEmpty, p: p),
    Group(p: p, child: KVRow('paintbrush', '数值', _out, p: p)),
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

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'chrono.dart';
import 'glass.dart';
import 'icons.dart';
import 'notes_app.dart';
import 'pickers.dart';
import 'registry.dart';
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
      'hourglass', '双向沙漏', '日常', '倒计时与秒表，翻转即切换', 'hourglass',
      keywords: ['倒计时', '秒表', '计时', '计次', '番茄钟', '沙漏', '时间', '剩余', '天数', '目标', '日期', '秒数'],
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
      form: ToolForm(
        fieldIcon: 'rmb', fieldLabel: '金额',
        hint: '例如 1234.56',
        multiLine: false, live: true,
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
      build: (ctx) => _DateDiffPanel(ctx: ctx),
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
      build: (ctx) => _PercentPanel(ctx: ctx),
    ))
    ..register(QToolSpec(
      'unit', '单位换算', '计算', '常用长度、重量与温度', 'swap',
      keywords: ['单位', '换算', '公里', '英里', '斤', '温度', '华氏'],
      build: (ctx) => _UnitPanel(ctx: ctx),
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
        multiLine: false, live: true,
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

/// 统一的实时结果区：有结果时可一键复制，输入不完整时给出安静的等待提示，
/// 出错时以警示色直接说明原因，不再让用户对着空白输出猜格式。
class _ResultCard extends StatelessWidget {
  final String title;
  final String value;
  final String? error;
  final String hint;
  final bool large;
  final ToolContext ctx;
  const _ResultCard({
    Key? key,
    required this.title,
    required this.value,
    this.error,
    this.hint = '填写后自动计算',
    this.large = false,
    required this.ctx,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final p = ctx.p;
    final ok = error == null && value.isNotEmpty;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: FieldLabel('docText', title, p: p)),
        if (ok)
          QPressable(
            p: p, borderRadius: BorderRadius.circular(999),
            onTap: () async {
              await Clipboard.setData(ClipboardData(text: value));
              ctx.onToast('已复制到剪贴板');
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                QIcon('docOnDoc', size: 13, color: p.accent, strokeWidth: 2),
                const SizedBox(width: 4),
                Text('复制', style: QType.sub.copyWith(color: p.accent, fontSize: 12)),
              ]),
            ),
          ),
      ]),
      if (error != null)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: p.field, borderRadius: BorderRadius.circular(QMetrics.radius)),
          child: Text(error!, style: QType.sub.copyWith(color: p.destructive)),
        )
      else if (ok)
        OutputBox(value, p: p, minHeight: large ? 62 : 80, large: large)
      else
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: p.field, borderRadius: BorderRadius.circular(QMetrics.radius)),
          child: Text(hint, style: QType.sub.copyWith(color: p.label3)),
        ),
    ]);
  }
}

/// 折扣计算：原价单独输入，折扣用滑块 + 快捷档位选择，不再要求「299 8」这种拼参数。
class _DiscountPanel extends StatefulWidget {
  final ToolContext ctx;
  const _DiscountPanel({Key? key, required this.ctx}) : super(key: key);
  @override
  State<_DiscountPanel> createState() => _DiscountPanelState();
}

class _DiscountPanelState extends State<_DiscountPanel> {
  late final TextEditingController _price;
  /// 80 表示 8 折（80%），与 discountPrice 的百分比规则一致
  int _off = 80;
  static const Map<String, int> _quick = {
    '5折': 50, '7折': 70, '8折': 80, '8.5折': 85, '9折': 90, '9.5折': 95,
  };
  ToolContext get ctx => widget.ctx;
  QPalette get p => ctx.p;

  @override
  void initState() {
    super.initState();
    _price = TextEditingController(text: ctx.seed);
  }
  @override
  void dispose() {
    _price.dispose();
    super.dispose();
  }

  String get _offLabel => _off % 10 == 0 ? '${_off ~/ 10}折' : '${_off / 10}折';
  String get _offText => _off % 10 == 0 ? '${_off ~/ 10} 折' : '${_off / 10} 折';

  String get _value {
    final s = _price.text.trim().replaceAll('¥', '').replaceAll('元', '').trim();
    if (s.isEmpty) return '';
    try {
      return discountPrice('$s $_off');
    } catch (_) {
      return '';
    }
  }

  String? get _error {
    final s = _price.text.trim().replaceAll('¥', '').replaceAll('元', '').trim();
    if (s.isEmpty) return null;
    try {
      discountPrice('$s $_off');
      return null;
    } catch (e) {
      return e is FormatException ? e.message : '请检查原价';
    }
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    FieldLabel('number', '原价（元）', p: p, first: true),
    FieldBox(
      key: const ValueKey('discount-price-input'),
      controller: _price, onChanged: (_) => setState(() {}), p: p,
      hint: '例如 299',
    ),
    FieldLabel('percent', '折扣（滑动选择）', p: p),
    Group(p: p, bottomGap: 0, child: Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: Row(children: [
          Text('当前 $_offText', style: QType.subBold.copyWith(color: p.accent)),
          const Spacer(),
          Text('立减 ${100 - _off}%', style: QType.sub.copyWith(color: p.label2)),
        ]),
      ),
      Slider(
        key: const ValueKey('discount-slider'),
        value: _off.toDouble(), min: 1, max: 99, divisions: 98,
        label: _offText,
        activeColor: p.accentFill, inactiveColor: p.field,
        onChanged: (v) => setState(() => _off = v.round()),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(10, 0, 10, 12),
        child: QChoiceChips(
          options: _quick.keys.toList(),
          selected: _offLabel,
          onSelected: (k) => setState(() => _off = _quick[k]!),
          p: p,
        ),
      ),
    ])),
    const SizedBox(height: 14),
    _ResultCard(title: '折后价', value: _value, error: _error,
      hint: '输入原价，滑动选择折扣后自动计算', ctx: ctx, large: true),
  ]);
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
    _ResultCard(title: 'BMI 结果', value: bmiValue('$_height $_weight'),
      ctx: widget.ctx, large: true),
    const SizedBox(height: 4),
    Group(p: p, bottomGap: 0, child: KVRow('infoCircle', '区间参考', '18.5–23.9 正常 · 24–27.9 偏重', p: p)),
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
    _ResultCard(title: '每人应付', value: _value, error: _error,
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
    _ResultCard(title: '换算结果', value: _result, error: _error,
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
    _ResultCard(title: '间隔结果', value: _result,
      ctx: widget.ctx, large: true),
  ]);
}

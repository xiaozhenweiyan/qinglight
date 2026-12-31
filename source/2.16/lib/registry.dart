import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'theme.dart';
import 'tools.dart';
import 'widgets.dart';

/// ============================================================
/// 轻light 工具注册中心（底层扩展接口）
///
/// 新增一个工具的标准做法：只调用 ToolRegistry.register(...) 一次。
/// 不需要改动首页、搜索、最近、弹层、布局或任何 UI 代码：
///   - 顺序：未指定 order 时按注册先后自动追加到末尾
///   - 分组：分组标题由已注册工具动态推导，新分组自动出现
///   - 排列：网格 / 胶囊 / 双列三种布局自动包含新工具
///   - 搜索：名称、说明、分组与 keywords 自动进入索引
///   - 面板：提供 form（声明式）或 build（自定义）即可，无需 switch 适配
///   - 即时识别：提供 instant 后自动加入粘贴识别链
///   - 自定义顺序：ordered(customIds) 预留接口，未列出的工具自动向后排列
/// ============================================================

typedef ToolPanelBuilder = Widget Function(ToolContext ctx);
typedef InstantDetector = Result? Function(String raw);

/// 面板通用上下文：所有工具面板通过它获取主题、初始内容与通用能力。
class ToolContext {
  final QPalette p;
  final String seed;
  final ValueChanged<String> onToast;
  final VoidCallback close;

  /// 工具页面可注册的返回键拦截：返回 true 表示工具已消费此次返回（如关闭编辑器/弹窗），
  /// 系统返回键就不会直接退出到主界面。工具应在 initState 注册、dispose 清空。
  final ValueChanged<bool Function()?>? setBackHandler;
  const ToolContext({
    required this.p,
    required this.seed,
    required this.onToast,
    required this.close,
    this.setBackHandler,
  });
}

/// 声明式动作按钮：输入文本经 run 转换得到输出，异常自动转为错误提示。
class ToolAction {
  final String icon;
  final String label;
  final bool solid;
  final double minWidth;
  final String Function(String input) run;
  /// 可选：点击时先改写输入框内容，再以新内容执行 run（如「现在」填入当前时间戳）。
  final String Function(String input)? fillInput;
  const ToolAction(
    this.icon,
    this.label,
    this.run, {
    this.solid = false,
    this.minWidth = 88,
    this.fillInput,
  });
}

/// 声明式工具表单：输入区 + 动作按钮 + 结果区，由通用视图渲染。
class ToolForm {
  final String fieldIcon;
  final String fieldLabel;
  final String hint;
  final bool multiLine;
  final bool live;
  final String? initialText;
  final String? outputIcon;
  final String? outputLabel;
  final bool largeOutput;
  final List<ToolAction> actions;
  const ToolForm({
    required this.fieldIcon,
    required this.fieldLabel,
    required this.hint,
    required this.actions,
    this.multiLine = true,
    this.live = false,
    this.initialText,
    this.outputIcon = 'docText',
    this.outputLabel = '结果',
    this.largeOutput = false,
  });
}

/// 一个工具的完整描述。
class QToolSpec extends QTool {
  final List<String> keywords;
  final int order;
  final ToolForm? form;
  final ToolPanelBuilder? build;
  final InstantDetector? instant;
  final bool fallback;
  /// 为 true 时由工具自行渲染完整 App 界面（不显示通用工具标题栏）。
  final bool standalone;

  const QToolSpec(
    String id,
    String name,
    String group,
    String hint,
    String icon, {
    this.keywords = const [],
    this.order = 0,
    this.form,
    this.build,
    this.instant,
    this.fallback = false,
    this.standalone = false,
  }) : super(id, name, group, hint, icon);

  QToolSpec _withOrder(int value) => QToolSpec(
        id, name, group, hint, icon,
        keywords: keywords, order: value,
        form: form, build: build, instant: instant,
        fallback: fallback, standalone: standalone,
      );
}

/// 即时识别命中结果：同时给出命中的工具与预览结果。
class InstantMatch {
  final QToolSpec tool;
  final Result result;
  const InstantMatch(this.tool, this.result);
}

class ToolRegistry {
  final List<QToolSpec> _items = [];
  int _seq = 0;

  /// 注册工具。同 id 再次注册会覆盖原描述并保留原顺序。
  ToolRegistry register(QToolSpec spec, {int? order}) {
    final index = _items.indexWhere((e) => e.id == spec.id);
    final effective = order ?? (spec.order > 0 ? spec.order : (_seq + 1) * 10);
    if (index >= 0) {
      _items[index] = spec._withOrder(_items[index].order);
    } else {
      _items.add(spec._withOrder(effective));
    }
    if (effective >= _seq * 10) _seq = effective ~/ 10 + 1;
    return this;
  }

  /// 按 order 升序的稳定列表；新增工具不填 order 即自动向后排列。
  List<QToolSpec> get all {
    final list = List<QToolSpec>.from(_items);
    list.sort((a, b) => a.order.compareTo(b.order));
    return list;
  }

  /// 按用户自定义顺序排列；未出现在 customIds 中的工具自动追加到末尾。
  /// 当前版本暂不开放拖拽排序 UI，底层接口已就绪。
  List<QToolSpec> ordered([List<String>? customIds]) {
    final base = all;
    if (customIds == null || customIds.isEmpty) return base;
    final map = <String, QToolSpec>{for (final t in base) t.id: t};
    final out = <QToolSpec>[];
    final used = <String>{};
    for (final id in customIds) {
      final t = map[id];
      if (t != null && used.add(id)) out.add(t);
    }
    for (final t in base) {
      if (used.add(t.id)) out.add(t);
    }
    return out;
  }

  /// 动态推导分组顺序，不依赖硬编码分组表。
  List<String> get groups {
    final out = <String>[];
    for (final t in all) {
      if (!out.contains(t.group)) out.add(t.group);
    }
    return out;
  }

  List<QToolSpec> inGroup(String group) => all.where((t) => t.group == group).toList();

  QToolSpec byId(String id) {
    // 兼容旧版本「最近」里保存的工具 id：倒计时 / 秒表已合并为「双向沙漏」
    const aliases = {
      'countdown': 'hourglass', 'stopwatch': 'hourglass', 'chrono': 'hourglass',
    };
    final target = aliases[id] ?? id;
    return all.firstWhere((t) => t.id == target, orElse: () => all.first);
  }

  List<QToolSpec> search(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return all;
    return all.where((t) =>
      '${t.name} ${t.hint} ${t.group} ${t.keywords.join(' ')}'.toLowerCase().contains(q)
    ).toList();
  }

  /// 按注册顺序尝试即时识别，先跑专用识别，最后跑兜底识别（如字数统计）。
  InstantMatch? detect(String raw) {
    final s = raw.trim();
    if (s.isEmpty) return null;
    for (final t in all) {
      if (t.fallback) continue;
      final r = t.instant?.call(s);
      if (r != null) return InstantMatch(t, r);
    }
    for (final t in all) {
      if (!t.fallback) continue;
      final r = t.instant?.call(s);
      if (r != null) return InstantMatch(t, r);
    }
    return null;
  }
}

/// 全局工具注册中心。内置工具在 tool_bundle.dart 中通过 register 注入，
/// 第三方 / 后续新增工具只需在启动前调用 toolRegistry.register(...)。
final ToolRegistry toolRegistry = ToolRegistry();

/// 声明式表单的通用视图：任何带 form 的工具无需编写面板代码。
class ToolFormView extends StatefulWidget {
  final ToolForm form;
  final ToolContext ctx;
  const ToolFormView({Key? key, required this.form, required this.ctx}) : super(key: key);

  @override
  State<ToolFormView> createState() => _ToolFormViewState();
}

class _ToolFormViewState extends State<ToolFormView> {
  late final TextEditingController _in;
  String _out = '';
  String _status = '';
  bool _error = false;

  ToolForm get form => widget.form;
  ToolContext get ctx => widget.ctx;

  @override
  void initState() {
    super.initState();
    _in = TextEditingController(text: form.initialText ?? ctx.seed);
    if (form.live && _in.text.trim().isNotEmpty) _run(form.actions.first);
  }

  @override
  void dispose() {
    _in.dispose();
    super.dispose();
  }

  void _set(String text, [String? err]) {
    if (!mounted) return;
    setState(() {
      _out = text;
      _status = err ?? (text.isNotEmpty ? '已更新' : '');
      _error = err != null;
    });
  }

  void _run(ToolAction action) {
    try {
      if (action.fillInput != null) {
        _in.text = action.fillInput!(_in.text);
      }
      _set(action.run(_in.text));
    } catch (e) {
      var msg = e is FormatException ? e.message : e.toString();
      msg = msg.replaceFirst('FormatException: ', '').split('\n').first;
      _set('', msg.isEmpty ? '无法处理' : msg);
    }
  }

  Future<void> _copy() async {
    if (_out.isEmpty) {
      ctx.onToast('还没有可复制的结果');
      return;
    }
    await Clipboard.setData(ClipboardData(text: _out));
    setState(() => _status = '已复制');
    ctx.onToast('已复制到剪贴板');
  }

  @override
  Widget build(BuildContext context) {
    final p = ctx.p;
    final hasOutput = form.outputLabel != null;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      FieldLabel(form.fieldIcon, form.fieldLabel, p: p, first: true),
      FieldBox(
        controller: _in,
        onChanged: form.live ? (_) {
          if (_in.text.trim().isEmpty) {
            _set('');
          } else {
            _run(form.actions.first);
          }
        } : null,
        hint: form.hint,
        p: p,
        multiLine: form.multiLine,
        minHeight: form.multiLine ? 96 : 46,
      ),
      ButtonRow(children: [
        for (final a in form.actions)
          QButton(a.icon, a.label, p: p, solid: a.solid, minWidth: a.minWidth, onTap: () => _run(a)),
        if (hasOutput) QButton('docOnDoc', '复制', p: p, onTap: _copy),
      ]),
      if (hasOutput) ...[
        ResultBar(form.outputIcon ?? 'docText', form.outputLabel!,
          status: _status, isError: _error, p: p),
        OutputBox(_out, p: p, minHeight: form.largeOutput ? 60 : 90, large: form.largeOutput),
      ],
    ]);
  }
}

/// 统一的工具面板入口：不再 switch 工具 id，完全由注册描述驱动。
class ToolPanel extends StatelessWidget {
  final QToolSpec tool;
  final ToolContext ctx;
  const ToolPanel({Key? key, required this.tool, required this.ctx}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    if (tool.build != null) return tool.build!(ctx);
    if (tool.form != null) return ToolFormView(form: tool.form!, ctx: ctx);
    return const SizedBox();
  }
}

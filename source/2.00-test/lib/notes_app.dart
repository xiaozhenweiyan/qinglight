import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'glass.dart';
import 'grid_bg.dart';
import 'icons.dart';
import 'registry.dart';
import 'store.dart';
import 'theme.dart';
import 'widgets.dart';

/// 随手记：完整的独立笔记 App 界面。
/// 列表按月份分组、标题 + 内容全文搜索、右下角悬浮加号新建；
/// 编辑页为沉浸式笔记工作台：笔记本选择、大标题、正文、模板与底部格式栏。
/// 所有内容只保存在本机。
class NotesApp extends StatefulWidget {
  final ToolContext ctx;
  const NotesApp({Key? key, required this.ctx}) : super(key: key);
  @override
  State<NotesApp> createState() => NotesAppState();
}

class NoteItem {
  final String id;
  String title;
  String body;
  int at;
  String notebook;
  NoteItem({
    required this.id, required this.title, required this.body, required this.at,
    this.notebook = '随手记',
  });

  Map<String, dynamic> toJson() =>
      {'id': id, 'title': title, 'body': body, 'at': at, 'notebook': notebook};
  static NoteItem? fromJson(dynamic v) {
    if (v is! Map) return null;
    final id = v['id']?.toString();
    if (id == null || id.isEmpty) return null;
    return NoteItem(
      id: id,
      title: (v['title'] as String?) ?? '',
      body: (v['body'] as String?) ?? '',
      at: (v['at'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch,
      notebook: (v['notebook'] as String?) ?? '随手记',
    );
  }
}

class _Snapshot {
  final String title, body;
  const _Snapshot(this.title, this.body);
}

class NotesAppState extends State<NotesApp> {
  final TextEditingController _search = TextEditingController();
  final TextEditingController _title = TextEditingController();
  final TextEditingController _body = TextEditingController();
  List<NoteItem> _notes = [];
  NoteItem? _editing;
  String _query = '';
  String _notebookFilter = '全部';
  final List<_Snapshot> _undo = [];
  final List<_Snapshot> _redo = [];
  int _lastSnapshotAt = 0;
  bool _menuOpen = false;
  bool _showTemplates = true;

  static const List<String> notebooks = ['随手记', '工作', '生活'];
  static const List<Map<String, String>> templates = [
    {'name': '写文章', 'icon': 'docText', 'text': '标题：\n\n一、\n\n二、\n\n三、\n\n结语：'},
    {'name': '头脑风暴', 'icon': 'sparkText', 'text': '主题：\n\n- 想法 1\n- 想法 2\n- 想法 3\n'},
    {'name': '提纲', 'icon': 'textAlign', 'text': '一、背景\n  1. \n  2. \n二、方案\n  1. \n'},
    {'name': '待办清单', 'icon': 'checkList', 'text': '- [ ] 待办 1\n- [ ] 待办 2\n- [ ] 待办 3\n'},
    {'name': '小红书', 'icon': 'note', 'text': '标题｜\n\n正文\n\n#标签 #标签\n'},
    {'name': '更多', 'icon': 'plus', 'text': '日期：\n地点：\n内容：\n'},
  ];

  QPalette get p => widget.ctx.p;

  @override
  void initState() {
    super.initState();
    _load();
    _search.addListener(() {
      if (mounted) setState(() => _query = _search.text.trim().toLowerCase());
    });
  }

  @override
  void dispose() {
    _search.dispose();
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  void _load() {
    final raw = Store.get<dynamic>('notes', []);
    List<dynamic> list = [];
    if (raw is List) {
      list = raw;
    } else if (raw is String) {
      try {
        final d = jsonDecode(raw);
        if (d is List) list = d;
      } catch (_) {}
    }
    _notes = list.map(NoteItem.fromJson).whereType<NoteItem>().toList()
      ..sort((a, b) => b.at.compareTo(a.at));
  }

  void _persist() {
    _notes.sort((a, b) => b.at.compareTo(a.at));
    Store.set('notes', _notes.map((n) => n.toJson()).toList());
  }

  List<NoteItem> get _filtered {
    return _notes.where((n) {
      if (_notebookFilter != '全部' && n.notebook != _notebookFilter) return false;
      if (_query.isEmpty) return true;
      return n.title.toLowerCase().contains(_query) ||
          n.body.toLowerCase().contains(_query);
    }).toList();
  }

  void _openEditor(NoteItem? note) {
    final target = note ?? NoteItem(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      title: '', body: '', at: DateTime.now().millisecondsSinceEpoch,
      notebook: _notebookFilter == '全部' ? '随手记' : _notebookFilter,
    );
    if (note == null) {
      setState(() {
        _notes.insert(0, target);
        _editing = target;
        _title.clear();
        _body.clear();
        _undo.clear();
        _redo.clear();
        _menuOpen = false;
        _showTemplates = true;
      });
    } else {
      setState(() {
        _editing = target;
        _title.text = target.title;
        _body.text = target.body;
        _undo.clear();
        _redo.clear();
        _menuOpen = false;
        _showTemplates = target.body.isEmpty;
      });
    }
    _persist();
  }

  void _pushUndo() {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastSnapshotAt > 800) {
      _undo.add(_Snapshot(_title.text, _body.text));
      if (_undo.length > 60) _undo.removeAt(0);
      _redo.clear();
      _lastSnapshotAt = now;
    }
  }

  void _onEdit(String title, String body) {
    final n = _editing;
    if (n == null) return;
    _pushUndo();
    n.title = title;
    n.body = body;
    n.at = DateTime.now().millisecondsSinceEpoch;
    _persist();
    setState(() {});
  }

  void _undoAction() {
    if (_undo.isEmpty) return;
    _redo.add(_Snapshot(_title.text, _body.text));
    final s = _undo.removeLast();
    _title.text = s.title;
    _body.text = s.body;
    _onEdit(s.title, s.body);
    _lastSnapshotAt = 0;
  }

  void _redoAction() {
    if (_redo.isEmpty) return;
    _undo.add(_Snapshot(_title.text, _body.text));
    final s = _redo.removeLast();
    _title.text = s.title;
    _body.text = s.body;
    _onEdit(s.title, s.body);
    _lastSnapshotAt = 0;
  }

  void _insertText(String text) {
    final sel = _body.selection;
    final src = _body.text;
    final start = sel.start.clamp(0, src.length);
    final end = sel.end.clamp(0, src.length);
    final prefix = src.isNotEmpty && start > 0 && src[start - 1] != '\n' ? '\n' : '';
    final next = src.substring(0, start) + prefix + text + src.substring(end);
    _pushUndo();
    _lastSnapshotAt = 0;
    _body.text = next;
    _body.selection = TextSelection.collapsed(
      offset: (start + prefix.length + text.length).clamp(0, next.length),
    );
    _onEdit(_title.text, next);
  }

  void _applyTemplate(Map<String, String> tpl) {
    _insertText(tpl['text'] ?? '');
    setState(() => _showTemplates = false);
    widget.ctx.onToast('已插入「${tpl['name']}」模板');
  }

  Future<void> _copyNote() async {
    final note = _editing;
    if (note == null) return;
    final text = '${note.title}${note.title.isNotEmpty ? '\n' : ''}${note.body}';
    if (text.trim().isEmpty) {
      widget.ctx.onToast('还没有内容');
      return;
    }
    await Clipboard.setData(ClipboardData(text: text));
    widget.ctx.onToast('已复制到剪贴板');
  }

  void _finishEditor() {
    final n = _editing;
    if (n == null) return;
    if (n.title.trim().isEmpty && n.body.trim().isEmpty) {
      setState(() => _notes.removeWhere((e) => e.id == n.id));
      _persist();
      widget.ctx.onToast('内容为空，未保存');
    } else {
      widget.ctx.onToast('已保存');
    }
    setState(() {
      _editing = null;
      _menuOpen = false;
    });
  }

  void _delete(NoteItem note) {
    setState(() {
      _notes.removeWhere((n) => n.id == note.id);
      _editing = null;
      _menuOpen = false;
    });
    _persist();
    widget.ctx.onToast('已删除随手记');
  }

  void _pickNotebook() {
    final note = _editing;
    if (note == null) return;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: QGlassSurface(
          p: p, blur: 22, opacity: p.dark ? 0.90 : 0.94,
          borderRadius: BorderRadius.circular(18),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
              child: Text('选择笔记本', style: QType.subBold.copyWith(color: p.label2)),
            ),
            for (final name in notebooks) ...[
              QPressable(
                p: p, onTap: () {
                  setState(() => note.notebook = name);
                  _persist();
                  Navigator.pop(context);
                },
                child: SizedBox(height: 50, child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Row(children: [
                    QIcon('book', size: 18, color: p.accent, strokeWidth: 1.9),
                    const SizedBox(width: 12),
                    Expanded(child: Text(name, style: QType.body.copyWith(color: p.label))),
                    if (note.notebook == name)
                      QIcon('checkmark', size: 17, color: p.accent, strokeWidth: 2.2),
                  ]),
                )),
              ),
            ],
          ]),
        ),
      ),
    );
  }

  String _monthLabel(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${d.year}年${d.month}月';
  }

  String _dateLabel(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    final h = d.hour.toString().padLeft(2, '0');
    final min = d.minute.toString().padLeft(2, '0');
    return '${d.year}/$m/$day $h:$min';
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      Positioned.fill(child: QGridBackground(p: p)),
      SafeArea(top: true, bottom: false,
        child: _editing != null ? _editorView() : _listView()),
      if (_editing == null) _fab(),
    ]);
  }

  Widget _topBar(String title, Widget right, {bool centerTitle = true}) {
    return Container(
      decoration: BoxDecoration(
        color: p.dark ? Colors.white.withOpacity(0.045) : Colors.white.withOpacity(0.58),
        border: Border(bottom: BorderSide(color: p.hairline, width: 0.5)),
      ),
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
      child: SizedBox(height: 44, child: Row(children: [
        QPressable(
          p: p, onTap: _editing != null ? _finishEditor : widget.ctx.close,
          borderRadius: BorderRadius.circular(999),
          child: Container(width: 34, height: 34,
            decoration: BoxDecoration(
              color: _editing != null ? p.accentFill : p.field,
              borderRadius: BorderRadius.circular(999)),
            child: Center(child: _editing != null
                ? QIcon('checkmark', size: 17, color: p.accentOnFill, strokeWidth: 2.3)
                : Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.rotationZ(3.14159265),
                    child: QIcon('chevRight', size: 17, color: p.label2, strokeWidth: 2.2),
                  ))),
        ),
        if (centerTitle)
          Expanded(child: Center(child: Text(title,
            style: QType.headline.copyWith(color: p.label))))
        else ...[
          const SizedBox(width: 10),
          Text(title, style: QType.sub.copyWith(color: p.label2, fontSize: 14)),
          const Spacer(),
        ],
        right,
      ])),
    );
  }

  Widget _listView() {
    final items = _filtered;
    final groups = <String, List<NoteItem>>{};
    for (final n in items) {
      groups.putIfAbsent(_monthLabel(n.at), () => []).add(n);
    }
    return Column(children: [
      _topBar('随手记', Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: p.accentWash, borderRadius: BorderRadius.circular(999)),
        child: Text('${_notes.length} 条', style: QType.sub.copyWith(color: p.accent, fontWeight: FontWeight.w500)),
      )),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Column(children: [
          Row(children: [
            QPressable(
              p: p, borderRadius: BorderRadius.circular(999),
              onTap: () => _showNotebookFilter(),
              child: Row(children: [
                QIcon('note', size: 19, color: p.accent, strokeWidth: 1.9),
                const SizedBox(width: 8),
                Text(_notebookFilter == '全部' ? '全部随手记' : _notebookFilter,
                  style: QType.headline.copyWith(color: p.label, fontSize: 20)),
                const SizedBox(width: 6),
                QIcon('chevDown', size: 15, color: p.label3, strokeWidth: 2),
              ]),
            ),
          ]),
          const SizedBox(height: 14),
          Container(
            height: 46,
            padding: const EdgeInsets.fromLTRB(14, 0, 8, 0),
            decoration: BoxDecoration(color: p.field, borderRadius: BorderRadius.circular(12)),
            child: Row(children: [
              QIcon('search', size: 17, color: p.label3, strokeWidth: 2),
              const SizedBox(width: 9),
              Expanded(child: TextField(
                controller: _search,
                style: QType.body.copyWith(color: p.label),
                cursorColor: p.accent,
                decoration: InputDecoration(
                  isDense: true, contentPadding: EdgeInsets.zero,
                  border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none,
                  hintText: '搜索标题或内容',
                  hintStyle: QType.sub.copyWith(color: p.label3, fontSize: 15.5),
                ),
              )),
              if (_search.text.isNotEmpty)
                QPressable(p: p, borderRadius: BorderRadius.circular(999),
                  onTap: () => _search.clear(),
                  child: QIcon('xmarkCircle', size: 16, color: p.label3, strokeWidth: 2)),
            ]),
          ),
        ]),
      ),
      Expanded(child: items.isEmpty
          ? LayoutBuilder(builder: (context, con) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: con.maxHeight),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 48),
                    child: QGlassSurface(
                      p: p, blur: 10, opacity: 0.86,
                      child: EmptyState(
                        'note',
                        _query.isEmpty ? '还没有随手记' : '没有找到相关随手记',
                        _query.isEmpty ? '点右下角加号，记下忽然想到的事' : '试试其他关键词，标题和内容都能搜',
                        p: p,
                      ),
                    ),
                  ),
                ),
              ),
            ))
          : ListView(
              padding: EdgeInsets.fromLTRB(16, 20, 16, 120 + MediaQuery.of(context).padding.bottom),
              children: [
                for (final entry in groups.entries) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 6, 8, 10),
                    child: Text(entry.key, style: QType.subBold.copyWith(color: p.label2)),
                  ),
                  for (final note in entry.value) ...[
                    QGlassSurface(
                      p: p, blur: 10, opacity: 0.88,
                      margin: const EdgeInsets.only(bottom: 10),
                      child: QPressable(
                        p: p, borderRadius: BorderRadius.circular(10),
                        onTap: () => _openEditor(note),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 13),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            _highlight(
                              note.title.trim().isEmpty
                                  ? (note.body.trim().isEmpty ? '无标题随手记' : note.body.trim().split('\n').first)
                                  : note.title.trim(),
                              p, maxLines: 1,
                              style: QType.headline.copyWith(color: p.label),
                            ),
                            const SizedBox(height: 8),
                            _highlight(
                              note.body.trim().replaceAll('\n', ' '),
                              p, maxLines: 3,
                              style: QType.sub.copyWith(color: p.label2, height: 19 / 13),
                            ),
                            const SizedBox(height: 10),
                            Row(children: [
                              Text(_dateLabel(note.at), style: QType.sub.copyWith(color: p.label3, fontSize: 11.5)),
                              const Spacer(),
                              Text(note.notebook, style: QType.sub.copyWith(color: p.accent, fontSize: 11.5)),
                            ]),
                          ]),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                ],
              ],
            )),
    ]);
  }

  void _showNotebookFilter() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: QGlassSurface(
          p: p, blur: 22, opacity: p.dark ? 0.90 : 0.94,
          borderRadius: BorderRadius.circular(18),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final name in ['全部', ...notebooks]) ...[
              QPressable(
                p: p, onTap: () {
                  setState(() => _notebookFilter = name);
                  Navigator.pop(context);
                },
                child: SizedBox(height: 50, child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Row(children: [
                    QIcon('book', size: 18, color: p.accent, strokeWidth: 1.9),
                    const SizedBox(width: 12),
                    Expanded(child: Text(name == '全部' ? '全部随手记' : name,
                      style: QType.body.copyWith(color: p.label))),
                    if (_notebookFilter == name)
                      QIcon('checkmark', size: 17, color: p.accent, strokeWidth: 2.2),
                  ]),
                )),
              ),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _editorView() {
    final note = _editing!;
    final chars = '${note.title}${note.body}'.runes.length;
    return Stack(children: [
      Column(children: [
        _topBar('编辑随手记', _editorActions(), centerTitle: false),
        Expanded(child: ListView(
          padding: EdgeInsets.fromLTRB(20, 10, 20, 24 + MediaQuery.of(context).viewInsets.bottom),
          children: [
            // 笔记本与日期（仿笔记 App 的章节栏）
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 6, 4, 18),
              child: Row(children: [
                QPressable(
                  p: p, borderRadius: BorderRadius.circular(8),
                  onTap: _pickNotebook,
                  child: Row(children: [
                    QIcon('book', size: 17, color: p.label3, strokeWidth: 1.9),
                    const SizedBox(width: 8),
                    Text(note.notebook, style: QType.sub.copyWith(color: p.label2, fontSize: 14)),
                    const SizedBox(width: 4),
                    QIcon('chevDown', size: 14, color: p.label3, strokeWidth: 2),
                  ]),
                ),
                const Spacer(),
                Text(_dateLabel(note.at), style: QType.sub.copyWith(color: p.label3, fontSize: 12.5)),
              ]),
            ),
            // 大标题
            TextField(
              controller: _title,
              onChanged: (v) => _onEdit(v, _body.text),
              style: QType.headline.copyWith(color: p.label, fontSize: 26, fontWeight: FontWeight.w500, letterSpacing: -0.6),
              cursorColor: p.accent,
              decoration: InputDecoration(
                isDense: true, contentPadding: EdgeInsets.zero,
                border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none,
                hintText: '笔记标题',
                hintStyle: QType.headline.copyWith(color: p.label3, fontSize: 26, letterSpacing: -0.6),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Divider(height: 0.5, thickness: 0.5, color: p.hairlineStrong),
            ),
            // 正文 + 行内「应用模板」胶囊
            Stack(children: [
              TextField(
                controller: _body,
                onChanged: (v) => _onEdit(_title.text, v),
                maxLines: null,
                keyboardType: TextInputType.multiline,
                style: QType.body.copyWith(color: p.label, fontSize: 16, height: 26 / 16),
                cursorColor: p.accent,
                decoration: InputDecoration(
                  isDense: true, contentPadding: EdgeInsets.zero,
                  border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none,
                  hintText: '',
                ),
              ),
              if (_body.text.isEmpty)
                Positioned(
                  top: 0, left: 0, right: 0,
                  child: Row(children: [
                    IgnorePointer(child: Text('开始写点什么或者',
                      style: QType.body.copyWith(color: p.label3, fontSize: 16))),
                    const SizedBox(width: 10),
                    QPressable(
                      p: p, borderRadius: BorderRadius.circular(999),
                      onTap: () => setState(() => _showTemplates = true),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                        decoration: BoxDecoration(
                          color: p.field, borderRadius: BorderRadius.circular(999)),
                        child: Row(mainAxisSize: MainAxisSize.min, children: [
                          QIcon('docText', size: 13, color: p.label2, strokeWidth: 1.9),
                          const SizedBox(width: 5),
                          Text('应用模板', style: QType.sub.copyWith(color: p.label2, fontSize: 12.5)),
                        ]),
                      ),
                    ),
                  ]),
                ),
            ]),
            if (_showTemplates && _body.text.isEmpty) ...[
              const SizedBox(height: 38),
              Row(children: [
                QIcon('sparkText', size: 16, color: p.label3, strokeWidth: 1.9),
                const SizedBox(width: 8),
                Text('快捷模板', style: QType.sub.copyWith(color: p.label3, fontSize: 13.5)),
              ]),
              const SizedBox(height: 16),
              Row(children: [
                for (int i = 0; i < templates.length; i += 2) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(child: _templateCard(templates[i])),
                ],
              ]),
              const SizedBox(height: 10),
              Row(children: [
                for (int i = 1; i < templates.length; i += 2) ...[
                  if (i > 1) const SizedBox(width: 10),
                  Expanded(child: _templateCard(templates[i])),
                ],
              ]),
            ],
          ],
        )),
        // 底部格式工具栏
        Container(
          decoration: BoxDecoration(
            color: p.dark ? Colors.white.withOpacity(0.04) : Colors.white.withOpacity(0.6),
            border: Border(top: BorderSide(color: p.hairline, width: 0.5)),
          ),
          padding: EdgeInsets.fromLTRB(10, 8, 10, 8 + MediaQuery.of(context).viewInsets.bottom),
          child: SizedBox(height: 42, child: Row(children: [
            _toolBtn('plus', '插入模板', () => setState(() => _showTemplates = true), solid: true),
            _toolBtn('sparkText', '模板', () => setState(() => _showTemplates = true)),
            _toolBtn('textformat', '标题', () => _insertText('# ')),
            Container(width: 1, height: 20, margin: const EdgeInsets.symmetric(horizontal: 4), color: p.hairlineStrong),
            _toolBtn('bullet', '项目符号', () => _insertText('- ')),
            _toolBtn('listNum', '编号列表', () => _insertText('1. ')),
            _toolBtn('checkList', '待办清单', () => _insertText('- [ ] ')),
            const Spacer(),
            Text('$chars 字', style: QType.sub.copyWith(color: p.label3, fontSize: 11.5)),
          ])),
        ),
      ]),
      if (_menuOpen) Positioned(
        top: 50, right: 14,
        child: QGlassSurface(
          p: p, blur: 20, opacity: p.dark ? 0.92 : 0.96,
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(width: 150, child: Column(mainAxisSize: MainAxisSize.min, children: [
            _menuItem('docOnDoc', '复制内容', _copyNote),
            Divider(height: 0.5, thickness: 0.5, color: p.hairline),
            _menuItem('trash', '删除随手记', () => _delete(note)),
          ])),
        ),
      ),
    ]);
  }

  Widget _editorActions() {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      QPressable(p: p, onTap: _undo.isEmpty ? null : _undoAction,
        borderRadius: BorderRadius.circular(999),
        child: Opacity(opacity: _undo.isEmpty ? 0.32 : 1,
          child: QIcon('undo', size: 19, color: p.label2, strokeWidth: 1.9))),
      const SizedBox(width: 12),
      QPressable(p: p, onTap: _redo.isEmpty ? null : _redoAction,
        borderRadius: BorderRadius.circular(999),
        child: Opacity(opacity: _redo.isEmpty ? 0.32 : 1,
          child: QIcon('redo', size: 19, color: p.label2, strokeWidth: 1.9))),
      const SizedBox(width: 12),
      QPressable(p: p, onTap: _copyNote,
        borderRadius: BorderRadius.circular(999),
        child: QIcon('share', size: 19, color: p.accent, strokeWidth: 1.9)),
      const SizedBox(width: 12),
      QPressable(p: p, onTap: () => setState(() => _menuOpen = !_menuOpen),
        borderRadius: BorderRadius.circular(999),
        child: QIcon('dots', size: 19, color: p.accent, strokeWidth: 2.4)),
    ]);
  }

  Widget _menuItem(String icon, String label, VoidCallback onTap) {
    return QPressable(
      p: p, onTap: () { setState(() => _menuOpen = false); onTap(); },
      child: SizedBox(height: 44, child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(children: [
          QIcon(icon, size: 16, color: label.contains('删除') ? p.destructive : p.label2, strokeWidth: 1.9),
          const SizedBox(width: 10),
          Text(label, style: QType.sub.copyWith(
            color: label.contains('删除') ? p.destructive : p.label, fontSize: 13.5)),
        ]),
      )),
    );
  }

  Widget _templateCard(Map<String, String> tpl) {
    return QPressable(
      p: p, borderRadius: BorderRadius.circular(999),
      onTap: () => _applyTemplate(tpl),
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: p.dark ? Colors.white.withOpacity(0.055) : Colors.white.withOpacity(0.7),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: p.hairline, width: 0.5),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          QIcon(tpl['icon']!, size: 15, color: p.accent, strokeWidth: 2),
          const SizedBox(width: 7),
          Flexible(child: Text(tpl['name']!, maxLines: 1, overflow: TextOverflow.ellipsis,
            style: QType.sub.copyWith(color: p.label, fontSize: 13.5, fontWeight: FontWeight.w500))),
        ]),
      ),
    );
  }

  Widget _toolBtn(String icon, String label, VoidCallback onTap, {bool solid = false}) {
    return QPressable(
      p: p, borderRadius: BorderRadius.circular(999), onTap: onTap,
      child: Container(
        width: 36, height: 36,
        decoration: BoxDecoration(
          color: solid ? p.accentFill : Colors.transparent,
          borderRadius: BorderRadius.circular(999)),
        child: Center(child: Tooltip(message: label,
          child: QIcon(icon, size: 17,
            color: solid ? p.accentOnFill : p.label2, strokeWidth: 1.9))),
      ),
    );
  }

  Widget _fab() {
    final bottom = 26 + MediaQuery.of(context).padding.bottom;
    return Positioned(
      right: 22, bottom: bottom,
      child: QPressable(
        p: p, borderRadius: BorderRadius.circular(999),
        onTap: () => _openEditor(null),
        child: Container(
          width: 58, height: 58,
          decoration: BoxDecoration(
            color: p.accentFill,
            borderRadius: BorderRadius.circular(999),
            boxShadow: [
              BoxShadow(color: p.glassEdge, blurRadius: 14, offset: const Offset(0, 5)),
            ],
          ),
          child: Center(child: QIcon('plus', size: 26, color: p.accentOnFill, strokeWidth: 2.2)),
        ),
      ),
    );
  }

  Widget _highlight(String text, QPalette p, {int maxLines = 3, TextStyle? style}) {
    final q = _query;
    if (q.isEmpty || text.isEmpty || !text.toLowerCase().contains(q)) {
      return Text(text, style: style, maxLines: maxLines, overflow: TextOverflow.ellipsis);
    }
    final spans = <TextSpan>[];
    var start = 0;
    while (true) {
      final i = text.toLowerCase().indexOf(q, start);
      if (i < 0) break;
      if (i > start) spans.add(TextSpan(text: text.substring(start, i)));
      spans.add(TextSpan(text: text.substring(i, i + q.length),
        style: TextStyle(color: p.accent, fontWeight: FontWeight.w500)));
      start = i + q.length;
    }
    if (start < text.length) spans.add(TextSpan(text: text.substring(start)));
    return RichText(
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      text: TextSpan(style: style, children: spans),
    );
  }
}

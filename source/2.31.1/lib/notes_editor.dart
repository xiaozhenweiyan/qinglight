import 'dart:async';
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'glass.dart';
import 'icons.dart';
import 'notes_markdown.dart';
import 'notes_media.dart';
import 'notes_store.dart';
import 'theme.dart';
import 'widgets.dart';

const List<Map<String, String>> noteTemplates = [
  {'name': '写文章', 'icon': 'docText', 'text': '标题：\n\n一、\n\n二、\n\n三、\n\n结语：'},
  {'name': '头脑风暴', 'icon': 'sparkText', 'text': '主题：\n\n- 想法 1\n- 想法 2\n- 想法 3\n'},
  {'name': '提纲', 'icon': 'textAlign', 'text': '一、背景\n  1. \n  2. \n二、方案\n  1. \n'},
  {'name': '待办清单', 'icon': 'checkList', 'text': '- [ ] 待办 1\n- [ ] 待办 2\n- [ ] 待办 3\n'},
  {'name': '小红书', 'icon': 'note', 'text': '标题｜\n\n正文\n\n#标签 #标签\n'},
  {'name': '更多', 'icon': 'plus', 'text': '日期：\n地点：\n内容：\n'},
];

class _EditorSnapshot {
  final String title;
  final List<NoteBlock> blocks;
  final String focusBlockId;
  final int cursor;
  const _EditorSnapshot(this.title, this.blocks, this.focusBlockId, this.cursor);
}

/// 块式笔记编辑器：每个内容块独立编辑、删除、移动与排序，
/// 输入时只更新当前块自身，不重建整页或重排全部笔记。
class NotesEditor extends StatefulWidget {
  final NoteItem note;
  final QPalette p;
  final ValueChanged<String> onToast;
  final void Function(String title) onWikiTap;
  final ValueChanged<NoteItem>? onTitleChanged;
  const NotesEditor({
    Key? key,
    required this.note,
    required this.p,
    required this.onToast,
    required this.onWikiTap,
    this.onTitleChanged,
  }) : super(key: key);

  @override
  State<NotesEditor> createState() => NotesEditorState();
}

class NotesEditorState extends State<NotesEditor> {
  final TextEditingController _title = TextEditingController();
  final ValueNotifier<int> _chars = ValueNotifier<int>(0);
  /// 自动保存状态指示：让「输入即自动保存」可被看见，减少是否落盘的焦虑
  final ValueNotifier<String> _saveState = ValueNotifier<String>('已保存');
  Timer? _saveTimer;
  final List<_EditorSnapshot> _undo = [];
  final List<_EditorSnapshot> _redo = [];
  int _lastSnapshotAt = 0;
  bool _showTemplates = true;
  bool _previewMode = false;
  /// 编辑区只做 Markdown 源码编辑，不再“写一句显示一句”；
  /// 需要看渲染效果时点工具栏的「预览 Markdown」按钮切到阅读视图。
  bool _livePreview = false;
  /// 默认「整篇输入」：整篇 Markdown 就是一个普通的多行文本域，
  /// 不再把每一行拆成独立的块（每行一个输入框 + 拖动手柄）。
  /// 需要块级能力时可切回分块编辑。
  bool _sourceMode = true;
  final TextEditingController _source = TextEditingController();
  final FocusNode _sourceFocus = FocusNode();
  String _focusBlockId = '';
  final Map<String, FocusNode> _focusNodes = {};
  final Map<String, TextEditingController> _controllers = {};
  String? _menuBlockId;

  NotesRepository get repo => NotesRepository.instance;
  QPalette get p => widget.p;
  NoteItem get note => widget.note;

  @override
  void initState() {
    super.initState();
    _title.text = note.title;
    if (note.blocks.isEmpty) note.blocks = parseMarkdownBlocks(note.body);
    _source.text = note.body.trim().isNotEmpty
        ? note.body
        : note.blocks.map((b) => b.markdown).join('\n\n');
    _showTemplates = note.body.trim().isEmpty;
    _refreshChars();
  }

  @override
  void dispose() {
    _title.dispose();
    _source.dispose();
    _sourceFocus.dispose();
    _saveTimer?.cancel();
    _saveState.dispose();
    _chars.dispose();
    for (final f in _focusNodes.values) {
      f.dispose();
    }
    _focusNodes.clear();
    for (final c in _controllers.values) {
      c.dispose();
    }
    _controllers.clear();
    super.dispose();
  }

  FocusNode _focusFor(String id) => _focusNodes.putIfAbsent(id, () => FocusNode());

  TextEditingController _controllerFor(NoteBlock b) => _controllers.putIfAbsent(
        b.id,
        () => TextEditingController(text: b.markdown),
      );

  /// 同步控制器集合与当前块列表，回收已删除块的控制器。
  void _syncControllers() {
    final ids = note.blocks.map((b) => b.id).toSet();
    final stale = _controllers.keys.where((id) => !ids.contains(id)).toList();
    for (final id in stale) {
      _controllers.remove(id)?.dispose();
      _focusNodes.remove(id)?.dispose();
    }
    for (final b in note.blocks) {
      final c = _controllerFor(b);
      if (!(_focusNodes[b.id]?.hasFocus ?? false) && c.text != b.markdown) {
        c.text = b.markdown;
      }
    }
  }

  void _refreshChars() {
    _chars.value = '${note.title}${note.body}'.runes.length;
  }

  void _pushUndo({String? focusId, int cursor = 0}) {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastSnapshotAt < 650 && _undo.isNotEmpty) return;
    _undo.add(_EditorSnapshot(
      note.title,
      note.blocks.map((b) => b.copy()).toList(),
      focusId ?? _focusBlockId,
      cursor,
    ));
    if (_undo.length > 80) _undo.removeAt(0);
    _redo.clear();
    _lastSnapshotAt = now;
  }

  void _touch({bool immediate = false}) {
    if (_sourceMode) {
      // 整篇输入模式下 body 是用户原文，不能被 blocks 反向覆盖（否则空行/缩进会被规范化掉）
      note.at = DateTime.now().millisecondsSinceEpoch;
      repo.markChanged(immediate: immediate);
    } else {
      _syncControllers();
      repo.touch(note);
    }
    _refreshChars();
    widget.onTitleChanged?.call(note);
    if (immediate) repo.flush();
    // 与 NotesRepository 的 420ms 防抖写盘同步给出「保存中 → 已保存」反馈
    _saveState.value = '保存中';
    _saveTimer?.cancel();
    _saveTimer = Timer(Duration(milliseconds: immediate ? 120 : 620), () {
      if (mounted) _saveState.value = '已保存';
    });
  }

  void _onTitleChanged(String v) {
    _pushUndo();
    note.title = v;
    note.at = DateTime.now().millisecondsSinceEpoch;
    _touch();
  }

  /// 输入块内容：只就地更新该块与数据模型，不触发父级或列表重建。
  void _onBlockChanged(NoteBlock block, String raw) {
    _pushUndo(focusId: block.id);
    final parsed = raw.trim().isEmpty
        ? [NoteBlock(id: block.id, type: 'paragraph', text: '')]
        : parseMarkdownBlocks(raw);
    if (parsed.isEmpty) return;
    final first = parsed.first;
    block.type = first.type;
    block.text = first.text;
    block.meta = first.meta;
    // 粘贴多行 Markdown 时自动拆分块，单块输入保持原 id 与焦点
    if (parsed.length > 1) {
      final idx = note.blocks.indexOf(block);
      note.blocks.remove(block);
      first.id = block.id; // 保持当前 Tile 的 Key 与焦点不丢失
      note.blocks.insertAll(idx.clamp(0, note.blocks.length), parsed);
    }
    _touch();
  }

  /// 整篇输入：一次编辑整篇 Markdown，实时解析成块供预览与列表使用。
  void _onSourceChanged(String raw) {
    _pushUndo();
    note.body = raw;
    note.blocks = parseMarkdownBlocks(raw);
    _touch();
  }

  /// 在源码光标处插入一段 Markdown（工具栏按钮 / 模板 / 图片 / 附件共用）。
  void _insertSource(String snippet) {
    final c = _source;
    final text = c.text;
    final sel = c.selection;
    final start = (sel.start < 0 || sel.start > text.length) ? text.length : sel.start;
    final end = (sel.end < 0 || sel.end > text.length) ? start : sel.end;
    final pre = text.substring(0, start);
    final post = text.substring(end);
    // 让插入内容独占一行，避免粘在上一行末尾
    final lead = pre.isNotEmpty && !pre.endsWith('\n') ? '\n' : '';
    final tail = post.isNotEmpty && !post.startsWith('\n') ? '\n' : '';
    final next = '$pre$lead$snippet$tail$post';
    final cursor = pre.length + lead.length + snippet.length;
    c.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: cursor),
    );
    _onSourceChanged(next);
    _sourceFocus.requestFocus();
  }

  /// 整篇输入 / 分块编辑 互相切换。
  void _toggleSourceMode() {
    if (_sourceMode) {
      // 源码 → 块：把当前文本解析成块
      note.blocks = parseMarkdownBlocks(_source.text);
      note.syncBody();
      _syncControllers();
    } else {
      // 块 → 源码：把块合成 Markdown 原文
      note.syncBody();
      _source.text = note.body;
    }
    setState(() => _sourceMode = !_sourceMode);
    _touch();
    widget.onToast(_sourceMode ? '已切换为整篇输入' : '已切换为分块编辑');
  }

  void _restoreSnapshot(_EditorSnapshot s) {
    note.title = s.title;
    _title.text = s.title;
    note.blocks = s.blocks.map((b) => b.copy()).toList();
    if (note.blocks.isEmpty) note.blocks.add(NoteBlock());
    note.syncBody();
    if (_sourceMode) _source.text = note.body;
    _focusBlockId = s.focusBlockId;
    if (!_sourceMode) _syncControllers();
    _touch();
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_sourceMode) {
        _sourceFocus.requestFocus();
        return;
      }
      final target = note.blocks.firstWhere(
        (b) => b.id == s.focusBlockId,
        orElse: () => note.blocks.first,
      );
      final c = _controllerFor(target);
      final focus = _focusFor(target.id);
      c.selection = TextSelection.collapsed(
        offset: s.cursor.clamp(0, c.text.length),
      );
      focus.requestFocus();
    });
  }

  void undo() {
    if (_undo.isEmpty) return;
    _redo.add(_EditorSnapshot(
      note.title, note.blocks.map((b) => b.copy()).toList(), _focusBlockId, 0));
    _restoreSnapshot(_undo.removeLast());
    _lastSnapshotAt = 0;
    widget.onToast('已撤销');
  }

  void redo() {
    if (_redo.isEmpty) return;
    _undo.add(_EditorSnapshot(
      note.title, note.blocks.map((b) => b.copy()).toList(), _focusBlockId, 0));
    _restoreSnapshot(_redo.removeLast());
    _lastSnapshotAt = 0;
    widget.onToast('已重做');
  }

  void _insertBlock(NoteBlock b, {int? at}) {
    if (_sourceMode) {
      _insertSource(b.markdown);
      setState(() => _showTemplates = false);
      return;
    }
    _pushUndo();
    final idx = at ?? note.blocks.indexWhere((e) => e.id == _focusBlockId) + 1;
    note.blocks.insert(idx.clamp(0, note.blocks.length), b);
    _focusBlockId = b.id;
    _touch(immediate: true);
    setState(() => _showTemplates = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNodes[b.id]?.requestFocus();
    });
  }

  void _removeBlock(NoteBlock b) {
    _pushUndo();
    final idx = note.blocks.indexOf(b);
    note.blocks.remove(b);
    if (note.blocks.isEmpty) note.blocks.add(NoteBlock());
    if (_focusBlockId == b.id) {
      _focusBlockId = note.blocks[(idx - 1).clamp(0, note.blocks.length - 1)].id;
    }
    _touch(immediate: true);
    setState(() => _menuBlockId = null);
  }

  void _duplicateBlock(NoteBlock b) {
    final copy = b.copy()..id = DateTime.now().microsecondsSinceEpoch.toString();
    _insertBlock(copy, at: note.blocks.indexOf(b) + 1);
    setState(() => _menuBlockId = null);
  }

  void _moveBlock(NoteBlock b, int delta) {
    final idx = note.blocks.indexOf(b);
    final target = idx + delta;
    if (idx < 0 || target < 0 || target >= note.blocks.length) return;
    _pushUndo();
    note.blocks.removeAt(idx);
    note.blocks.insert(target, b);
    _touch(immediate: true);
    setState(() => _menuBlockId = null);
  }

  void _reorder(int oldIndex, int newIndex) {
    _pushUndo();
    if (newIndex > oldIndex) newIndex -= 1;
    final item = note.blocks.removeAt(oldIndex);
    note.blocks.insert(newIndex, item);
    _touch(immediate: true);
    setState(() {});
  }

  void _changeType(NoteBlock b, String type, {Map<String, dynamic>? meta}) {
    _pushUndo();
    b.type = type;
    b.meta = meta ?? <String, dynamic>{};
    _touch(immediate: true);
    setState(() => _menuBlockId = null);
    WidgetsBinding.instance.addPostFrameCallback((_) => _focusNodes[b.id]?.requestFocus());
  }

  /// 围绕选中文本包裹 Markdown 标记，并保持光标位置。
  void _wrapSelection(String prefix, String suffix) {
    if (_sourceMode) {
      final c = _source;
      final text = c.text;
      final sel = c.selection;
      final start = (sel.start < 0 || sel.start > text.length) ? text.length : sel.start;
      final end = (sel.end < 0 || sel.end > text.length) ? start : sel.end;
      final selected = text.substring(start, end);
      final inner = selected.isEmpty ? '文本' : selected;
      final next = '${text.substring(0, start)}$prefix$inner$suffix${text.substring(end)}';
      final cursor = start + prefix.length + inner.length;
      _pushUndo();
      c.value = TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(offset: cursor),
      );
      _onSourceChanged(next);
      _sourceFocus.requestFocus();
      return;
    }
    final target = note.blocks.firstWhere(
      (b) => b.id == _focusBlockId,
      orElse: () => note.blocks.first,
    );
    final focus = _focusNodes[target.id];
    if (focus == null || !focus.hasFocus) {
      _insertBlock(NoteBlock(type: 'paragraph', text: '$prefix文本$suffix'));
      return;
    }
    final c = _controllerFor(target);
    final sel = c.selection;
    final start = sel.start.clamp(0, c.text.length);
    final end = sel.end.clamp(0, c.text.length);
    final selected = c.text.substring(start, end);
    final inner = selected.isEmpty ? '文本' : selected;
    final next = '${c.text.substring(0, start)}$prefix$inner$suffix${c.text.substring(end)}';
    _pushUndo(focusId: target.id, cursor: start + prefix.length + inner.length);
    c.text = next;
    c.selection = TextSelection.collapsed(offset: start + prefix.length + inner.length);
    _onBlockChanged(target, next);
  }

  Future<void> _insertImage() async {
    final picked = await NotesMedia.pickImage();
    if (picked == null) {
      widget.onToast('未选择图片');
      return;
    }
    _insertBlock(NoteBlock(
      type: 'image',
      text: '${picked['name'] ?? ''}',
      meta: {'path': picked['path'] ?? '', 'width': picked['width'], 'height': picked['height']},
    ));
    widget.onToast('已插入图片');
  }

  Future<void> _insertFiles() async {
    final picked = await NotesMedia.pickFiles();
    if (picked.isEmpty) {
      widget.onToast('未选择文件');
      return;
    }
    for (final f in picked) {
      _insertBlock(NoteBlock(
        type: 'attachment',
        text: '${f['name'] ?? '附件'}',
        meta: {'path': f['path'] ?? '', 'name': f['name'] ?? '附件', 'size': f['size']},
      ));
      note.attachments.add(Map<String, dynamic>.from(f));
    }
    _touch(immediate: true);
    widget.onToast('已添加 ${picked.length} 个附件');
  }

  Future<void> _insertLink() async {
    final urlController = TextEditingController();
    final labelController = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.dark ? const Color(0xFF242426) : Colors.white,
        title: Text('插入超链接', style: QType.headline.copyWith(color: p.label)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: urlController, autofocus: true,
            style: QType.body.copyWith(color: p.label),
            decoration: InputDecoration(hintText: 'https://example.com',
              hintStyle: QType.sub.copyWith(color: p.label3)),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: labelController,
            style: QType.body.copyWith(color: p.label),
            decoration: InputDecoration(hintText: '显示文字（可选）',
              hintStyle: QType.sub.copyWith(color: p.label3)),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false),
              child: Text('取消', style: QType.sub.copyWith(color: p.label2))),
          TextButton(onPressed: () => Navigator.pop(ctx, true),
              child: Text('插入', style: QType.sub.copyWith(color: p.accent))),
        ],
      ),
    );
    if (ok != true) return;
    final url = urlController.text.trim();
    if (url.isEmpty) return;
    _insertBlock(NoteBlock(
      type: 'link',
      text: labelController.text.trim().isEmpty ? url : labelController.text.trim(),
      meta: {'url': url},
    ));
  }

  void _applyTemplate(Map<String, String> tpl) {
    if (_sourceMode) {
      _insertSource(tpl['text'] ?? '');
      setState(() => _showTemplates = false);
      widget.onToast('已插入「${tpl['name']}」模板');
      return;
    }
    final blocks = parseMarkdownBlocks(tpl['text'] ?? '');
    _pushUndo();
    final idx = note.blocks.indexWhere((e) => e.id == _focusBlockId) + 1;
    note.blocks.insertAll(idx.clamp(0, note.blocks.length), blocks);
    // 移除模板插入点上的空块
    if (idx > 0 && idx - 1 < note.blocks.length &&
        note.blocks[idx - 1].text.isEmpty && note.blocks[idx - 1].type == 'paragraph') {
      note.blocks.removeAt(idx - 1);
    }
    _touch(immediate: true);
    setState(() => _showTemplates = false);
    widget.onToast('已插入「${tpl['name']}」模板');
  }

  @override
  Widget build(BuildContext context) {
    final content = Column(children: [
      Expanded(
        child: _previewMode
            ? _readingView()
            : ListView(
                padding: EdgeInsets.fromLTRB(20, 10, 20, 24 + MediaQuery.of(context).viewInsets.bottom),
                children: [
                  _metaBar(),
                  TextField(
                    controller: _title,
                    onChanged: _onTitleChanged,
                    style: QType.headline.copyWith(
                        color: p.label, fontSize: 26, fontWeight: FontWeight.w500, letterSpacing: -0.6),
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
                  if (note.body.trim().isEmpty) Padding(
                    padding: const EdgeInsets.fromLTRB(26, 0, 0, 4),
                    child: Row(children: [
                      IgnorePointer(child: Text('开始写点什么或者',
                        style: QType.body.copyWith(color: p.label3, fontSize: 15.5))),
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
                            Text('应用模板',
                                style: QType.sub.copyWith(color: p.label2, fontSize: 12.5)),
                          ]),
                        ),
                      ),
                    ]),
                  ),
                  _sourceMode ? _sourceField() : _blockList(),
                  if (_showTemplates && note.body.trim().isEmpty) ...[
                    const SizedBox(height: 30),
                    Row(children: [
                      QIcon('sparkText', size: 16, color: p.label3, strokeWidth: 1.9),
                      const SizedBox(width: 8),
                      Text('快捷模板', style: QType.sub.copyWith(color: p.label3, fontSize: 13.5)),
                    ]),
                    const SizedBox(height: 16),
                    Row(children: [
                      if (noteTemplates.isNotEmpty) Expanded(child: _templateCard(noteTemplates[0])),
                      const SizedBox(width: 10),
                      Expanded(child: _templateCard(noteTemplates[1])),
                    ]),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(child: _templateCard(noteTemplates[2])),
                      const SizedBox(width: 10),
                      Expanded(child: _templateCard(noteTemplates[3])),
                    ]),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(child: _templateCard(noteTemplates[4])),
                      const SizedBox(width: 10),
                      Expanded(child: _templateCard(noteTemplates[5])),
                    ]),
                  ],
                ],
              ),
      ),
      _toolbar(),
    ]);
    // 编辑区把背后的夜景轻虚化，再铺高不透明暖纸底：背景退后，文字站到最前。
    // 不用磨砂玻璃高光，保持纸感而非塑料感。
    return Stack(children: [
      Positioned.fill(child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          color: p.dark ? const Color(0xF015161C) : const Color(0xF5F6F1E7),
        ),
      )),
      Positioned.fill(child: content),
      // 块菜单打开时，在最上层叠一层透明点击层，点击任意空白处即关闭菜单。
      if (_menuBlockId != null)
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: () => setState(() => _menuBlockId = null),
          ),
        ),
    ]);
  }

  Widget _metaBar() {
    final style = repo.notebookStyle(note.notebook);
    final badgeColor = note.cover != null
        ? ofHex(note.cover, p.accent)
        : (style != null ? ofHex(style.color, p.accent) : p.accent);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 18),
      child: Row(children: [
        QPressable(
          p: p, borderRadius: BorderRadius.circular(8),
          onTap: _pickNotebook,
          child: Row(children: [
            Container(
              width: 18, height: 18,
              decoration: BoxDecoration(
                color: badgeColor,
                borderRadius: BorderRadius.circular(5),
              ),
              child: Center(child: note.icon != null
                  ? Text(note.icon!, style: const TextStyle(fontSize: 12))
                  : QIcon('book', size: 12, color: p.accentOnFill, strokeWidth: 2.2)),
            ),
            const SizedBox(width: 8),
            Text(repo.notebookPath(note.notebook),
                style: QType.sub.copyWith(color: p.label2, fontSize: 14)),
            const SizedBox(width: 4),
            QIcon('chevDown', size: 14, color: p.label3, strokeWidth: 2),
          ]),
        ),
        if (note.tags.isNotEmpty) ...[
          const SizedBox(width: 8),
          for (final t in note.tags.take(2))
            Container(
              margin: const EdgeInsets.only(right: 5),
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(color: p.accentWash, borderRadius: BorderRadius.circular(999)),
              child: Text('#$t', style: QType.sub.copyWith(color: p.accent, fontSize: 11)),
            ),
        ],
        const Spacer(),
        Text(_dateLabel(note.at), style: QType.sub.copyWith(color: p.label3, fontSize: 12.5)),
      ]),
    );
  }

  /// 整篇输入的文本域：一个普通的、可滚动的多行输入框，
  /// 里面就是完整的 Markdown 原文，不再按行拆成一个个小块。
  Widget _sourceField() {
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: TextField(
        key: const ValueKey('note-source-field'),
        controller: _source,
        focusNode: _sourceFocus,
        onChanged: _onSourceChanged,
        maxLines: null,
        minLines: 10,
        keyboardType: TextInputType.multiline,
        textInputAction: TextInputAction.newline,
        style: QType.body.copyWith(color: p.label, fontSize: 15.5, height: 26 / 15.5),
        cursorColor: p.accent,
        decoration: InputDecoration(
          isDense: true,
          contentPadding: const EdgeInsets.only(bottom: 12),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          hintText: '在这里写 Markdown，写完后点下方「预览」看渲染效果',
          hintStyle: QType.sub.copyWith(color: p.label3, fontSize: 14.5),
        ),
      ),
    );
  }

  Widget _blockList() {
    return ReorderableListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: note.blocks.length,
      buildDefaultDragHandles: false,
      onReorder: _reorder,
      itemBuilder: (context, index) {
        final b = note.blocks[index];
        return NoteBlockTile(
          key: ValueKey(b.id),
          block: b,
          index: index,
          total: note.blocks.length,
          p: p,
          focusNode: _focusFor(b.id),
          controller: _controllerFor(b),
          livePreview: _livePreview,
          menuOpen: _menuBlockId == b.id,
          onFocus: (id) => _focusBlockId = id,
          onChanged: (raw) => _onBlockChanged(b, raw),
          onMove: (d) => _moveBlock(b, d),
          onDelete: () => _removeBlock(b),
          onDuplicate: () => _duplicateBlock(b),
          onChangeType: (type, meta) => _changeType(b, type, meta: meta),

          onMenu: () => setState(() => _menuBlockId = _menuBlockId == b.id ? null : b.id),
          onCloseMenu: () => setState(() => _menuBlockId = null),
          onWikiTap: widget.onWikiTap,
          onLinkTap: (url) => NoteLinkHandler.openUrl(url, widget.onToast),
          onAttachmentTap: (path) => NoteLinkHandler.openAttachment(path, widget.onToast),
        );
      },
    );
  }

  Widget _readingView() {
    return ListView(
      padding: EdgeInsets.fromLTRB(20, 10, 20, 30 + MediaQuery.of(context).viewInsets.bottom),
      children: [
        _metaBar(),
        if (note.title.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Text(note.title,
                style: QType.headline.copyWith(color: p.label, fontSize: 26, fontWeight: FontWeight.w600)),
          ),
        NoteMarkdownView(
          note: note,
          p: p,
          onWikiTap: widget.onWikiTap,
          onLinkTap: (url) => NoteLinkHandler.openUrl(url, widget.onToast),
          onAttachmentTap: (path) => NoteLinkHandler.openAttachment(path, widget.onToast),
          onToggleTodo: (checked, block) {
            _pushUndo();
            block.meta['checked'] = checked;
            note.syncBody();
            if (_sourceMode) _source.text = note.body;
            _touch(immediate: true);
            setState(() {});
          },
        ),
      ],
    );
  }

  Widget _toolbar() {
    return Container(
      decoration: BoxDecoration(
        color: p.dark ? Colors.white.withOpacity(0.04) : Colors.white.withOpacity(0.6),
        border: Border(top: BorderSide(color: p.hairline, width: 0.5)),
      ),
      padding: EdgeInsets.fromLTRB(8, 8, 8, 8 + MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: 42,
        child: Row(children: [
          Expanded(child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              _toolBtn('plus', '插入模板', () => setState(() => _showTemplates = true), solid: true),
              _toolBtn('sparkText', _previewMode ? '返回编辑' : '预览 Markdown',
                  () {
                    FocusScope.of(context).unfocus();
                    setState(() => _previewMode = !_previewMode);
                  },
                  active: _previewMode, solid: !_previewMode),
              _toolBtn('note', _sourceMode ? '切换为分块编辑' : '切换为整篇输入',
                  _toggleSourceMode, active: _sourceMode),
              Container(width: 1, height: 20, margin: const EdgeInsets.symmetric(horizontal: 3), color: p.hairlineStrong),
              _toolBtn('textformat', '标题', () => _insertBlock(NoteBlock(type: 'heading', text: ''))),
              _toolBtn('bold', '粗体', () => _wrapSelection('**', '**')),
              _toolBtn('italic', '斜体', () => _wrapSelection('*', '*')),
              _toolBtn('bullet', '项目符号', () => _insertBlock(NoteBlock(type: 'bullet'))),
              _toolBtn('listNum', '编号列表', () => _insertBlock(NoteBlock(type: 'numbered'))),
              _toolBtn('checkList', '待办清单', () => _insertBlock(NoteBlock(type: 'todo'))),
              _toolBtn('textAlign', '引用', () => _insertBlock(NoteBlock(type: 'quote'))),
              _toolBtn('braces', '代码块', () => _insertBlock(NoteBlock(type: 'code'))),
              _toolBtn('table', '表格', () => _insertBlock(NoteBlock(
                type: 'table', text: '| 列 1 | 列 2 |\n| --- | --- |\n| A | B |'))),
              _toolBtn('math', '数学公式', () => _insertBlock(NoteBlock(type: 'math', text: 'E = mc^2'))),
              _toolBtn('image', '插入图片', _insertImage),
              _toolBtn('link', '插入链接', _insertLink),
              _toolBtn('attach', '本地附件', _insertFiles),
              Container(width: 1, height: 20, margin: const EdgeInsets.symmetric(horizontal: 3), color: p.hairlineStrong),
              _toolBtn('undo', '撤销', undo),
              _toolBtn('redo', '重做', redo),
            ]),
          )),
          const SizedBox(width: 6),
          ValueListenableBuilder<int>(
            valueListenable: _chars,
            builder: (_, c, __) => Text('$c 字',
                style: QType.sub.copyWith(color: p.label3, fontSize: 11.5)),
          ),
          const SizedBox(width: 6),
          ValueListenableBuilder<String>(
            valueListenable: _saveState,
            builder: (_, s, __) => Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 6, height: 6,
                decoration: BoxDecoration(
                  color: s == '已保存' ? p.success : p.accent,
                  borderRadius: BorderRadius.circular(999))),
              const SizedBox(width: 4),
              Text(s, style: QType.sub.copyWith(color: p.label2, fontSize: 11)),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _toolBtn(String icon, String label, VoidCallback onTap,
      {bool solid = false, bool active = false}) {
    return QPressable(
      p: p, borderRadius: qPaperRadius(9), onTap: onTap, hint: label,
      child: Container(
        width: 34, height: 34,
        decoration: BoxDecoration(
          color: solid || active ? p.accentFill : Colors.transparent,
          borderRadius: qPaperRadius(9)),
        child: Center(child: Tooltip(message: label,
          triggerMode: TooltipTriggerMode.manual,
          child: QIcon(icon, size: 17,
            color: solid || active ? p.accentOnFill : p.label2, strokeWidth: 1.9))),
      ),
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

  void _pickNotebook() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: QPaperCard(
          p: p, stripe: p.accent.withOpacity(0.65),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
              child: Text('选择笔记本', style: QType.subBold.copyWith(color: p.label2)),
            ),
            for (final nb in repo.notebooks) ...[
              QPressable(
                p: p, onTap: () {
                  setState(() => note.notebook = nb.id);
                  _touch(immediate: true);
                  Navigator.pop(context);
                },
                child: SizedBox(height: 48, child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Row(children: [
                    Container(width: 10, height: 10,
                      decoration: BoxDecoration(color: ofHex(nb.color, p.accent), shape: BoxShape.circle)),
                    const SizedBox(width: 12),
                    Expanded(child: Text(repo.notebookPath(nb.id),
                        style: QType.body.copyWith(color: p.label))),
                    if (note.notebook == nb.id)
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

  static String _dateLabel(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    final h = d.hour.toString().padLeft(2, '0');
    final min = d.minute.toString().padLeft(2, '0');
    return '${d.year}/$m/$day $h:$min';
  }
}

/// 单个内容块：独立控制器、焦点、Markdown 源编辑、可选实时预览与块菜单。
class NoteBlockTile extends StatefulWidget {
  final NoteBlock block;
  final int index;
  final int total;
  final QPalette p;
  final FocusNode focusNode;
  final TextEditingController controller;
  final bool livePreview;
  final bool menuOpen;
  final ValueChanged<String> onFocus;
  final ValueChanged<String> onChanged;
  final ValueChanged<int> onMove;
  final VoidCallback onDelete;
  final VoidCallback onDuplicate;
  final void Function(String type, Map<String, dynamic>? meta) onChangeType;
  final VoidCallback onMenu;
  final VoidCallback onCloseMenu;
  final void Function(String) onWikiTap;
  final void Function(String) onLinkTap;
  final void Function(String) onAttachmentTap;
  const NoteBlockTile({
    Key? key,
    required this.block,
    required this.index,
    required this.total,
    required this.p,
    required this.focusNode,
    required this.controller,
    required this.livePreview,
    required this.menuOpen,
    required this.onFocus,
    required this.onChanged,
    required this.onMove,
    required this.onDelete,
    required this.onDuplicate,
    required this.onChangeType,
    required this.onMenu,
    required this.onCloseMenu,
    required this.onWikiTap,
    required this.onLinkTap,
    required this.onAttachmentTap,
  }) : super(key: key);

  @override
  State<NoteBlockTile> createState() => NoteBlockTileState();
}

class NoteBlockTileState extends State<NoteBlockTile> {
  TextEditingController get _c => widget.controller;

  String get _hint {
    switch (widget.block.type) {
      case 'heading': return '标题';
      case 'quote': return '引用内容';
      case 'bullet': return '列表项';
      case 'numbered': return '编号项';
      case 'todo': return '待办事项';
      case 'code': return '代码内容';
      case 'table': return '| 列 1 | 列 2 |\n| --- | --- |\n| A | B |';
      case 'math': return '输入数学公式，如 E = mc^2';
      case 'image': return '图片说明（可使用下方图片按钮插入）';
      case 'link': return '链接显示文字';
      case 'attachment': return '附件名称';
      default: return '输入内容，支持 Markdown';
    }
  }

  String get _tag {
    switch (widget.block.type) {
      case 'heading': return 'H${(widget.block.meta['level'] as num?)?.toInt() ?? 1}';
      case 'quote': return '❝';
      case 'bullet': return '•';
      case 'numbered': return '1.';
      case 'todo': return widget.block.meta['checked'] == true ? '☑' : '☐';
      case 'code': return '</>';
      case 'table': return '⊞';
      case 'math': return '∑';
      case 'image': return '▣';
      case 'link': return '↗';
      case 'attachment': return '📎';
      default: return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    final b = widget.block;
    // 编辑区只保留图片/附件的缩略预览；表格等 Markdown 块显示源码，
    // 点「预览 Markdown」按钮再统一渲染。
    final isSpecial = b.type == 'image' || b.type == 'attachment';
    final previewNote = NoteItem(id: 'preview', blocks: [b]);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      decoration: BoxDecoration(
        color: widget.focusNode.hasFocus ? p.accentWash : Colors.transparent,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ReorderableDragStartListener(
            index: widget.index,
            child: SizedBox(
              width: 22, height: 32,
              child: Center(child: QIcon('menu', size: 13, color: p.label3, strokeWidth: 2)),
            ),
          ),
          if (_tag.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 7, right: 6),
              child: Text(_tag, style: QType.subBold.copyWith(color: p.accent, fontSize: 12)),
            ),
          Expanded(child: TextField(
            controller: _c,
            focusNode: widget.focusNode,
            onTap: () => widget.onFocus(b.id),
            onChanged: widget.onChanged,
            maxLines: null,
            keyboardType: TextInputType.multiline,
            style: QType.body.copyWith(
              color: p.label,
              fontSize: b.type == 'heading' ? 18 : 15.5,
              height: 25 / 15.5,
              fontWeight: b.type == 'heading' ? FontWeight.w600 : FontWeight.w400,
              fontFamily: b.type == 'code' ? 'monospace' : null,
              decoration: b.type == 'todo' && b.meta['checked'] == true
                  ? TextDecoration.lineThrough : null,
            ),
            cursorColor: p.accent,
            decoration: InputDecoration(
              isDense: true, contentPadding: const EdgeInsets.symmetric(vertical: 6),
              border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none,
              hintText: _hint,
              hintStyle: QType.sub.copyWith(color: p.label3, fontSize: 15),
            ),
          )),
          QPressable(
            p: p, borderRadius: qPaperRadius(8),
            onTap: widget.onMenu, hint: '块操作',
            child: SizedBox(width: 30, height: 30,
                child: Center(child: QIcon('dots', size: 16, color: p.label3, strokeWidth: 2))),
          ),
        ]),
        if (isSpecial || widget.livePreview)
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 2, 6, 6),
            child: NoteMarkdownView(
              note: previewNote,
              p: p,
              onWikiTap: widget.onWikiTap,
              onLinkTap: widget.onLinkTap,
              onAttachmentTap: widget.onAttachmentTap,
              onToggleTodo: (checked, _) {
                b.meta['checked'] = checked;
                _c.text = b.markdown;
                widget.onChanged(_c.text);
                setState(() {});
              },
            ),
          ),
        if (widget.menuOpen) _blockMenu(),
      ]),
    );
  }

  Widget _blockMenu() {
    final p = widget.p;
    final b = widget.block;
    const types = [
      ['paragraph', '正文', 'docText'],
      ['heading', '标题', 'textformat'],
      ['quote', '引用', 'textAlign'],
      ['bullet', '无序列表', 'bullet'],
      ['numbered', '编号列表', 'listNum'],
      ['todo', '待办', 'checkList'],
      ['code', '代码块', 'braces'],
      ['table', '表格', 'table'],
      ['math', '数学公式', 'math'],
      ['image', '图片', 'image'],
      ['link', '超链接', 'link'],
      ['attachment', '本地附件', 'attach'],
    ];
    return Container(
      margin: const EdgeInsets.fromLTRB(22, 6, 6, 8),
      padding: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: p.dark ? const Color(0xFF2A2A2D) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.hairline, width: 0.6),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Wrap(spacing: 4, runSpacing: 2, children: [
          for (final t in types)
            _miniAction(t[1], t[2], () {
              if (t[0] == 'image') {
                widget.onCloseMenu();
                _pickImageForBlock();
              } else if (t[0] == 'attachment') {
                widget.onCloseMenu();
                _pickFileForBlock();
              } else if (t[0] == 'link') {
                widget.onCloseMenu();
                _insertLinkForBlock();
              } else {
                widget.onChangeType(t[0], t[0] == 'heading' ? {'level': 1} : null);
              }
            }, active: b.type == t[0]),
        ]),
        Divider(height: 0.5, thickness: 0.5, color: p.hairline),
        Row(children: [
          _miniAction('上移', 'chevUp', () => widget.onMove(-1), hint: '上移'),
          _miniAction('下移', 'chevDown', () => widget.onMove(1), hint: '下移'),
          _miniAction('复制', 'docOnDoc', widget.onDuplicate),
          const Spacer(),
          _miniAction('删除', 'trash', widget.onDelete, destructive: true),
        ]),
      ]),
    );
  }

  Widget _miniAction(String label, String icon, VoidCallback tap,
      {bool active = false, bool destructive = false, String? hint}) {
    final p = widget.p;
    return QPressable(
      p: p, borderRadius: qPaperRadius(8), onTap: tap, hint: hint ?? label,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: active ? p.accentWash : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          QIcon(icon, size: 13,
              color: destructive ? p.destructive : (active ? p.accent : p.label2), strokeWidth: 2),
          const SizedBox(width: 4),
          Text(label, style: QType.sub.copyWith(
              color: destructive ? p.destructive : (active ? p.accent : p.label2), fontSize: 11.5)),
        ]),
      ),
    );
  }

  Future<void> _pickImageForBlock() async {
    final picked = await NotesMedia.pickImage();
    if (picked == null) return;
    widget.block.type = 'image';
    widget.block.text = '${picked['name'] ?? ''}';
    widget.block.meta = {'path': picked['path'] ?? ''};
    _c.text = widget.block.markdown;
    widget.onChanged(_c.text);
    setState(() {});
  }

  Future<void> _pickFileForBlock() async {
    final picked = await NotesMedia.pickFiles();
    if (picked.isEmpty) return;
    final f = picked.first;
    widget.block.type = 'attachment';
    widget.block.text = '${f['name'] ?? '附件'}';
    widget.block.meta = {'path': f['path'] ?? '', 'name': f['name'] ?? '附件'};
    _c.text = widget.block.markdown;
    widget.onChanged(_c.text);
    setState(() {});
  }

  Future<void> _insertLinkForBlock() async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: widget.p.dark ? const Color(0xFF242426) : Colors.white,
        title: Text('输入链接地址', style: QType.headline.copyWith(color: widget.p.label)),
        content: TextField(controller: c, autofocus: true,
            style: QType.body.copyWith(color: widget.p.label),
            decoration: InputDecoration(hintText: 'https://',
                hintStyle: QType.sub.copyWith(color: widget.p.label3))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false),
              child: Text('取消', style: QType.sub.copyWith(color: widget.p.label2))),
          TextButton(onPressed: () => Navigator.pop(ctx, true),
              child: Text('确定', style: QType.sub.copyWith(color: widget.p.accent))),
        ],
      ),
    );
    if (ok != true || c.text.trim().isEmpty) return;
    final url = c.text.trim();
    widget.block.type = 'link';
    widget.block.text = url;
    widget.block.meta = {'url': url};
    _c.text = widget.block.markdown;
    widget.onChanged(_c.text);
    setState(() {});
  }
}

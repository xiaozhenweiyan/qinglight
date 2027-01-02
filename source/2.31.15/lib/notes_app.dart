import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'glass.dart';
import 'grid_bg.dart';
import 'icons.dart';
import 'notes_editor.dart';
import 'notes_markdown.dart';
import 'notes_media.dart';
import 'notes_store.dart';
import 'registry.dart';
import 'theme.dart';
import 'widgets.dart';

/// 随手记：完整的独立笔记 App 界面。
/// 在原「按月份分组 + 全文搜索 + 悬浮加号 + 沉浸式编辑」基础上升级为：
/// 块式编辑器、笔记本多级分类、标签与颜色、灵感收集箱、多条件搜索、
/// 双向链接与知识图谱、时间轴与日记、多媒体附件、回收站与导入导出。
/// 所有内容只保存在本机，并完全兼容旧版笔记数据。
class NotesApp extends StatefulWidget {
  final ToolContext ctx;
  const NotesApp({Key? key, required this.ctx}) : super(key: key);
  @override
  State<NotesApp> createState() => NotesAppState();
}

class _ListEntry {
  final String? header;
  final NoteItem? note;
  const _ListEntry.header(this.header) : note = null;
  const _ListEntry.note(this.note) : header = null;
}

class NotesAppState extends State<NotesApp> with WidgetsBindingObserver {
  final TextEditingController _search = TextEditingController();
  final TextEditingController _capture = TextEditingController();
  final GlobalKey<NotesEditorState> _editorKey = GlobalKey<NotesEditorState>();
  Timer? _captureTimer;
  Timer? _autosaveTimer;
  String? _captureDraftId;
  final NotesQuery _query = NotesQuery();
  final Set<String> _selected = <String>{};
  NoteItem? _editing;
  String _view = 'list'; // list / inbox / timeline / graph
  bool _selectionMode = false;
  bool _diaryOnly = false;
  int? _timelineFrom;
  int? _timelineTo;
  bool _menuOpen = false;
  String? _captureImage;
  String? _captureLink;

  NotesRepository get repo => NotesRepository.instance;
  QPalette get p => widget.ctx.p;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    repo.load();
    _search.addListener(() {
      if (mounted) setState(() => _query.keyword = _search.text.trim());
    });
    repo.saveError.addListener(_onSaveError);
    widget.ctx.setBackHandler?.call(_handleSystemBack);
    // 每 4 秒兜底自动保存一次，避免任何遗漏导致内容未落盘
    _autosaveTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      repo.flush();
    });
  }

  /// 手机导航栏返回键：优先关闭编辑器/选择模式/弹窗，再回到随手记首页。
  bool _handleSystemBack() {
    if (_editing != null) {
      _finishEditor();
      return true;
    }
    if (_menuOpen) {
      setState(() => _menuOpen = false);
      return true;
    }
    if (_selectionMode) {
      setState(() { _selectionMode = false; _selected.clear(); });
      return true;
    }
    if (_view != 'list' || _query.notebook != '全部') {
      setState(() {
        _view = 'list';
        _query.notebook = '全部';
        _selectionMode = false;
        _selected.clear();
      });
      return true;
    }
    return false; // 交给外层退出随手记工具
  }

  /// 退出随手记工具前先把编辑器内容与灵感草稿落盘。
  void _closeTool() {
    _saveCaptureQuiet();
    if (_editing != null) {
      _finishEditor();
    } else {
      repo.flush();
    }
    widget.ctx.close();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    repo.saveError.removeListener(_onSaveError);
    widget.ctx.setBackHandler?.call(null);
    _captureTimer?.cancel();
    _autosaveTimer?.cancel();
    repo.flush();
    _search.dispose();
    _capture.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      if (!repo.flush() && mounted) {
        widget.ctx.onToast('保存失败：${repo.lastError ?? '请检查存储空间'}');
      }
    }
  }

  void _onSaveError() {
    final err = repo.saveError.value;
    if (err != null && mounted) widget.ctx.onToast(err);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _toast(String msg) => widget.ctx.onToast(msg);

  // ---------------------------------------------------------------- 编辑入口

  void _openEditor(NoteItem? note, {String? wikiTitle}) {
    final target = note ?? repo.createNote(
          notebook: _query.notebook == '全部' ||
                  _query.notebook == '收藏' ||
                  _query.notebook == '归档'
              ? '随手记'
              : _query.notebook,
          title: wikiTitle ?? '',
        );
    setState(() {
      _editing = target;
      _menuOpen = false;
      _view = 'list';
    });
  }

  void _finishEditor() {
    final n = _editing;
    if (n == null) return;
    if (n.title.trim().isEmpty && n.body.trim().isEmpty &&
        n.blocks.every((b) => b.text.trim().isEmpty) &&
        n.attachments.isEmpty) {
      repo.moveToTrash([n.id]);
      _toast('内容为空，未保存');
    } else {
      final ok = repo.flush();
      _toast(ok ? '已保存' : '保存失败：${repo.lastError ?? '请检查存储空间'}');
    }
    setState(() {
      _editing = null;
      _menuOpen = false;
    });
  }

  void _onWikiTap(String title) {
    final found = repo.findByTitle(title);
    if (found != null) {
      final current = _editing;
      if (current != null) repo.flush();
      _openEditor(found);
      return;
    }
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: QPaperCard(
          p: p, stripe: p.accent.withOpacity(0.6),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
              child: Text('关联笔记「$title」尚未创建',
                  style: QType.subBold.copyWith(color: p.label2)),
            ),
            _sheetRow('plus', '以「$title」创建新笔记', () {
              Navigator.pop(context);
              _openEditor(null, wikiTitle: title);
            }),
            _sheetRow('search', '搜索相关笔记', () {
              Navigator.pop(context);
              setState(() {
                _editing = null;
                _view = 'list';
                _query.keyword = title;
                _search.text = title;
              });
            }),
          ]),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------- 顶栏与骨架

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      // 只在随手记编辑态虚化本页山水背景图，顶部标题、工具栏及所有 UI 一律保持清晰可点
      Positioned.fill(child: QGridBackground(p: p, blur: _editing != null ? 9 : 0)),
      SafeArea(
        top: true, bottom: false,
        child: _editing != null ? _editorView() : _homeView(),
      ),
      if (_editing == null) _fab(),
    ]);
  }

  Widget _topBar(String title, Widget right, {bool centerTitle = true}) {
    return Container(
      decoration: BoxDecoration(
        color: p.dark ? Colors.white.withOpacity(0.045) : Colors.white.withOpacity(0.58),
        border: Border(bottom: BorderSide(color: p.hairline, width: 0.8)),
      ),
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
      child: SizedBox(height: 44, child: Row(children: [
        QPressable(
          p: p, onTap: _editing != null ? _finishEditor : _closeTool,
          borderRadius: BorderRadius.circular(999),
          hint: _editing != null ? '保存并返回' : '返回工具',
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

  Widget _editorView() {
    final note = _editing!;
    return Stack(children: [
      Column(children: [
        _topBar('编辑随手记', _editorActions(), centerTitle: false),
        Expanded(child: NotesEditor(
          key: _editorKey,
          note: note,
          p: p,
          onToast: _toast,
          onWikiTap: _onWikiTap,
        )),
      ]),
      if (_menuOpen) Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() => _menuOpen = false),
          child: Stack(children: [
            Positioned(
              top: 50, right: 14,
              child: GestureDetector(
                onTap: () {},
                child: QPaperCard(
          p: p, stripe: p.accent.withOpacity(0.55),
          child: SizedBox(width: 184, child: Column(mainAxisSize: MainAxisSize.min, children: [
            _menuItem('star', '收藏 / 取消收藏', () {
              note.favorite = !note.favorite;
              repo.touch(note);
              _toast(note.favorite ? '已收藏' : '已取消收藏');
            }),
            _menuItem('checkCircle', note.pinned ? '取消置顶' : '置顶笔记', () {
              note.pinned = !note.pinned;
              repo.touch(note);
              _toast(note.pinned ? '已置顶' : '已取消置顶');
            }),
            _menuItem('calendar', note.diary ? '取消日记' : '标记为日记', () {
              note.diary = !note.diary;
              repo.touch(note);
              _toast(note.diary ? '已加入日记' : '已取消日记');
            }),
            _menuItem('paintbrush', '封面与图标', _pickCoverAndIcon),
            _menuItem('bullet', '标签与笔记本', _editNoteMeta),
            Divider(height: 0.8, thickness: 0.8, color: p.hairline),
            _menuItem('docOnDoc', '复制内容', () => _copyNote(note)),
            _menuItem('share', '导出 Markdown', () => _exportSingleMarkdown(note)),
            _menuItem('trash', '移入回收站', () {
              repo.moveToTrash([note.id]);
              setState(() => _editing = null);
              _toast('已移入回收站');
            }),
          ])),
                ),
              ),
            ),
          ]),
        ),
      ),
    ]);
  }

  Widget _editorActions() {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      QPressable(p: p, onTap: () => _editorKey.currentState?.undo(),
        borderRadius: BorderRadius.circular(999), hint: '撤销',
        child: QIcon('undo', size: 19, color: p.label2, strokeWidth: 1.9)),
      const SizedBox(width: 12),
      QPressable(p: p, onTap: () => _editorKey.currentState?.redo(),
        borderRadius: BorderRadius.circular(999), hint: '重做',
        child: QIcon('redo', size: 19, color: p.label2, strokeWidth: 1.9)),
      const SizedBox(width: 12),
      QPressable(p: p, onTap: () => _copyNote(_editing!),
        borderRadius: BorderRadius.circular(999), hint: '复制内容',
        child: QIcon('share', size: 19, color: p.accent, strokeWidth: 1.9)),
      const SizedBox(width: 12),
      QPressable(p: p, onTap: () => setState(() => _menuOpen = !_menuOpen),
        borderRadius: BorderRadius.circular(999), hint: '更多操作',
        child: QIcon('dots', size: 19, color: p.accent, strokeWidth: 2.4)),
    ]);
  }


  Widget _menuItem(String icon, String label, VoidCallback onTap) {
    return QPressable(
      p: p, onTap: () { setState(() => _menuOpen = false); onTap(); },
      child: SizedBox(height: 42, child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Row(children: [
          QIcon(icon, size: 16, color: label.contains('回收站') ? p.destructive : p.label2, strokeWidth: 1.9),
          const SizedBox(width: 10),
          Text(label, style: QType.sub.copyWith(
            color: label.contains('回收站') ? p.destructive : p.label, fontSize: 13.5)),
        ]),
      )),
    );
  }

  Widget _sheetRow(String icon, String label, VoidCallback onTap, {Color? color}) {
    return QPressable(
      p: p, onTap: onTap,
      child: SizedBox(height: 48, child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(children: [
          QIcon(icon, size: 17, color: color ?? p.accent, strokeWidth: 1.9),
          const SizedBox(width: 12),
          Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: QType.body.copyWith(color: color ?? p.label, fontSize: 15))),
        ]),
      )),
    );
  }

  Future<void> _copyNote(NoteItem note) async {
    final text = NotesRepository.exportMarkdown(note);
    if (text.trim().isEmpty) {
      _toast('还没有内容');
      return;
    }
    await Clipboard.setData(ClipboardData(text: text));
    _toast('已复制到剪贴板');
  }

  Future<void> _exportSingleMarkdown(NoteItem note) async {
    final name = '${(note.title.isEmpty ? note.displayTitle : note.title).replaceAll(RegExp(r'[\\/:*?"<>|]'), '_')}.md';
    final ok = await NotesMedia.exportText(NotesRepository.exportMarkdown(note), name);
    _toast(ok ? '已导出 Markdown' : '未选择导出位置');
  }

  // ---------------------------------------------------------------- 首页

  Widget _homeView() {
    final count = repo.notes.where((n) => !n.deleted && !n.archived).length;
    return LayoutBuilder(builder: (context, con) => Column(children: [
      _topBar('随手记', Row(mainAxisSize: MainAxisSize.min, children: [
        QPressable(p: p, borderRadius: BorderRadius.circular(999),
          onTap: _showMoreMenu,
          child: Padding(padding: const EdgeInsets.all(8),
            child: QIcon('dots', size: 18, color: p.accent, strokeWidth: 2.2))),
        Padding(
          padding: const EdgeInsets.only(right: 2),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 2, height: 14, color: p.accent),
            const SizedBox(width: 7),
            Text('$count 条', style: QType.subBold.copyWith(color: p.label2, fontSize: 12.5)),
          ]),
        ),
      ])),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: Column(children: [
          Row(children: [
            QPressable(
              p: p, borderRadius: BorderRadius.circular(999),
              onTap: _showNotebookFilter,
              child: Row(children: [
                QIcon('note', size: 19, color: p.accent, strokeWidth: 1.9),
                const SizedBox(width: 8),
                Text(_viewTitle,
                  style: QType.headline.copyWith(color: p.label, fontSize: 20)),
                const SizedBox(width: 6),
                QIcon('chevDown', size: 15, color: p.label3, strokeWidth: 2),
              ]),
            ),
            const Spacer(),
            if (_selectionMode)
              QPressable(p: p, borderRadius: BorderRadius.circular(999),
                onTap: () => setState(() { _selectionMode = false; _selected.clear(); }),
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: Text('完成', style: QType.subBold.copyWith(color: p.accent))))
            else
              QPressable(p: p, borderRadius: BorderRadius.circular(999),
                onTap: _showFilterSheet,
                child: Row(children: [
                  QIcon('split', size: 16, color: _query.isAdvanced ? p.accent : p.label3, strokeWidth: 1.9),
                  const SizedBox(width: 4),
                  Text('筛选', style: QType.sub.copyWith(
                      color: _query.isAdvanced ? p.accent : p.label3, fontSize: 13)),
                ])),
          ]),
          const SizedBox(height: 12),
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
              if (_search.text.isNotEmpty) ...[
                Text('${repo.query(_query).length} 条',
                  style: QType.subBold.copyWith(color: p.accent, fontSize: 11.5)),
                const SizedBox(width: 6),
                QPressable(p: p, borderRadius: BorderRadius.circular(999),
                  onTap: () => _search.clear(),
                  child: QIcon('xmarkCircle', size: 16, color: p.label3, strokeWidth: 2)),
              ] else
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Text('今日 $_todayCount 条',
                    style: QType.sub.copyWith(color: p.label3, fontSize: 11.5)),
                ),
            ]),
          ),
          const SizedBox(height: 8),
          SizedBox(height: 38, child: _quickNav()),
          const SizedBox(height: 6),
          QInkDivider(p),
        ]),
      ),
      if (con.maxHeight.isFinite)
        Expanded(child: _bodySwitcher())
      else
        SizedBox(height: 620, child: _bodySwitcher()),
    ]));
  }

  Widget _bodySwitcher() => AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        child: KeyedSubtree(key: ValueKey(_view), child: _viewBody()),
      );

  int get _todayCount {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day).millisecondsSinceEpoch;
    return repo.notes.where((n) => !n.deleted && !n.archived && n.at >= start).length;
  }

  String get _viewTitle {
    if (_view == 'inbox') return '灵感收集箱';
    if (_view == 'timeline') return '时间轴与日记';
    if (_view == 'graph') return '知识图谱';
    if (_query.notebook == '回收站') return '回收站';
    if (_query.notebook == '归档') return '已归档';
    if (_query.notebook == '收藏') return '收藏';
    if (_query.notebook == '全部') return '全部随手记';
    return repo.notebookName(_query.notebook);
  }

  Widget _quickNav() {
    final tabs = <List<String>>[
      ['list', '全部', 'note'],
      ['favorite', '收藏', 'star'],
      ['inbox', '灵感', 'bolt'],
      ['timeline', '时间轴', 'calendar'],
      ['graph', '图谱', 'graph'],
      ['archive', '归档', 'archive'],
      ['trash', '回收站', 'trash'],
    ];
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 2),
      itemCount: tabs.length,
      separatorBuilder: (_, __) => const SizedBox(width: 8),
      itemBuilder: (_, i) {
        final t = tabs[i];
        final selected = _isTabSelected(t[0]);
        return QPressable(
          p: p, borderRadius: BorderRadius.circular(6),
          onTap: () => _switchTab(t[0]),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 2),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                QIcon(t[2], size: 13.5,
                    color: selected ? p.accent : p.label3, strokeWidth: selected ? 2.2 : 1.8),
                const SizedBox(width: 5),
                Text(t[1], style: QType.subBold.copyWith(
                    color: selected ? p.accent : p.label2,
                    fontSize: 12.5, fontWeight: selected ? FontWeight.w700 : FontWeight.w400)),
                if (t[0] == 'inbox' && repo.inbox.isNotEmpty) ...[
                  const SizedBox(width: 5),
                  Text('${repo.inbox.length}', style: QType.subBold.copyWith(
                      color: selected ? p.accent : p.accentLine, fontSize: 11)),
                ],
              ]),
              const SizedBox(height: 4),
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: selected ? 22 : 0,
                height: 2,
                color: p.accent,
              ),
            ]),
          ),
        );
      },
    );
  }

  bool _isTabSelected(String key) {
    switch (key) {
      case 'list': return _view == 'list' && _query.notebook == '全部';
      case 'favorite': return _view == 'list' && _query.notebook == '收藏';
      case 'archive': return _view == 'list' && _query.notebook == '归档';
      case 'trash': return _view == 'list' && _query.notebook == '回收站';
      default: return _view == key;
    }
  }

  void _switchTab(String key) {
    if (_view == 'inbox' && key != 'inbox') _saveCaptureQuiet();
    setState(() {
      if (key == 'inbox' || key == 'timeline' || key == 'graph') {
        _view = key;
      } else {
        _view = 'list';
        _query.notebook = key == 'favorite'
            ? '收藏' : key == 'archive' ? '归档' : key == 'trash' ? '回收站' : '全部';
      }
      _selectionMode = false;
      _selected.clear();
    });
  }

  Widget _viewBody() {
    if (_view == 'inbox') return _inboxView();
    if (_view == 'timeline') return _timelineView();
    if (_view == 'graph') return _graphView();
    if (_query.notebook == '回收站') return _trashView();
    return _notesListView();
  }

  Widget _notesListView() {
    final items = repo.query(_query);
    if (items.isEmpty) {
      final emptyTitle = _query.keyword.isNotEmpty
          ? '没有找到相关随手记'
          : (_query.notebook == '收藏'
              ? '还没有收藏的随手记'
              : (_query.isAdvanced ? '没有符合筛选条件的随手记' : '还没有随手记'));
      final emptySub = _query.keyword.isNotEmpty
          ? '试试其他关键词，标题和内容都能搜'
          : '点右下角加号，记下忽然想到的事';
      return LayoutBuilder(builder: (context, con) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: con.maxHeight),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 48),
              child: QPaperCard(
                p: p, stripe: p.accentLine.withOpacity(0.6),
                child: EmptyState('note', emptyTitle, emptySub, p: p),
              ),
            ),
          ),
        ),
      ));
    }
    final entries = <_ListEntry>[];
    final groups = <String, List<NoteItem>>{};
    if (_query.sort == 'name') {
      final letter = items.isEmpty ? '' : items.first.displayTitle.substring(0, 1).toUpperCase();
      groups[letter] = items;
    } else {
      for (final n in items) {
        groups.putIfAbsent(_monthLabel(n.at), () => []).add(n);
      }
    }
    for (final e in groups.entries) {
      entries.add(_ListEntry.header(e.key));
      for (final n in e.value) {
        entries.add(_ListEntry.note(n));
      }
    }
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 130 + MediaQuery.of(context).padding.bottom),
      itemCount: entries.length,
      itemBuilder: (context, index) {
        final entry = entries[index];
        if (entry.header != null) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
            child: Row(children: [
              Container(width: 3, height: 14, color: p.accent),
              const SizedBox(width: 8),
              Text(entry.header!, style: QType.headline.copyWith(
                color: p.label, fontSize: 14, fontWeight: FontWeight.w700)),
              const SizedBox(width: 10),
              Expanded(child: Container(height: 0.6,
                color: p.dark ? Colors.white.withOpacity(0.12) : Colors.black.withOpacity(0.12))),
              const SizedBox(width: 10),
              Text('${groups[entry.header]?.length ?? 0} 条',
                  style: QType.sub.copyWith(color: p.label3, fontSize: 11.5)),
            ]),
          );
        }
        return _noteCard(entry.note!);
      },
    );
  }

  Widget _noteCard(NoteItem note) {
    final selected = _selected.contains(note.id);
    final cover = note.cover != null ? ofHex(note.cover, p.accent) : null;
    final stripe = note.pinned ? p.accent : (cover ?? p.accentLine.withOpacity(0.52));
    final chars = note.body.replaceAll(RegExp(r'\s+'), '').length;
    return QPaperCard(
      p: p,
      selected: selected,
      stripe: stripe,
      margin: const EdgeInsets.only(bottom: 12),
      child: QPressable(
        p: p, borderRadius: qPaperRadius(10),
        onTap: () => _selectionMode
            ? setState(() {
                if (!_selected.add(note.id)) _selected.remove(note.id);
              })
            : _openEditor(note),
        onLongPress: () => setState(() {
          _selectionMode = true;
          _selected.add(note.id);
        }),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 14, 11),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              if (_selectionMode)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Container(
                    width: 20, height: 20,
                    decoration: BoxDecoration(
                      color: selected ? p.accentFill : Colors.transparent,
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(color: selected ? p.accent : p.label3, width: 1.2),
                    ),
                    child: selected
                        ? Center(child: QIcon('checkmark', size: 12, color: p.accentOnFill, strokeWidth: 2.5))
                        : null,
                  ),
                ),
              if (cover != null) ...[
                Container(width: 14, height: 14,
                  decoration: BoxDecoration(color: cover, borderRadius: BorderRadius.circular(3)),
                  child: Center(child: note.icon != null
                      ? Text(note.icon!, style: const TextStyle(fontSize: 9))
                      : null)),
                const SizedBox(width: 7),
              ],
              Expanded(child: _highlight(
                note.title.trim().isEmpty
                    ? (note.body.trim().isEmpty ? '无标题随手记' : note.body.trim().split('\n').first)
                    : note.title.trim(),
                p, maxLines: 1,
                style: QType.headline.copyWith(
                  color: p.label, fontWeight: FontWeight.w700, fontSize: 16),
              )),
              if (note.pinned)
                Padding(padding: const EdgeInsets.only(left: 6),
                    child: QIcon('star', size: 14, color: p.accent, strokeWidth: 2.2)),
              if (note.favorite)
                Padding(padding: const EdgeInsets.only(left: 4),
                    child: QIcon('heart', size: 14, color: p.destructive, strokeWidth: 2.0)),
              if (note.diary)
                Padding(padding: const EdgeInsets.only(left: 4),
                    child: QIcon('calendar', size: 14, color: p.accent, strokeWidth: 2.0)),
            ]),
            const SizedBox(height: 6),
            _highlight(
              note.preview,
              p, maxLines: 2,
              style: QType.sub.copyWith(color: p.label2, height: 18.5 / 13),
            ),
            if (note.tags.isNotEmpty || note.attachments.isNotEmpty ||
                note.blocks.any((b) => b.type == 'image')) ...[
              const SizedBox(height: 10),
              Wrap(spacing: 6, runSpacing: 4, children: [
                for (final t in note.tags.take(4)) _tagChip(t),
                if (note.blocks.any((b) => b.type == 'image'))
                  QIcon('image', size: 13, color: p.label3, strokeWidth: 1.8),
                if (note.attachments.isNotEmpty)
                  QIcon('attach', size: 13, color: p.label3, strokeWidth: 1.8),
              ]),
            ],
            const SizedBox(height: 10),
            QInkDivider(p),
            const SizedBox(height: 8),
            Row(children: [
              Flexible(child: Text('${_dateLabel(note.at)} · $chars 字'
                  '${_wikiCount(note) > 0 ? ' · ${_wikiCount(note)} 处关联' : ''}',
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: QType.sub.copyWith(color: p.label3, fontSize: 11))),
              const SizedBox(width: 8),
              Text(repo.notebookName(note.notebook),
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: QType.subBold.copyWith(color: p.accent, fontSize: 11.5)),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _tagChip(String name) {
    int color = 0xFFFF9F4A;
    for (final t in repo.tags) {
      if (t.name == name) {
        color = t.color;
        break;
      }
    }
    final c = Color(color);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: c.withOpacity(0.13), borderRadius: BorderRadius.circular(4)),
      child: Text('#$name', style: QType.subBold.copyWith(
        color: c, fontSize: 11, fontWeight: FontWeight.w600)),
    );
  }

  // ---------------------------------------------------------------- 灵感收集箱

  Widget _inboxView() {
    final items = repo.inbox;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
        child: QPaperCard(
          p: p, stripe: p.accent.withOpacity(0.72),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
              child: TextField(
                controller: _capture,
                maxLines: 4,
                minLines: 2,
                style: QType.body.copyWith(color: p.label),
                cursorColor: p.accent,
                onChanged: _onCaptureChanged,
                decoration: InputDecoration(
                  isDense: true, contentPadding: EdgeInsets.zero,
                  border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none,
                  hintText: '随手记下灵感，无需标题和分类，自动保存…',
                  hintStyle: QType.sub.copyWith(color: p.label3, fontSize: 15),
                ),
              ),
            ),
            if (_captureImage != null || _captureLink != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 6),
                child: Wrap(spacing: 8, children: [
                  if (_captureImage != null) _chip('图片已附加', 'image', () => setState(() => _captureImage = null)),
                  if (_captureLink != null) _chip('链接已附加', 'link', () => setState(() => _captureLink = null)),
                ]),
              ),
            QInkDivider(p, indent: 10),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
              child: Row(children: [
                _toolBtn('image', '添加图片', () async {
                  final picked = await NotesMedia.pickImage();
                  if (picked != null) {
                    setState(() => _captureImage = picked['path'] as String?);
                    _saveCapture();
                  }
                }),
                _toolBtn('link', '添加链接', () async {
                  final c = TextEditingController();
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      backgroundColor: p.dark ? const Color(0xFF242426) : Colors.white,
                      title: Text('添加链接', style: QType.headline.copyWith(color: p.label)),
                      content: TextField(controller: c, autofocus: true,
                          style: QType.body.copyWith(color: p.label),
                          decoration: InputDecoration(hintText: 'https://')),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(ctx, false),
                            child: Text('取消', style: QType.sub.copyWith(color: p.label2))),
                        TextButton(onPressed: () => Navigator.pop(ctx, true),
                            child: Text('添加', style: QType.sub.copyWith(color: p.accent))),
                      ],
                    ),
                  );
                  if (ok == true && c.text.trim().isNotEmpty) {
                    setState(() => _captureLink = c.text.trim());
                    _saveCapture();
                  }
                }),
                const Spacer(),
                QPressable(
                  p: p, borderRadius: BorderRadius.circular(999),
                  onTap: _saveCapture,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(color: p.accentFill, borderRadius: BorderRadius.circular(999)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      QIcon('plus', size: 14, color: p.accentOnFill, strokeWidth: 2.2),
                      const SizedBox(width: 5),
                      Text('收集', style: QType.subBold.copyWith(color: p.accentOnFill)),
                    ]),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ),
      Expanded(child: items.isEmpty
          ? Center(child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
              child: QPaperCard(
                p: p, stripe: p.accentLine.withOpacity(0.6),
                child: EmptyState('bolt', '灵感箱还是空的',
                    '想到什么就随手记下，之后再整理成正式笔记', p: p))))
          : ListView.builder(
              padding: EdgeInsets.fromLTRB(16, 4, 16, 120 + MediaQuery.of(context).padding.bottom),
              itemCount: items.length,
              itemBuilder: (_, i) => _captureCard(items[i]),
            )),
    ]);
  }

  /// 输入时防抖自动保存草稿，避免每敲一个字就生成新条目。
  void _onCaptureChanged(String _) {
    _captureTimer?.cancel();
    if (_capture.text.trim().isEmpty) return;
    _captureTimer = Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      _saveCaptureQuiet();
      _refresh();
    });
  }

  void _saveCaptureQuiet() {
    final text = _capture.text.trim();
    if (text.isEmpty && _captureImage == null && _captureLink == null) return;
    QuickCapture? draft;
    if (_captureDraftId != null) {
      for (final q in repo.inbox) {
        if (q.id == _captureDraftId) {
          draft = q;
          break;
        }
      }
    }
    if (draft != null) {
      draft.text = text;
      draft.imagePath = _captureImage;
      draft.link = _captureLink;
      draft.at = DateTime.now().millisecondsSinceEpoch;
      repo.markChanged();
    } else {
      final q = repo.addCapture(text: text, imagePath: _captureImage, link: _captureLink);
      _captureDraftId = q.id;
    }
  }

  void _saveCapture() {
    _captureTimer?.cancel();
    final text = _capture.text.trim();
    if (text.isEmpty && _captureImage == null && _captureLink == null) {
      _toast('还没有内容');
      return;
    }
    _saveCaptureQuiet();
    _captureDraftId = null;
    _capture.clear();
    setState(() {
      _captureImage = null;
      _captureLink = null;
    });
    _toast('已保存到灵感箱');
  }

  Widget _captureCard(QuickCapture q) {
    return QPaperCard(
      p: p,
      stripe: q.link != null && q.link!.isNotEmpty ? p.accent : p.accentLine.withOpacity(0.55),
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (q.text.trim().isNotEmpty)
            _highlight(q.text.trim(), p, maxLines: 6,
              style: QType.body.copyWith(color: p.label, fontSize: 15, height: 22 / 15)),
          if (q.imagePath != null && q.imagePath!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: GestureDetector(
                onTap: () => showNoteImageViewer(context, q.imagePath!, '', p),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.file(
                    // ignore: avoid_slow_async_io
                    _fileOf(q.imagePath!),
                    cacheWidth: 720,
                    height: 110,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox(),
                  ),
                ),
              ),
            ),
          if (q.link != null && q.link!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(children: [
                QIcon('link', size: 14, color: p.accent, strokeWidth: 1.9),
                const SizedBox(width: 6),
                Expanded(child: Text(q.link!, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: QType.sub.copyWith(color: p.accent))),
              ]),
            ),
          const SizedBox(height: 8),
          QInkDivider(p),
          const SizedBox(height: 8),
          Row(children: [
            Flexible(child: Text(_dateLabel(q.at), maxLines: 1, overflow: TextOverflow.ellipsis,
              style: QType.sub.copyWith(color: p.label3, fontSize: 11.5))),
            const Spacer(),
            QPressable(p: p, borderRadius: BorderRadius.circular(8), hint: '整理成笔记',
              onTap: () {
                final note = repo.promoteCapture(q);
                setState(() {});
                _openEditor(note);
                _toast('已整理成正式笔记');
              },
              child: Padding(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  QIcon('docOnDoc', size: 14, color: p.accent, strokeWidth: 1.9),
                  const SizedBox(width: 5),
                  Text('整理成笔记', style: QType.sub.copyWith(color: p.accent, fontSize: 12)),
                ]))),
            QPressable(p: p, borderRadius: BorderRadius.circular(8), hint: '删除灵感',
              onTap: () { repo.removeCapture(q.id); _refresh(); },
              child: Padding(padding: const EdgeInsets.all(6),
                child: QIcon('trash', size: 14, color: p.label3, strokeWidth: 1.9))),
          ]),
        ]),
      ),
    );
  }

  File _fileOf(String path) => File(path);

  Widget _chip(String label, String icon, VoidCallback onRemove) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: p.accentWash, borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        QIcon(icon, size: 12, color: p.accent, strokeWidth: 1.9),
        const SizedBox(width: 4),
        Text(label, style: QType.sub.copyWith(color: p.accent, fontSize: 11.5)),
        const SizedBox(width: 4),
        GestureDetector(onTap: onRemove,
          child: QIcon('xmark', size: 11, color: p.accent, strokeWidth: 2)),
      ]),
    );
  }

  // ---------------------------------------------------------------- 时间轴与日记

  Widget _timelineView() {
    final groups = repo.timeline(
      from: _timelineFrom,
      to: _timelineTo,
      diaryOnly: _diaryOnly,
    );
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Row(children: [
          QPressable(p: p, borderRadius: BorderRadius.circular(999), hint: '仅看日记',
            onTap: () => setState(() => _diaryOnly = !_diaryOnly),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              decoration: BoxDecoration(
                color: _diaryOnly ? p.accentFill : p.field,
                borderRadius: BorderRadius.circular(999)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                QIcon('calendar', size: 13,
                    color: _diaryOnly ? p.accentOnFill : p.label2, strokeWidth: 1.9),
                const SizedBox(width: 5),
                Text('仅看日记', style: QType.subBold.copyWith(
                    color: _diaryOnly ? p.accentOnFill : p.label2, fontSize: 12,
                    fontWeight: _diaryOnly ? FontWeight.w700 : FontWeight.w400)),
              ]),
            ),
          ),
          const SizedBox(width: 8),
          QPressable(p: p, borderRadius: BorderRadius.circular(999),
            onTap: _pickDateRange,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
              decoration: BoxDecoration(color: p.field, borderRadius: BorderRadius.circular(999)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                QIcon('date', size: 13,
                    color: _timelineFrom != null || _timelineTo != null ? p.accent : p.label2, strokeWidth: 1.9),
                const SizedBox(width: 5),
                Text(_timelineFrom == null ? '日期范围' : '已设范围',
                    style: QType.sub.copyWith(
                        color: _timelineFrom != null ? p.accent : p.label2, fontSize: 12)),
              ]),
            ),
          ),
          const Spacer(),
          QPressable(p: p, borderRadius: BorderRadius.circular(999),
            onTap: () {
              final note = repo.createNote(diary: true, title: _todayLabel());
              _openEditor(note);
              _toast('已创建今日日记');
            },
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                QIcon('pencil', size: 14, color: p.accent, strokeWidth: 1.9),
                const SizedBox(width: 4),
                Text('写日记', style: QType.sub.copyWith(color: p.accent, fontSize: 12.5)),
              ]))),
        ]),
      ),
      Expanded(child: groups.isEmpty
          ? Center(child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
              child: QPaperCard(
                p: p, stripe: p.accentLine.withOpacity(0.6),
                child: EmptyState('calendar', '这段时间还没有记录',
                    '可以点「写日记」留下今天的一笔', p: p))))
          : ListView.builder(
              padding: EdgeInsets.fromLTRB(16, 8, 16, 120 + MediaQuery.of(context).padding.bottom),
              itemCount: groups.length,
              itemBuilder: (_, i) {
                final day = groups.keys.elementAt(i);
                final items = groups[day]!;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(6, 4, 6, 8),
                      child: Row(children: [
                        Container(width: 8, height: 8,
                          decoration: BoxDecoration(color: p.accent, shape: BoxShape.circle)),
                        const SizedBox(width: 8),
                        Text(day, style: QType.subBold.copyWith(color: p.label)),
                        const SizedBox(width: 8),
                        Text('${items.length} 条', style: QType.sub.copyWith(color: p.label3, fontSize: 11.5)),
                      ]),
                    ),
                    for (final n in items) _noteCard(n),
                  ]),
                );
              },
            )),
    ]);
  }

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final from = await showDatePicker(
      context: context,
      initialDate: _timelineFrom != null
          ? DateTime.fromMillisecondsSinceEpoch(_timelineFrom!) : now,
      firstDate: DateTime(now.year - 5),
      lastDate: now.add(const Duration(days: 1)),
    );
    if (from == null) return;
    final to = await showDatePicker(
      context: context,
      initialDate: _timelineTo != null
          ? DateTime.fromMillisecondsSinceEpoch(_timelineTo!) : now,
      firstDate: from,
      lastDate: now.add(const Duration(days: 1)),
    );
    if (!mounted) return;
    setState(() {
      _timelineFrom = from.millisecondsSinceEpoch;
      _timelineTo = (to ?? DateTime(from.year, from.month, from.day, 23, 59, 59))
          .add(const Duration(days: 1))
          .millisecondsSinceEpoch - 1;
    });
  }

  // ---------------------------------------------------------------- 知识图谱

  Widget _graphView() {
    final nodes = repo.graphNodes();
    final edges = repo.graphEdges();
    if (nodes.length < 2 && edges.isEmpty) {
      return Center(child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        child: QPaperCard(
          p: p, stripe: p.accentLine.withOpacity(0.6),
          child: EmptyState('graph', '还没有知识关联',
              '在笔记中写下 [[笔记名称]]，就能建立双向链接与图谱', p: p)),
      ));
    }
    return ListView(
      padding: EdgeInsets.fromLTRB(16, 8, 16, 120 + MediaQuery.of(context).padding.bottom),
      children: [
        QPaperCard(
          p: p, stripe: p.accent.withOpacity(0.65),
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
              child: Row(children: [
                Text('关系图谱', style: QType.subBold.copyWith(color: p.label, fontSize: 13.5)),
                const Spacer(),
                Text('${nodes.length} 节点 · ${edges.length} 关联',
                    style: QType.sub.copyWith(color: p.label3, fontSize: 11.5)),
              ]),
            ),
            SizedBox(
              height: 248,
              child: GraphCanvas(
                nodes: nodes,
                edges: edges,
                p: p,
                onNodeTap: (label, exists) {
                  if (exists) {
                    final n = repo.findByTitle(label);
                    if (n != null) _openEditor(n);
                  } else {
                    _openEditor(null, wikiTitle: label);
                  }
                },
              ),
            ),
            QInkDivider(p, indent: 10),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 7, 14, 9),
              child: Row(children: [
                Text('实签已建 · 淡签待建', style: QType.sub.copyWith(color: p.label3, fontSize: 11)),
                const Spacer(),
                Text('长按节点看全名', style: QType.sub.copyWith(color: p.label3, fontSize: 11)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 14),
        Padding(padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
          child: Text('关联节点（${nodes.length}）', style: QType.subBold.copyWith(color: p.label2))),
        for (final n in nodes) ...[
          QPaperCard(
            p: p,
            stripe: n.exists ? p.accent.withOpacity(0.5) : null,
            margin: const EdgeInsets.only(bottom: 8),
            child: QPressable(
              p: p, borderRadius: BorderRadius.circular(10),
              onTap: () {
                if (n.exists) {
                  final item = repo.findByTitle(n.label);
                  if (item != null) _openEditor(item);
                } else {
                  _openEditor(null, wikiTitle: n.label);
                }
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(children: [
                  Container(width: 28, height: 28,
                    decoration: BoxDecoration(
                      color: n.exists ? p.accentWash : p.field,
                      borderRadius: BorderRadius.circular(8)),
                    child: Center(child: QIcon(
                      n.exists ? 'note' : 'plus', size: 15,
                      color: n.exists ? p.accent : p.label2, strokeWidth: 1.9))),
                  const SizedBox(width: 11),
                  Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(n.label, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: QType.body.copyWith(color: p.label, fontSize: 14.5)),
                    const SizedBox(height: 2),
                    Text(n.exists ? '${n.degree} 条关联' : '引用但尚未创建 · 点击新建',
                        style: QType.sub.copyWith(
                            color: n.exists ? p.label3 : p.accent, fontSize: 11.5)),
                  ])),
                  QIcon('chevRight', size: 15, color: p.chevron, strokeWidth: 2.2),
                ]),
              ),
            ),
          ),
        ],
      ],
    );
  }

  // ---------------------------------------------------------------- 回收站

  Widget _trashView() {
    final items = repo.notes.where((n) => n.deleted).toList()
      ..sort((a, b) => b.at.compareTo(a.at));
    if (items.isEmpty) {
      return Center(child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        child: QPaperCard(
          p: p, stripe: p.destructive.withOpacity(0.45),
          child: EmptyState('trash', '回收站是空的',
              '删除的随手记会先放在这里，可随时恢复', p: p)),
      ));
    }
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        child: Row(children: [
          Text('${items.length} 条已删除', style: QType.sub.copyWith(color: p.label2)),
          const Spacer(),
          QPressable(p: p, borderRadius: BorderRadius.circular(999),
            onTap: () => _confirmPurge(items.map((e) => e.id).toList()),
            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Text('清空回收站', style: QType.sub.copyWith(color: p.destructive)))),
        ]),
      ),
      Expanded(child: ListView.builder(
        padding: EdgeInsets.fromLTRB(16, 4, 16, 120 + MediaQuery.of(context).padding.bottom),
        itemCount: items.length,
        itemBuilder: (_, i) {
          final n = items[i];
          return QPaperCard(
            p: p, stripe: p.destructive.withOpacity(0.45),
            margin: const EdgeInsets.only(bottom: 10),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(n.displayTitle, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: QType.headline.copyWith(color: p.label)),
                const SizedBox(height: 4),
                Text(n.preview, maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: QType.sub.copyWith(color: p.label2)),
                const SizedBox(height: 8),
                Row(children: [
                  Text(_dateLabel(n.at), style: QType.sub.copyWith(color: p.label3, fontSize: 11.5)),
                  const Spacer(),
                  QPressable(p: p, borderRadius: BorderRadius.circular(8),
                    onTap: () { repo.restore([n.id]); _refresh(); _toast('已恢复'); },
                    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      child: Text('恢复', style: QType.sub.copyWith(color: p.accent)))),
                  QPressable(p: p, borderRadius: BorderRadius.circular(8),
                    onTap: () => _confirmPurge([n.id]),
                    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      child: Text('彻底删除', style: QType.sub.copyWith(color: p.destructive)))),
                ]),
              ]),
            ),
          );
        },
      )),
    ]);
  }

  // ---------------------------------------------------------------- 悬浮入口与批量操作

  Widget _fab() {
    final bottom = 26 + MediaQuery.of(context).padding.bottom;
    return Positioned(
      right: 22, bottom: bottom,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
        if (_selectionMode) ...[
          QPressable(
            p: p, borderRadius: BorderRadius.circular(999), hint: '批量操作',
            onTap: _showBatchSheet,
            child: Container(
              width: 46, height: 46,
              decoration: BoxDecoration(color: p.field, borderRadius: BorderRadius.circular(999)),
              child: Center(child: QIcon('checkList', size: 20, color: p.accent, strokeWidth: 1.9)),
            ),
          ),
          const SizedBox(height: 12),
        ] else ...[
          QPressable(
            p: p, borderRadius: BorderRadius.circular(999),
            onTap: () => _switchTab('inbox'),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
              decoration: BoxDecoration(
                color: p.dark ? const Color(0xFF2A2A2D) : Colors.white,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: p.hairline, width: 0.6),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                QIcon('bolt', size: 15, color: p.accent, strokeWidth: 1.9),
                const SizedBox(width: 5),
                Text('灵感', style: QType.sub.copyWith(color: p.label, fontSize: 12.5)),
              ]),
            ),
          ),
          const SizedBox(height: 12),
        ],
        QPressable(
          p: p, borderRadius: BorderRadius.circular(999), hint: '新建笔记',
          onTap: () => _openEditor(null),
          child: Container(
            width: 58, height: 58,
            decoration: BoxDecoration(
              color: p.accentFill,
              borderRadius: BorderRadius.circular(999),
              boxShadow: [BoxShadow(color: p.glassEdge, blurRadius: 14, offset: const Offset(0, 5))],
            ),
            child: Center(child: Tooltip(message: '新建笔记',
              child: QIcon('plus', size: 26, color: p.accentOnFill, strokeWidth: 2.2))),
          ),
        ),
      ]),
    );
  }

  Widget _toolBtn(String icon, String label, VoidCallback onTap) {
    return QPressable(
      p: p, borderRadius: qPaperRadius(9), onTap: onTap, hint: label,
      child: Container(width: 34, height: 34,
        child: Center(child: Tooltip(message: label,
          triggerMode: TooltipTriggerMode.manual,
          child: QIcon(icon, size: 17, color: p.label2, strokeWidth: 1.9)))),
    );
  }

  // ---------------------------------------------------------------- 弹层与面板

  void _showNotebookFilter() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: QPaperCard(
          p: p, stripe: p.accent.withOpacity(0.6),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
              child: Text('选择笔记本', style: QType.subBold.copyWith(color: p.label2)),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 320),
              child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
                for (final name in ['全部', '收藏', '归档']) ...[
                  QPressable(
                    p: p, onTap: () {
                      setState(() { _view = 'list'; _query.notebook = name; });
                      Navigator.pop(context);
                    },
                    child: SizedBox(height: 48, child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: Row(children: [
                        QIcon(name == '收藏' ? 'star' : name == '归档' ? 'archive' : 'book',
                            size: 18, color: p.accent, strokeWidth: 1.9),
                        const SizedBox(width: 12),
                        Expanded(child: Text(name == '全部' ? '全部随手记' : name,
                            style: QType.body.copyWith(color: p.label))),
                        if (_query.notebook == name && _view == 'list')
                          QIcon('checkmark', size: 17, color: p.accent, strokeWidth: 2.2),
                      ]),
                    )),
                  ),
                ],
                Divider(height: 0.8, thickness: 0.8, color: p.hairline),
                for (final nb in repo.notebooks) ...[
                  QPressable(
                    p: p, onTap: () {
                      setState(() { _view = 'list'; _query.notebook = nb.id; });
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
                        if (_query.notebook == nb.id && _view == 'list')
                          QIcon('checkmark', size: 17, color: p.accent, strokeWidth: 2.2),
                      ]),
                    )),
                  ),
                ],
              ])),
            ),
            Divider(height: 0.8, thickness: 0.8, color: p.hairline),
            _sheetRow('plus', '新建笔记本 / 子分类', _newNotebookSheet),
          ]),
        ),
      ),
    );
  }

  void _newNotebookSheet({String? parentId}) {
    final name = TextEditingController();
    String parent = parentId ?? '';
    final colors = ['#FF9F4A', '#0A84FF', '#30D158', '#BF5AF2', '#FF6488', '#40C8E0'];
    String color = colors.first;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => StatefulBuilder(builder: (ctx, setS) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: QPaperCard(
          p: p, stripe: p.accent.withOpacity(0.6),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
              child: Text(parent.isEmpty ? '新建笔记本' : '新建子分类',
                  style: QType.subBold.copyWith(color: p.label2)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: name, autofocus: true,
                style: QType.body.copyWith(color: p.label),
                cursorColor: p.accent,
                decoration: InputDecoration(
                  filled: true, fillColor: p.field,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                  hintText: '输入名称', hintStyle: QType.sub.copyWith(color: p.label3)),
              ),
            ),
            if (parent.isEmpty && repo.notebooks.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                child: DropdownButtonFormField<String>(
                  value: parent.isEmpty ? null : parent,
                  decoration: InputDecoration(
                    filled: true, fillColor: p.field,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                    hintText: '作为子分类（可选）',
                    hintStyle: QType.sub.copyWith(color: p.label3)),
                  dropdownColor: p.dark ? const Color(0xFF242426) : Colors.white,
                  items: [
                    for (final nb in repo.notebooks)
                      DropdownMenuItem(value: nb.id,
                          child: Text(repo.notebookPath(nb.id),
                              style: QType.sub.copyWith(color: p.label))),
                  ],
                  onChanged: (v) => setS(() => parent = v ?? ''),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Row(children: [
                for (final c in colors) ...[
                  QPressable(p: p, borderRadius: BorderRadius.circular(999),
                    onTap: () => setS(() => color = c),
                    child: Container(
                      width: 30, height: 30, margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(
                        color: ofHex(c, p.accent), shape: BoxShape.circle,
                        border: color == c ? Border.all(color: p.label, width: 2) : null),
                    )),
                ],
              ]),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(onPressed: () => Navigator.pop(ctx),
                  child: Text('取消', style: QType.sub.copyWith(color: p.label2))),
              TextButton(
                onPressed: () {
                  final n = name.text.trim();
                  if (n.isEmpty) return;
                  final created = repo.upsertNotebook('', n, parentId: parent, color: color);
                  setState(() { _view = 'list'; _query.notebook = created.id; });
                  Navigator.pop(ctx);
                  _toast('已创建「$n」');
                },
                child: Text('创建', style: QType.subBold.copyWith(color: p.accent))),
            ]),
          ]),
        ),
      )),
    );
  }

  void _showFilterSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => StatefulBuilder(builder: (ctx, setS) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: QPaperCard(
          p: p, stripe: p.accent.withOpacity(0.6),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
              child: Text('筛选与排序', style: QType.subBold.copyWith(color: p.label2)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
              child: Row(children: [
                Text('排序', style: QType.sub.copyWith(color: p.label2)),
                const SizedBox(width: 12),
                for (final s in [['modified', '修改时间'], ['created', '创建时间'], ['name', '名称']])
                  QPressable(p: p, borderRadius: BorderRadius.circular(999),
                    onTap: () => setS(() => _query.sort = s[0]),
                    child: Container(
                      margin: const EdgeInsets.only(right: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: _query.sort == s[0] ? p.accentFill : p.field,
                        borderRadius: BorderRadius.circular(999)),
                      child: Text(s[1], style: QType.sub.copyWith(
                          color: _query.sort == s[0] ? p.accentOnFill : p.label2, fontSize: 12)),
                    )),
              ]),
            ),
            if (repo.tags.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 6),
                child: Text('标签（可多选）', style: QType.sub.copyWith(color: p.label2)),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(spacing: 8, runSpacing: 6, children: [
                  for (final t in repo.tags)
                    QPressable(p: p, borderRadius: BorderRadius.circular(999),
                      onTap: () => setS(() {
                        if (!_query.tags.add(t.name)) _query.tags.remove(t.name);
                      }),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                        decoration: BoxDecoration(
                          color: _query.tags.contains(t.name)
                              ? Color(t.color).withOpacity(0.25) : p.field,
                          borderRadius: BorderRadius.circular(999),
                          border: _query.tags.contains(t.name)
                              ? Border.all(color: Color(t.color), width: 1.2) : null,
                        ),
                        child: Text('#${t.name}', style: QType.sub.copyWith(
                            color: _query.tags.contains(t.name) ? Color(t.color) : p.label2,
                            fontSize: 12)),
                      )),
                ]),
              ),
            ],
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 6),
              child: Text('内容类型', style: QType.sub.copyWith(color: p.label2)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(spacing: 8, runSpacing: 6, children: [
                for (final ct in [
                  ['image', '图片'], ['file', '附件'], ['link', '链接'],
                  ['todo', '待办'], ['code', '代码'], ['table', '表格'], ['math', '公式'],
                ])
                  QPressable(p: p, borderRadius: BorderRadius.circular(999),
                    onTap: () => setS(() {
                      if (!_query.contentTypes.add(ct[0])) _query.contentTypes.remove(ct[0]);
                    }),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: _query.contentTypes.contains(ct[0]) ? p.accentFill : p.field,
                        borderRadius: BorderRadius.circular(999)),
                      child: Text(ct[1], style: QType.sub.copyWith(
                          color: _query.contentTypes.contains(ct[0]) ? p.accentOnFill : p.label2,
                          fontSize: 12)),
                    )),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 6),
              child: Text('时间范围', style: QType.sub.copyWith(color: p.label2)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(spacing: 8, children: [
                for (final r in [
                  ['全部', null], ['今天', 1], ['近 7 天', 7], ['近 30 天', 30],
                ])
                  QPressable(p: p, borderRadius: BorderRadius.circular(999),
                    onTap: () => setS(() {
                      final days = r[1] as int?;
                      _query.from = days == null
                          ? null : DateTime.now().subtract(Duration(days: days)).millisecondsSinceEpoch;
                      _query.to = null;
                    }),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: (_query.from == null && r[1] == null) ? p.accentFill : p.field,
                        borderRadius: BorderRadius.circular(999)),
                      child: Text('${r[0]}', style: QType.sub.copyWith(
                          color: p.label2, fontSize: 12)),
                    )),
              ]),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(
                onPressed: () {
                  setS(() {
                    _query.tags.clear();
                    _query.contentTypes.clear();
                    _query.from = null;
                    _query.to = null;
                    _query.sort = 'modified';
                  });
                  _refresh();
                },
                child: Text('重置', style: QType.sub.copyWith(color: p.label2))),
              TextButton(
                onPressed: () { Navigator.pop(ctx); _refresh(); },
                child: Text('应用', style: QType.subBold.copyWith(color: p.accent))),
            ]),
          ]),
        ),
      )),
    );
  }

  void _showMoreMenu() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: QPaperCard(
          p: p, stripe: p.accent.withOpacity(0.6),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
              child: Text('笔记管理', style: QType.subBold.copyWith(color: p.label2)),
            ),
            _sheetRow('plus', '新建笔记本 / 子分类', () { Navigator.pop(context); _newNotebookSheet(); }),
            _sheetRow('bullet', '管理标签与颜色', () { Navigator.pop(context); _manageTagsSheet(); }),
            Divider(height: 0.8, thickness: 0.8, color: p.hairline),
            _sheetRow('share', '导出全部（JSON）', () { Navigator.pop(context); _exportJson(); }),
            _sheetRow('docText', '导出全部（Markdown）', () { Navigator.pop(context); _exportAllMarkdown(); }),
            _sheetRow('docOnDoc', '导入 Markdown / JSON', () { Navigator.pop(context); _importFile(); }),
            Divider(height: 0.8, thickness: 0.8, color: p.hairline),
            QPressable(p: p, onTap: () {
              final ok = repo.flush();
              Navigator.pop(context);
              _toast(ok ? '已保存到本机' : '保存失败：${repo.lastError ?? '请检查存储空间'}');
            }, child: SizedBox(height: 46, child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                QIcon('checkCircle', size: 17, color: p.success, strokeWidth: 1.9),
                const SizedBox(width: 12),
                Text('立即保存', style: QType.body.copyWith(color: p.success, fontSize: 15)),
              ]),
            ))),
          ]),
        ),
      ),
    );
  }

  void _manageTagsSheet() {
    final input = TextEditingController();
    const palette = [0xFFFF9F4A, 0xFF0A84FF, 0xFF30D158, 0xFFBF5AF2, 0xFFFF6488, 0xFF40C8E0];
    int color = palette.first;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => StatefulBuilder(builder: (ctx, setS) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: QPaperCard(
          p: p, stripe: p.accent.withOpacity(0.6),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
              child: Text('标签与自定义颜色', style: QType.subBold.copyWith(color: p.label2)),
            ),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                Expanded(child: TextField(
                  controller: input, style: QType.body.copyWith(color: p.label),
                  cursorColor: p.accent,
                  decoration: InputDecoration(
                    filled: true, fillColor: p.field,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                    hintText: '新标签名称', hintStyle: QType.sub.copyWith(color: p.label3)),
                )),
                const SizedBox(width: 8),
                for (final c in palette.take(4))
                  QPressable(p: p, borderRadius: BorderRadius.circular(999),
                    onTap: () => setS(() => color = c),
                    child: Container(width: 26, height: 26, margin: const EdgeInsets.only(right: 5),
                      decoration: BoxDecoration(
                        color: Color(c), shape: BoxShape.circle,
                        border: color == c ? Border.all(color: p.label, width: 1.8) : null))),
                QPressable(p: p, borderRadius: BorderRadius.circular(999), hint: '新建标签',
                  onTap: () {
                    final n = input.text.trim();
                    if (n.isNotEmpty) {
                      repo.upsertTag(n, color);
                      input.clear();
                      setS(() {});
                      _refresh();
                    }
                  },
                  child: Padding(padding: const EdgeInsets.all(7),
                    child: QIcon('plus', size: 18, color: p.accent, strokeWidth: 2.2))),
              ]),
            ),
            const SizedBox(height: 8),
            ConstrainedBox(constraints: const BoxConstraints(maxHeight: 240),
              child: SingleChildScrollView(child: Column(
              mainAxisSize: MainAxisSize.min, children: [
                for (final t in repo.tags)
                  QPressable(p: p, onTap: () {
                    final idx = palette.indexOf(t.color);
                    repo.setTagColor(t.name, palette[(idx + 1) % palette.length]);
                    setS(() {});
                  }, child: SizedBox(height: 42, child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: Row(children: [
                      Container(width: 10, height: 10,
                          decoration: BoxDecoration(color: Color(t.color), shape: BoxShape.circle)),
                      const SizedBox(width: 12),
                      Expanded(child: Text('#${t.name}（点击换色）',
                          style: QType.body.copyWith(color: p.label, fontSize: 14.5))),
                      QPressable(p: p, borderRadius: BorderRadius.circular(8), hint: '删除标签',
                        onTap: () { repo.removeTag(t.name); setS(() {}); _refresh(); },
                        child: Padding(padding: const EdgeInsets.all(6),
                          child: QIcon('trash', size: 14, color: p.destructive, strokeWidth: 1.9))),
                    ]),
                  ))),
              ],
            ))),
          ]),
        ),
      )),
    );
  }

  void _showBatchSheet() {
    if (_selected.isEmpty) {
      setState(() => _selectionMode = false);
      return;
    }
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: QPaperCard(
          p: p, stripe: p.accent.withOpacity(0.6),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
              child: Text('已选择 ${_selected.length} 条', style: QType.subBold.copyWith(color: p.label2)),
            ),
            _sheetRow('book', '移动到笔记本', () { Navigator.pop(context); _batchMoveSheet(); }),
            _sheetRow('archive', '批量归档', () {
              repo.setFlags(_selected, archived: true);
              _endBatch('已归档');
            }),
            _sheetRow('star', '批量收藏', () {
              repo.setFlags(_selected, favorite: true);
              _endBatch('已收藏');
            }),
            _sheetRow('trash', '批量移入回收站', () {
              repo.moveToTrash(_selected);
              _endBatch('已移入回收站');
            }, color: p.destructive),
          ]),
        ),
      ),
    );
  }

  void _batchMoveSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: QPaperCard(
          p: p, stripe: p.accent.withOpacity(0.6),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
              child: Text('移动到', style: QType.subBold.copyWith(color: p.label2)),
            ),
            for (final nb in repo.notebooks)
              _sheetRow('book', repo.notebookPath(nb.id), () {
                repo.moveToNotebook(_selected, nb.id);
                _endBatch('已移动 ${_selected.length} 条');
              }),
          ]),
        ),
      ),
    );
  }

  void _endBatch(String msg) {
    setState(() { _selectionMode = false; _selected.clear(); });
    _toast(msg);
  }

  void _confirmPurge(List<String> ids) {
    showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: p.dark ? const Color(0xFF242426) : Colors.white,
        title: Text('彻底删除 ${ids.length} 条笔记？',
            style: QType.headline.copyWith(color: p.label)),
        content: Text('删除后无法恢复，建议先导出备份。',
            style: QType.body.copyWith(color: p.label2)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false),
              child: Text('取消', style: QType.sub.copyWith(color: p.label2))),
          TextButton(onPressed: () => Navigator.pop(ctx, true),
              child: Text('彻底删除', style: QType.subBold.copyWith(color: p.destructive))),
        ],
      ),
    ).then((ok) {
      if (ok == true) {
        repo.purge(ids);
        _refresh();
        _toast('已彻底删除');
      }
    });
  }

  Future<void> _pickCoverAndIcon() async {
    final note = _editing;
    if (note == null) return;
    const colors = ['#FF9F4A', '#0A84FF', '#30D158', '#BF5AF2', '#FF6488', '#40C8E0'];
    const icons = ['📝', '💡', '📌', '📚', '💼', '❤️', '✨', '🔖', '🎯', '🚀'];
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => StatefulBuilder(builder: (ctx, setS) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        child: QPaperCard(
          p: p, stripe: p.accent.withOpacity(0.6),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
              child: Text('自定义封面与图标', style: QType.subBold.copyWith(color: p.label2)),
            ),
            Padding(padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Wrap(spacing: 8, children: [
                for (final c in colors)
                  QPressable(p: p, borderRadius: BorderRadius.circular(999),
                    onTap: () => setS(() => note.cover = c),
                    child: Container(width: 32, height: 32, margin: const EdgeInsets.only(bottom: 6),
                      decoration: BoxDecoration(
                        color: ofHex(c, p.accent), shape: BoxShape.circle,
                        border: note.cover == c ? Border.all(color: p.label, width: 2) : null))),
              ])),
            Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Wrap(spacing: 6, children: [
                for (final e in icons)
                  QPressable(p: p, borderRadius: BorderRadius.circular(8),
                    onTap: () => setS(() => note.icon = e),
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: note.icon == e ? p.accentWash : Colors.transparent,
                        borderRadius: BorderRadius.circular(8)),
                      child: Text(e, style: const TextStyle(fontSize: 20)))),
              ])),
            Row(children: [
              const SizedBox(width: 12),
              QPressable(p: p, borderRadius: BorderRadius.circular(8),
                onTap: () async {
                  final picked = await NotesMedia.pickCover();
                  if (picked != null) {
                    setS(() => note.cover = picked['path'] as String?);
                  }
                },
                child: Padding(padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    QIcon('image', size: 16, color: p.accent, strokeWidth: 1.9),
                    const SizedBox(width: 6),
                    Text('选封面图片', style: QType.sub.copyWith(color: p.accent)),
                  ]))),
              const Spacer(),
              TextButton(onPressed: () {
                repo.touch(note);
                Navigator.pop(ctx);
                _refresh();
                _toast('已更新封面');
              }, child: Text('完成', style: QType.subBold.copyWith(color: p.accent))),
            ]),
          ]),
        ),
      )),
    );
  }

  void _editNoteMeta() {
    final note = _editing;
    if (note == null) return;
    final tags = TextEditingController(text: note.tags.join(' '));
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 24 + MediaQuery.of(context).viewInsets.bottom),
        child: QPaperCard(
          p: p, stripe: p.accent.withOpacity(0.6),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
              child: Text('标签与笔记本', style: QType.subBold.copyWith(color: p.label2)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: tags, style: QType.body.copyWith(color: p.label),
                cursorColor: p.accent,
                decoration: InputDecoration(
                  filled: true, fillColor: p.field,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                  hintText: '多个标签用空格分隔，例如：工作 灵感',
                  hintStyle: QType.sub.copyWith(color: p.label3, fontSize: 13)),
              ),
            ),
            if (repo.tags.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
                child: Wrap(spacing: 6, children: [
                  for (final t in repo.tags)
                    QPressable(p: p, borderRadius: BorderRadius.circular(999),
                      onTap: () {
                        final list = tags.text.split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
                        if (!list.contains(t.name)) list.add(t.name);
                        tags.text = list.join(' ');
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(color: p.field, borderRadius: BorderRadius.circular(999)),
                        child: Text('#${t.name}', style: QType.sub.copyWith(color: Color(t.color), fontSize: 11.5)),
                      )),
                ]),
              ),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(onPressed: () => Navigator.pop(context),
                  child: Text('取消', style: QType.sub.copyWith(color: p.label2))),
              TextButton(onPressed: () {
                note.tags = tags.text.split(RegExp(r'\s+')).map((s) => s.replaceFirst('#', ''))
                    .where((s) => s.isNotEmpty).toSet().toList();
                for (final t in note.tags) {
                  if (!repo.tags.any((e) => e.name == t)) repo.upsertTag(t, 0xFFFF9F4A);
                }
                repo.touch(note);
                Navigator.pop(context);
                _refresh();
                _toast('已更新标签');
              }, child: Text('保存', style: QType.subBold.copyWith(color: p.accent))),
            ]),
          ]),
        ),
      ),
    );
  }

  Future<void> _exportJson() async {
    final ok = await NotesMedia.exportText(repo.exportJson(), 'qinglight-notes.json');
    _toast(ok ? '已导出 JSON 备份' : '未选择导出位置');
  }

  Future<void> _exportAllMarkdown() async {
    final ok = await NotesMedia.exportText(repo.exportAllMarkdown(), 'qinglight-notes.md');
    _toast(ok ? '已导出 Markdown' : '未选择导出位置');
  }

  Future<void> _importFile() async {
    final picked = await NotesMedia.readText();
    if (picked == null) {
      _toast('未选择文件');
      return;
    }
    final text = '${picked['text'] ?? ''}';
    final name = '${picked['name'] ?? ''}';
    try {
      if (name.toLowerCase().endsWith('.json') || text.trim().startsWith('{') || text.trim().startsWith('[')) {
        final n = repo.importJson(text);
        _refresh();
        _toast(n > 0 ? '已导入 $n 条笔记' : '没有可导入的新笔记');
      } else {
        final note = repo.importMarkdown(text, name: name.replaceFirst(RegExp(r'\.md$', caseSensitive: false), ''));
        _openEditor(note);
        _toast('已导入 Markdown 笔记');
      }
    } catch (_) {
      _toast('导入失败：文件格式不正确');
    }
  }

  // ---------------------------------------------------------------- 工具方法

  String _monthLabel(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${d.year}年${d.month}月';
  }

  String _todayLabel() {
    final d = DateTime.now();
    return '${d.year}年${d.month}月${d.day}日日记';
  }

  static int _wikiCount(NoteItem n) =>
      RegExp(r'\[\[([^\]]+)\]\]').allMatches(n.body).length;

  static String _dateLabel(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    final m = d.month.toString().padLeft(2, '0');
    final day = d.day.toString().padLeft(2, '0');
    final h = d.hour.toString().padLeft(2, '0');
    final min = d.minute.toString().padLeft(2, '0');
    return '${d.year}/$m/$day $h:$min';
  }

  Widget _highlight(String text, QPalette p, {int maxLines = 3, TextStyle? style}) {
    final q = _query.keyword;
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

/// 知识图谱画布：错落纸签 + 手绘弧线墨连，点击跳转或新建，长按显示完整名称。
class GraphCanvas extends StatelessWidget {
  final List<GraphNode> nodes;
  final List<GraphEdge> edges;
  final QPalette p;
  final void Function(String label, bool exists) onNodeTap;
  const GraphCanvas({
    Key? key,
    required this.nodes,
    required this.edges,
    required this.p,
    required this.onNodeTap,
  }) : super(key: key);

  /// 由名字派生的稳定微扰，让节点像手贴的便签而不是算法均分圆点
  static double _hash(String s) {
    var h = 0;
    for (final c in s.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return (h % 1000) / 1000.0;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, con) {
      final w = con.maxWidth;
      final h = con.maxHeight;
      final cx = w / 2;
      final cy = (h - 20) / 2;
      final radius = (w < h ? w : h) * 0.39;
      final positions = <String, Offset>{};
      final shown = nodes.take(18).toList();
      final existing = shown.where((n) => n.exists).toList();
      final pending = shown.where((n) => !n.exists).toList();

      void place(List<GraphNode> group, double baseR, double phase) {
        if (group.isEmpty) return;
        for (int i = 0; i < group.length; i++) {
          final n = group[i];
          final jitter = (_hash('a:${n.label}') - 0.5) * 0.22;
          final angle = phase + 6.283185 * i / group.length + jitter;
          final r = baseR * (0.92 + _hash('r:${n.label}') * 0.16);
          positions[n.label] =
              Offset(cx + r * math.cos(angle), cy + r * math.sin(angle));
        }
      }

      place(existing, radius, -1.5708);
      place(pending, radius * 0.55, -0.9);
      final degree = <String, int>{for (final n in shown) n.label: n.degree};

      return Stack(children: [
        CustomPaint(
          size: Size(w, h),
          painter: _GraphPainter(positions, edges, degree, p),
        ),
        for (final n in shown) ...[
          Positioned(
            left: (positions[n.label]!.dx - 46).clamp(4.0, w - 96),
            top: (positions[n.label]!.dy - 19).clamp(4.0, h - 54),
            child: QPressable(
              p: p, borderRadius: qPaperRadius(8), hint: n.label,
              onTap: () => onNodeTap(n.label, n.exists),
              child: Container(
                width: 92, height: 38,
                padding: const EdgeInsets.fromLTRB(8, 3, 7, 3),
                decoration: BoxDecoration(
                  color: n.exists
                      ? (p.dark ? const Color(0xFF2C2C32) : const Color(0xFFFBF7ED))
                      : (p.dark ? const Color(0xFF212228) : const Color(0xFFF3EEE2)),
                  borderRadius: qPaperRadius(8),
                  border: Border.all(
                    color: n.exists ? p.hairlineStrong : p.accentLine,
                    width: 0.7,
                  ),
                ),
                child: Row(children: [
                  Container(width: 3, height: 20,
                    decoration: BoxDecoration(
                      color: n.exists ? p.accent : p.label3,
                      borderRadius: BorderRadius.circular(2))),
                  const SizedBox(width: 7),
                  Expanded(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        n.label.length > 6 ? '${n.label.substring(0, 6)}…' : n.label,
                        maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: QType.subBold.copyWith(
                          color: n.exists ? p.label : p.label2, fontSize: 11.5),
                      ),
                      Text(n.exists ? '${n.degree} 条关联' : '引用 · 待建',
                        style: QType.sub.copyWith(
                          color: n.exists ? p.label3 : p.accent, fontSize: 9.2)),
                    ],
                  )),
                ]),
              ),
            ),
          ),
        ],
      ]);
    });
  }
}

class _GraphPainter extends CustomPainter {
  final Map<String, Offset> positions;
  final List<GraphEdge> edges;
  final Map<String, int> degree;
  final QPalette p;
  _GraphPainter(this.positions, this.edges, this.degree, this.p);

  @override
  void paint(Canvas canvas, Size size) {
    // 四角细刻线：纸面图谱的坐标记号
    final tick = Paint()
      ..color = p.hairlineStrong.withOpacity(0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    canvas.drawLine(const Offset(10, 10), const Offset(21, 10), tick);
    canvas.drawLine(const Offset(10, 10), const Offset(10, 21), tick);
    canvas.drawLine(Offset(size.width - 21, 10), Offset(size.width - 10, 10), tick);
    canvas.drawLine(Offset(size.width - 10, 10), Offset(size.width - 10, 21), tick);

    for (final e in edges) {
      final a = positions[e.from];
      final b = positions[e.to];
      if (a == null || b == null) continue;
      final dx = b.dx - a.dx;
      final dy = b.dy - a.dy;
      final len = math.sqrt(dx * dx + dy * dy);
      if (len < 1) continue;
      final sign = (e.from.hashCode + e.to.hashCode).isEven ? 1.0 : -1.0;
      final bend = (len * 0.09 + 8).clamp(8.0, 24.0) * sign;
      final ctrl = Offset((a.dx + b.dx) / 2 - dy / len * bend,
          (a.dy + b.dy) / 2 + dx / len * bend);
      final deg = ((degree[e.from] ?? 1) + (degree[e.to] ?? 1)) / 2;
      final line = Paint()
        ..color = p.accent.withOpacity(0.32)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (0.85 + deg * 0.13).clamp(0.85, 1.7)
        ..strokeCap = StrokeCap.round;
      final path = Path()
        ..moveTo(a.dx, a.dy)
        ..quadraticBezierTo(ctrl.dx, ctrl.dy, b.dx, b.dy);
      canvas.drawPath(path, line);
    }
  }

  @override
  bool shouldRepaint(covariant _GraphPainter old) =>
      old.positions != positions || old.edges != edges || old.degree != degree;
}

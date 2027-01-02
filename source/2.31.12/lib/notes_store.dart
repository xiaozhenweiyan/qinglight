import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'store.dart';

/// 块式笔记的数据模型与持久化仓库。
/// 完全兼容旧版 Store['notes'] 中的 {id,title,body,at,notebook} 结构：
/// 旧笔记首次加载时会自动补齐块、标签、收藏等新字段，原文不丢失。

class NoteBlock {
  String id;
  String type; // heading / paragraph / quote / bullet / numbered / todo / code / table / math / image / link / attachment
  String text;
  Map<String, dynamic> meta;

  NoteBlock({
    String? id,
    this.type = 'paragraph',
    this.text = '',
    Map<String, dynamic>? meta,
  })  : id = id ?? DateTime.now().microsecondsSinceEpoch.toString(),
        meta = meta ?? <String, dynamic>{};

  NoteBlock copy() => NoteBlock(
        id: id,
        type: type,
        text: text,
        meta: Map<String, dynamic>.from(meta),
      );

  Map<String, dynamic> toJson() => {'id': id, 'type': type, 'text': text, 'meta': meta};

  static NoteBlock fromJson(dynamic v) {
    if (v is! Map) return NoteBlock();
    final rawType = (v['type'] as String?) ?? 'paragraph';
    final type = const [
      'heading', 'paragraph', 'quote', 'bullet', 'numbered', 'todo',
      'code', 'table', 'math', 'image', 'link', 'attachment',
    ].contains(rawType)
        ? rawType
        : 'paragraph';
    final meta = v['meta'];
    return NoteBlock(
      id: (v['id'] as String?)?.isNotEmpty == true ? v['id'] as String : null,
      type: type,
      text: (v['text'] as String?) ?? '',
      meta: meta is Map<String, dynamic>
          ? Map<String, dynamic>.from(meta)
          : (meta is Map ? Map<String, dynamic>.from(meta.map((k, e) => MapEntry('$k', e))) : null),
    );
  }

  String get markdown {
    switch (type) {
      case 'heading':
        final lvl = (meta['level'] as num?)?.toInt() ?? 1;
        return '${'#' * lvl.clamp(1, 3)} $text';
      case 'quote':
        return '> $text';
      case 'bullet':
        return '- $text';
      case 'numbered':
        return '1. $text';
      case 'todo':
        return '- [${meta['checked'] == true ? 'x' : ' '}] $text';
      case 'code':
        return '```${(meta['language'] as String?) ?? ''}\n$text\n```';
      case 'math':
        return '\$\$$text\$\$';
      case 'image':
        final path = (meta['path'] as String?) ?? (meta['url'] as String?) ?? text;
        return '![$text]($path)';
      case 'link':
        return '[$text](${(meta['url'] as String?) ?? ''})';
      case 'attachment':
        return '[附件: ${(meta['name'] as String?) ?? text}](${(meta['path'] as String?) ?? ''})';
      case 'table':
      default:
        return text;
    }
  }
}

class NoteItem {
  final String id;
  String title;
  String body;
  /// 兼容旧字段：作为最后修改时间
  int at;
  String notebook;
  int createdAt;
  List<NoteBlock> blocks;
  List<String> tags;
  String? cover; // 颜色 ARGB 十六进制字符串或图片路径
  String? icon;
  bool pinned;
  bool favorite;
  bool archived;
  bool deleted;
  bool diary;
  List<Map<String, dynamic>> attachments;

  NoteItem({
    required this.id,
    this.title = '',
    this.body = '',
    int? at,
    this.notebook = '随手记',
    int? createdAt,
    List<NoteBlock>? blocks,
    List<String>? tags,
    this.cover,
    this.icon,
    this.pinned = false,
    this.favorite = false,
    this.archived = false,
    this.deleted = false,
    this.diary = false,
    List<Map<String, dynamic>>? attachments,
  })  : at = at ?? DateTime.now().millisecondsSinceEpoch,
        createdAt = createdAt ?? at ?? DateTime.now().millisecondsSinceEpoch,
        blocks = blocks ?? <NoteBlock>[],
        tags = tags ?? <String>[],
        attachments = attachments ?? <Map<String, dynamic>>[];

  NoteItem copy() => NoteItem(
        id: id,
        title: title,
        body: body,
        at: at,
        notebook: notebook,
        createdAt: createdAt,
        blocks: blocks.map((b) => b.copy()).toList(),
        tags: List<String>.from(tags),
        cover: cover,
        icon: icon,
        pinned: pinned,
        favorite: favorite,
        archived: archived,
        deleted: deleted,
        diary: diary,
        attachments: attachments.map((e) => Map<String, dynamic>.from(e)).toList(),
      );

  void syncBody() => body = blocks.map((b) => b.markdown).join('\n\n');

  /// 卡片摘要：标题为空时优先取首行正文。
  String get displayTitle {
    final t = title.trim();
    if (t.isNotEmpty) return t;
    for (final b in blocks) {
      final s = b.text.trim();
      if (s.isNotEmpty) return s.split('\n').first;
    }
    final s = body.trim();
    return s.isEmpty ? '无标题随手记' : s.split('\n').first;
  }

  String get preview {
    for (final b in blocks) {
      final s = b.text.trim().replaceAll('\n', ' ');
      if (s.isNotEmpty && b.type != 'heading') return s;
    }
    return body.trim().replaceAll('\n', ' ');
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'body': body,
        'at': at,
        'createdAt': createdAt,
        'notebook': notebook,
        'blocks': blocks.map((b) => b.toJson()).toList(),
        'tags': tags,
        if (cover != null) 'cover': cover,
        if (icon != null) 'icon': icon,
        'pinned': pinned,
        'favorite': favorite,
        'archived': archived,
        'deleted': deleted,
        'diary': diary,
        'attachments': attachments,
      };

  static NoteItem fromJson(dynamic v) {
    if (v is! Map) return _invalid();
    final id = v['id']?.toString();
    if (id == null || id.isEmpty) return _invalid();
    final at = (v['at'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch;
    final createdAt = (v['createdAt'] as num?)?.toInt() ?? at;
    final rawBlocks = v['blocks'];
    List<NoteBlock> blocks;
    if (rawBlocks is List && rawBlocks.isNotEmpty) {
      blocks = rawBlocks.map(NoteBlock.fromJson).toList();
    } else {
      blocks = parseMarkdownBlocks((v['body'] as String?) ?? '');
    }
    final rawTags = v['tags'];
    final tags = rawTags is List
        ? rawTags.map((e) => '$e').where((e) => e.isNotEmpty).toList()
        : <String>[];
    final rawAtt = v['attachments'];
    final attachments = rawAtt is List
        ? rawAtt
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e.map((k, val) => MapEntry('$k', val))))
            .toList()
        : <Map<String, dynamic>>[];
    return NoteItem(
      id: id,
      title: (v['title'] as String?) ?? '',
      body: (v['body'] as String?) ?? '',
      at: at,
      notebook: (v['notebook'] as String?) ?? '随手记',
      createdAt: createdAt,
      blocks: blocks,
      tags: tags,
      cover: v['cover'] as String?,
      icon: v['icon'] as String?,
      pinned: v['pinned'] == true,
      favorite: v['favorite'] == true,
      archived: v['archived'] == true,
      deleted: v['deleted'] == true,
      diary: v['diary'] == true,
      attachments: attachments,
    );
  }

  static NoteItem _invalid() => NoteItem(id: '', title: '', body: '');
}

class NotebookItem {
  final String id;
  String name;
  String parentId;
  String icon;
  String color;

  NotebookItem({
    required this.id,
    required this.name,
    this.parentId = '',
    this.icon = 'book',
    this.color = '#FF9F4A',
  });

  Map<String, dynamic> toJson() =>
      {'id': id, 'name': name, 'parentId': parentId, 'icon': icon, 'color': color};

  static NotebookItem fromJson(dynamic v) {
    if (v is! Map) return NotebookItem(id: '随手记', name: '随手记');
    return NotebookItem(
      id: (v['id'] as String?)?.isNotEmpty == true ? v['id'] as String : '随手记',
      name: (v['name'] as String?) ?? '随手记',
      parentId: (v['parentId'] as String?) ?? '',
      icon: (v['icon'] as String?) ?? 'book',
      color: (v['color'] as String?) ?? '#FF9F4A',
    );
  }
}

class TagItem {
  final String name;
  final int color;

  const TagItem({required this.name, required this.color});

  Map<String, dynamic> toJson() => {'name': name, 'color': color};

  static TagItem fromJson(dynamic v) {
    if (v is! Map) return const TagItem(name: '', color: 0xFFFF9F4A);
    return TagItem(
      name: (v['name'] as String?) ?? '',
      color: (v['color'] as num?)?.toInt() ?? 0xFFFF9F4A,
    );
  }
}

class QuickCapture {
  final String id;
  String text;
  String? imagePath;
  String? link;
  int at;

  QuickCapture({
    String? id,
    this.text = '',
    this.imagePath,
    this.link,
    int? at,
  })  : id = id ?? DateTime.now().microsecondsSinceEpoch.toString(),
        at = at ?? DateTime.now().millisecondsSinceEpoch;

  Map<String, dynamic> toJson() => {
        'id': id, 'text': text, 'imagePath': imagePath, 'link': link, 'at': at,
      };

  static QuickCapture fromJson(dynamic v) {
    if (v is! Map) return QuickCapture();
    return QuickCapture(
      id: (v['id'] as String?)?.isNotEmpty == true ? v['id'] as String : null,
      text: (v['text'] as String?) ?? '',
      imagePath: v['imagePath'] as String?,
      link: v['link'] as String?,
      at: (v['at'] as num?)?.toInt(),
    );
  }
}

/// 把 Markdown 文本解析为可独立编辑的块列表。
List<NoteBlock> parseMarkdownBlocks(String text) {
  if (text.trim().isEmpty) return [NoteBlock()];
  final lines = text.replaceAll('\r\n', '\n').split('\n');
  final out = <NoteBlock>[];
  int i = 0;
  while (i < lines.length) {
    final line = lines[i];
    final trimmed = line.trim();
    if (trimmed.startsWith('```')) {
      final lang = trimmed.substring(3).trim();
      final buf = <String>[];
      i++;
      while (i < lines.length && !lines[i].trim().startsWith('```')) {
        buf.add(lines[i]);
        i++;
      }
      if (i < lines.length) i++;
      out.add(NoteBlock(type: 'code', text: buf.join('\n'), meta: {'language': lang}));
      continue;
    }
    if (trimmed.startsWith('\$\$')) {
      final formula = trimmed.replaceAll('\$\$', '').trim();
      out.add(NoteBlock(type: 'math', text: formula));
      i++;
      continue;
    }
    if (trimmed.startsWith('|') && trimmed.endsWith('|') &&
        i + 1 < lines.length && lines[i + 1].trim().startsWith('|')) {
      final buf = <String>[line];
      i++;
      while (i < lines.length && lines[i].trim().startsWith('|')) {
        buf.add(lines[i]);
        i++;
      }
      out.add(NoteBlock(type: 'table', text: buf.join('\n')));
      continue;
    }
    final imgMatch = RegExp(r'^!\[(.*?)\]\((.*?)\)$').firstMatch(trimmed);
    if (imgMatch != null) {
      out.add(NoteBlock(
        type: 'image',
        text: imgMatch.group(1) ?? '',
        meta: {'path': imgMatch.group(2) ?? ''},
      ));
      i++;
      continue;
    }
    // 附件块：`[附件: 名称](路径)`，需在普通链接之前识别，避免退化成 link 块
    final attMatch = RegExp(r'^\[附件:\s*(.*?)\]\((.*?)\)$').firstMatch(trimmed);
    if (attMatch != null) {
      out.add(NoteBlock(
        type: 'attachment',
        text: attMatch.group(1) ?? '附件',
        meta: {'path': attMatch.group(2) ?? '', 'name': attMatch.group(1) ?? '附件'},
      ));
      i++;
      continue;
    }
    final linkMatch = RegExp(r'^\[(.*?)\]\((.*?)\)$').firstMatch(trimmed);
    if (linkMatch != null) {
      out.add(NoteBlock(
        type: 'link',
        text: linkMatch.group(1) ?? '',
        meta: {'url': linkMatch.group(2) ?? ''},
      ));
      i++;
      continue;
    }
    if (trimmed.isEmpty) {
      i++;
      continue;
    }
    final h = RegExp(r'^(#{1,3})\s+(.*)$').firstMatch(trimmed);
    if (h != null) {
      out.add(NoteBlock(type: 'heading', text: h.group(2) ?? '', meta: {'level': h.group(1)!.length}));
    } else if (trimmed.startsWith('- [ ] ') || trimmed.startsWith('- [x] ')) {
      out.add(NoteBlock(
        type: 'todo',
        text: trimmed.substring(6),
        meta: {'checked': trimmed.startsWith('- [x] ')},
      ));
    } else if (trimmed.startsWith('> ')) {
      out.add(NoteBlock(type: 'quote', text: trimmed.substring(2)));
    } else if (trimmed.startsWith('- ') || trimmed.startsWith('* ')) {
      out.add(NoteBlock(type: 'bullet', text: trimmed.substring(2)));
    } else if (RegExp(r'^\d+\.\s+').hasMatch(trimmed)) {
      out.add(NoteBlock(type: 'numbered', text: trimmed.replaceFirst(RegExp(r'^\d+\.\s+'), '')));
    } else {
      out.add(NoteBlock(type: 'paragraph', text: line));
    }
    i++;
  }
  return out.isEmpty ? [NoteBlock()] : out;
}

/// 多条件搜索参数。
class NotesQuery {
  String keyword = '';
  String notebook = '全部'; // 全部 / 收藏 / 归档 / 回收站 / 笔记本 id
  Set<String> tags = <String>{};
  int? from;
  int? to;
  Set<String> contentTypes = <String>{}; // image / file / link / todo / code / table / math
  String sort = 'modified'; // modified / created / name

  bool get isAdvanced => tags.isNotEmpty || from != null || to != null ||
      contentTypes.isNotEmpty || sort != 'modified';
}

class GraphNode {
  final String id;
  final String label;
  final bool exists;
  int degree;
  GraphNode(this.id, this.label, this.exists, this.degree);
}

class GraphEdge {
  final String from;
  final String to;
  const GraphEdge(this.from, this.to);
}

/// 笔记数据仓库：管理全部数据、防抖保存、搜索索引与导入导出。
class NotesRepository {
  static final NotesRepository instance = NotesRepository._();
  NotesRepository._();

  List<NoteItem> notes = [];
  List<NotebookItem> notebooks = [];
  List<TagItem> tags = [];
  List<QuickCapture> inbox = [];

  Timer? _saveTimer;
  bool _dirty = false;
  String? lastError;
  final ValueNotifier<String?> saveError = ValueNotifier<String?>(null);

  /// 搜索索引缓存：仅当笔记数据变更时重建，避免每次输入都遍历序列化全文。
  final Map<String, String> _searchIndex = {};
  bool _indexDirty = true;

  final ValueNotifier<int> changeNotifier = ValueNotifier<int>(0);

  void load() {
    notes = _readList<NoteItem>('notes', NoteItem.fromJson);
    notebooks = _readList<NotebookItem>('notes_notebooks', NotebookItem.fromJson);
    tags = _readList<TagItem>('notes_tags', TagItem.fromJson);
    inbox = _readList<QuickCapture>('notes_inbox', QuickCapture.fromJson);
    if (notebooks.isEmpty) {
      notebooks = [
        NotebookItem(id: '随手记', name: '随手记', icon: 'note', color: '#FF9F4A'),
        NotebookItem(id: '工作', name: '工作', icon: 'briefcase', color: '#0A84FF'),
        NotebookItem(id: '生活', name: '生活', icon: 'heart', color: '#30D158'),
      ];
    }
    // 兼容旧数据：把旧 notebook 字段字符串补进笔记本列表
    final known = notebooks.map((n) => n.id).toSet();
    for (final n in notes) {
      if (n.notebook.isNotEmpty && !known.contains(n.notebook)) {
        notebooks.add(NotebookItem(id: n.notebook, name: n.notebook));
        known.add(n.notebook);
      }
    }
    // 兼容旧笔记中 #标签 写法，自动补齐标签注册表
    final tagNames = tags.map((t) => t.name).toSet();
    for (final n in notes) {
      for (final m in RegExp(r'(?:^|\s)#([^\s#]+)').allMatches(n.body)) {
        final name = m.group(1) ?? '';
        if (name.isNotEmpty && tagNames.add(name)) {
          tags.add(TagItem(name: name, color: 0xFFFF9F4A));
        }
      }
    }
    _indexDirty = true;
    _notify();
  }

  List<T> _readList<T>(String key, T Function(dynamic) parse) {
    final raw = Store.get<dynamic>(key, []);
    List<dynamic> list = [];
    if (raw is List) {
      list = raw;
    } else if (raw is String) {
      try {
        final d = jsonDecode(raw);
        if (d is List) list = d;
      } catch (_) {}
    }
    return list.map(parse).where((e) {
      if (e is NoteItem) return e.id.isNotEmpty;
      if (e is NotebookItem) return e.id.isNotEmpty && e.name.isNotEmpty;
      if (e is TagItem) return e.name.isNotEmpty;
      return true;
    }).toList();
  }

  void _notify() => changeNotifier.value++;

  /// 防抖保存：连续编辑不会每次输入都序列化并写盘。
  void scheduleSave() {
    _dirty = true;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 420), () {
      flush();
    });
  }

  /// 立即保存（离开编辑页、应用进入后台时调用）。返回是否成功。
  ///
  /// 显式调用一律写盘：退出工具 / 进入后台时必须保证数据落地，
  /// 不能因为「没有新的改动」而跳过（那样会掩盖上一次写入失败）。
  bool flush() {
    _saveTimer?.cancel();
    _dirty = false;
    lastError = null;
    try {
      final ok1 = Store.trySet('notes', notes.map((n) => n.toJson()).toList());
      final ok2 = Store.trySet('notes_notebooks', notebooks.map((n) => n.toJson()).toList());
      final ok3 = Store.trySet('notes_tags', tags.map((t) => t.toJson()).toList());
      final ok4 = Store.trySet('notes_inbox', inbox.map((q) => q.toJson()).toList());
      if (!ok1 || !ok2 || !ok3 || !ok4) {
        lastError = '写入本地存储失败，请检查设备存储空间';
        saveError.value = lastError;
        return false;
      }
      _indexDirty = true;
      saveError.value = null;
      return true;
    } catch (_) {
      lastError = '保存失败，内容仅保留在内存中';
      saveError.value = lastError;
      return false;
    }
  }

  /// 数据变更后调用，触发索引失效与防抖保存。
  void markChanged({bool immediate = false}) {
    _indexDirty = true;
    _notify();
    if (immediate) {
      // 立即保存也必须先标记脏数据，否则 flush 里的 `if (!_dirty)` 会直接返回，
      // 导致删除 / 归档 / 新建等「立即保存」实际不落盘。
      _dirty = true;
      flush();
    } else {
      scheduleSave();
    }
  }

  NoteItem createNote({
    String title = '',
    String notebook = '随手记',
    List<NoteBlock>? blocks,
    List<String>? tags,
    bool diary = false,
  }) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final item = NoteItem(
      id: '$now-${DateTime.now().microsecondsSinceEpoch % 100000}',
      title: title,
      at: now,
      createdAt: now,
      notebook: notebook,
      blocks: blocks ?? [NoteBlock()],
      tags: tags ?? [],
      diary: diary,
    );
    item.syncBody();
    notes.insert(0, item);
    markChanged(immediate: true);
    return item;
  }

  NoteItem? find(String id) {
    for (final n in notes) {
      if (n.id == id) return n;
    }
    return null;
  }

  void touch(NoteItem n) {
    n.at = DateTime.now().millisecondsSinceEpoch;
    n.syncBody();
    markChanged();
  }

  void moveToTrash(Iterable<String> ids) {
    final set = ids.toSet();
    var hit = false;
    for (final n in notes) {
      if (set.contains(n.id)) {
        n.deleted = true;
        hit = true;
      }
    }
    if (hit) markChanged(immediate: true);
  }

  void restore(Iterable<String> ids) {
    final set = ids.toSet();
    var hit = false;
    for (final n in notes) {
      if (set.contains(n.id)) {
        n.deleted = false;
        hit = true;
      }
    }
    if (hit) markChanged(immediate: true);
  }

  void purge(Iterable<String> ids) {
    final before = notes.length;
    final set = ids.toSet();
    notes.removeWhere((n) => set.contains(n.id));
    if (notes.length != before) markChanged(immediate: true);
  }

  void setFlags(Iterable<String> ids, {bool? archived, bool? pinned, bool? favorite}) {
    final set = ids.toSet();
    for (final n in notes) {
      if (!set.contains(n.id)) continue;
      if (archived != null) n.archived = archived;
      if (pinned != null) n.pinned = pinned;
      if (favorite != null) n.favorite = favorite;
    }
    markChanged(immediate: true);
  }

  void moveToNotebook(Iterable<String> ids, String notebookId) {
    final set = ids.toSet();
    for (final n in notes) {
      if (set.contains(n.id)) n.notebook = notebookId;
    }
    markChanged(immediate: true);
  }

  NotebookItem upsertNotebook(String id, String name, {String parentId = '', String? icon, String? color}) {
    final clean = name.trim();
    final finalId = id.isEmpty ? 'nb_${DateTime.now().microsecondsSinceEpoch}' : id;
    for (final nb in notebooks) {
      if (nb.id == finalId) {
        nb.name = clean;
        nb.parentId = parentId == finalId ? '' : parentId;
        if (icon != null) nb.icon = icon;
        if (color != null) nb.color = color;
        markChanged(immediate: true);
        return nb;
      }
    }
    final created = NotebookItem(
      id: finalId,
      name: clean,
      parentId: parentId == finalId ? '' : parentId,
      icon: icon ?? 'book',
      color: color ?? '#FF9F4A',
    );
    notebooks.add(created);
    markChanged(immediate: true);
    return created;
  }

  /// 删除笔记本：其下笔记与子笔记本统一迁往「随手记」，不丢笔记。
  void removeNotebook(String id) {
    if (id == '随手记') return;
    notebooks.removeWhere((n) => n.id == id);
    final affected = notebookTree(id);
    for (final nb in notebooks) {
      if (affected.contains(nb.parentId)) nb.parentId = '随手记';
    }
    for (final n in notes) {
      if (affected.contains(n.notebook)) n.notebook = '随手记';
    }
    markChanged(immediate: true);
  }

  void upsertTag(String name, int color) {
    final clean = name.trim().replaceFirst('#', '');
    if (clean.isEmpty) return;
    for (final t in tags) {
      if (t.name == clean) return;
    }
    tags.add(TagItem(name: clean, color: color));
    markChanged(immediate: true);
  }

  void setTagColor(String name, int color) {
    for (final t in tags) {
      if (t.name == name) {
        // TagItem.color 为 final，以替换实例方式更新
        final idx = tags.indexOf(t);
        tags[idx] = TagItem(name: t.name, color: color);
        break;
      }
    }
    markChanged(immediate: true);
  }

  void removeTag(String name) {
    tags.removeWhere((t) => t.name == name);
    for (final n in notes) {
      n.tags.remove(name);
    }
    markChanged(immediate: true);
  }

  QuickCapture addCapture({String text = '', String? imagePath, String? link}) {
    final item = QuickCapture(text: text, imagePath: imagePath, link: link);
    inbox.insert(0, item);
    markChanged(immediate: true);
    return item;
  }

  void updateCapture(QuickCapture item) => markChanged();

  void removeCapture(String id) {
    inbox.removeWhere((q) => q.id == id);
    markChanged(immediate: true);
  }

  /// 把灵感收集箱条目整理为正式笔记，并移除该条灵感。
  NoteItem promoteCapture(QuickCapture q, {String? title, String? notebook}) {
    final blocks = <NoteBlock>[];
    if (q.text.trim().isNotEmpty) {
      blocks.addAll(parseMarkdownBlocks(q.text.trim()));
    }
    if (q.imagePath != null && q.imagePath!.isNotEmpty) {
      blocks.add(NoteBlock(type: 'image', text: '', meta: {'path': q.imagePath}));
    }
    if (q.link != null && q.link!.isNotEmpty) {
      blocks.add(NoteBlock(type: 'link', text: q.link!, meta: {'url': q.link}));
    }
    if (blocks.isEmpty) blocks.add(NoteBlock());
    final note = createNote(
      title: title ?? (q.text.trim().isEmpty ? '灵感记录' : q.text.trim().split('\n').first),
      notebook: notebook ?? '随手记',
      blocks: blocks,
    );
    removeCapture(q.id);
    return note;
  }

  String notebookName(String id) {
    for (final n in notebooks) {
      if (n.id == id) return n.name;
    }
    return id.isEmpty ? '随手记' : id;
  }

  ColorOfNotebook? notebookStyle(String id) {
    for (final n in notebooks) {
      if (n.id == id) return ColorOfNotebook(n.color, n.icon);
    }
    return null;
  }

  /// 返回包含自身及全部子笔记本的 id 集合。
  Set<String> notebookTree(String id) {
    final result = <String>{id};
    var grew = true;
    while (grew) {
      grew = false;
      for (final n in notebooks) {
        if (n.parentId.isNotEmpty && result.contains(n.parentId) && result.add(n.id)) {
          grew = true;
        }
      }
    }
    return result;
  }

  /// 笔记本的显示层级路径，例如「工作 / 项目 A」。
  String notebookPath(String id) {
    final parts = <String>[];
    final seen = <String>{};
    var cur = id;
    while (cur.isNotEmpty && seen.add(cur)) {
      parts.insert(0, notebookName(cur));
      NotebookItem? found;
      for (final n in notebooks) {
        if (n.id == cur) {
          found = n;
          break;
        }
      }
      cur = found?.parentId ?? '';
    }
    return parts.isEmpty ? '随手记' : parts.join(' / ');
  }

  String indexOf(NoteItem n) {
    if (_indexDirty) {
      _searchIndex.clear();
      for (final item in notes) {
        _searchIndex[item.id] =
            '${item.title}\n${item.body}\n${item.tags.join(' ')}\n${item.notebook}'.toLowerCase();
      }
      _indexDirty = false;
    }
    return _searchIndex[n.id] ?? '${n.title}\n${n.body}'.toLowerCase();
  }

  /// 提取 [[笔记名称]] 引用。
  static List<String> extractLinks(String text) {
    return RegExp(r'\[\[([^\[\]]+)\]\]')
        .allMatches(text)
        .map((m) => (m.group(1) ?? '').trim())
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList();
  }

  /// 当前笔记的反向链接：正文中引用了本笔记标题的其他笔记。
  List<NoteItem> backlinks(NoteItem current) {
    final title = current.title.trim();
    if (title.isEmpty) return [];
    return notes
        .where((n) => !n.deleted && n.id != current.id && indexOf(n).contains('[[${title.toLowerCase()}]]'))
        .toList();
  }

  /// 出链：当前笔记引用到的其他笔记名称。
  List<String> outgoingLinks(NoteItem current) {
    return extractLinks('${current.title}\n${current.body}');
  }

  /// 与标题匹配的笔记，用于 [[链接]] 点击跳转。
  NoteItem? findByTitle(String title) {
    final t = title.trim().toLowerCase();
    if (t.isEmpty) return null;
    for (final n in notes) {
      if (!n.deleted && n.title.trim().toLowerCase() == t) return n;
    }
    return null;
  }

  /// 知识图谱节点与边（含尚未创建的引用目标）。
  List<GraphNode> graphNodes() {
    final degree = <String, int>{};
    final label = <String, String>{};
    final exists = <String, bool>{};
    for (final n in notes) {
      if (n.deleted) continue;
      final key = n.title.trim().isEmpty ? n.displayTitle : n.title.trim();
      label[key] = key;
      exists[key] = true;
      degree.putIfAbsent(key, () => 0);
      for (final link in outgoingLinks(n)) {
        label.putIfAbsent(link, () => link);
        exists.putIfAbsent(link, () => false);
        degree[link] = (degree[link] ?? 0) + 1;
        degree[key] = (degree[key] ?? 0) + 1;
      }
    }
    final out = <GraphNode>[];
    label.forEach((k, v) => out.add(GraphNode(k, v, exists[k] ?? false, degree[k] ?? 0)));
    out.sort((a, b) => b.degree.compareTo(a.degree));
    return out;
  }

  List<GraphEdge> graphEdges() {
    final edges = <GraphEdge>[];
    final seen = <String>{};
    for (final n in notes) {
      if (n.deleted) continue;
      final from = n.title.trim().isEmpty ? n.displayTitle : n.title.trim();
      for (final to in outgoingLinks(n)) {
        if (to == from) continue;
        final key = '$from=>$to';
        if (seen.add(key)) edges.add(GraphEdge(from, to));
      }
    }
    return edges;
  }

  /// 按日期分组的时间轴；可按日期范围与日记模式筛选。
  Map<String, List<NoteItem>> timeline({int? from, int? to, bool diaryOnly = false}) {
    final result = <String, List<NoteItem>>{};
    final items = query(NotesQuery()
      ..from = from
      ..to = to
      ..sort = 'modified');
    for (final n in items) {
      if (diaryOnly && !n.diary) continue;
      final d = DateTime.fromMillisecondsSinceEpoch(n.at);
      final key = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      result.putIfAbsent(key, () => []).add(n);
    }
    final keys = result.keys.toList()..sort((a, b) => b.compareTo(a));
    return {for (final k in keys) k: result[k]!};
  }

  /// 多条件组合查询：关键词、笔记本树、标签、时间、内容类型与排序。
  List<NoteItem> query(NotesQuery q) {
    final kw = q.keyword.trim().toLowerCase();
    final trash = q.notebook == '回收站';
    final archive = q.notebook == '归档';
    final Set<String>? tree = (!trash && !archive && q.notebook != '全部' && q.notebook != '收藏')
        ? notebookTree(q.notebook)
        : null;

    final out = <NoteItem>[];
    for (final n in notes) {
      if (trash) {
        if (!n.deleted) continue;
      } else {
        if (n.deleted || n.archived != archive) continue;
        if (q.notebook == '收藏' && !n.favorite) continue;
        if (tree != null && !tree.contains(n.notebook)) continue;
      }
      if (q.tags.isNotEmpty && !q.tags.every((t) => n.tags.contains(t))) continue;
      if (q.from != null && n.at < q.from!) continue;
      if (q.to != null && n.at > q.to!) continue;
      if (q.contentTypes.isNotEmpty && !_hasContentTypes(n, q.contentTypes)) continue;
      if (kw.isNotEmpty && !indexOf(n).contains(kw)) continue;
      out.add(n);
    }
    out.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      switch (q.sort) {
        case 'created':
          final c = b.createdAt.compareTo(a.createdAt);
          if (c != 0) return c;
          return b.at.compareTo(a.at);
        case 'name':
          final c = a.displayTitle.compareTo(b.displayTitle);
          if (c != 0) return c;
          return b.at.compareTo(a.at);
        default:
          return b.at.compareTo(a.at);
      }
    });
    return out;
  }

  bool _hasContentTypes(NoteItem n, Set<String> types) {
    for (final t in types) {
      switch (t) {
        case 'image':
          if (n.blocks.any((b) => b.type == 'image') ||
              n.attachments.any((e) => '${e['path'] ?? ''}'.toLowerCase().endsWith('.jpg') ||
                  '${e['path'] ?? ''}'.toLowerCase().endsWith('.png') ||
                  '${e['path'] ?? ''}'.toLowerCase().endsWith('.jpeg'))) return true;
          break;
        case 'file':
          if (n.attachments.isNotEmpty || n.blocks.any((b) => b.type == 'attachment')) return true;
          break;
        case 'link':
          if (n.blocks.any((b) => b.type == 'link')) return true;
          break;
        case 'todo':
          if (n.blocks.any((b) => b.type == 'todo')) return true;
          break;
        case 'code':
          if (n.blocks.any((b) => b.type == 'code')) return true;
          break;
        case 'table':
          if (n.blocks.any((b) => b.type == 'table')) return true;
          break;
        case 'math':
          if (n.blocks.any((b) => b.type == 'math')) return true;
          break;
      }
    }
    return false;
  }

  /// 导出为完整 JSON（含笔记、笔记本、标签、灵感箱）。
  String exportJson() => jsonEncode({
        'format': 'qinglight-notes',
        'version': 2,
        'exportedAt': DateTime.now().millisecondsSinceEpoch,
        'notes': notes.map((n) => n.toJson()).toList(),
        'notebooks': notebooks.map((n) => n.toJson()).toList(),
        'tags': tags.map((t) => t.toJson()).toList(),
        'inbox': inbox.map((q) => q.toJson()).toList(),
      });

  /// 导出单篇 Markdown。
  static String exportMarkdown(NoteItem n) {
    final buf = <String>[];
    if (n.title.isNotEmpty) buf.add('# ${n.title}');
    if (n.tags.isNotEmpty) buf.add(n.tags.map((t) => '#$t').join(' '));
    buf.add(n.body);
    return buf.join('\n\n');
  }

  /// 导出全部笔记为多篇 Markdown 合集。
  String exportAllMarkdown() => notes
      .where((n) => !n.deleted)
      .map((n) => '---\n# ${n.title.isEmpty ? n.displayTitle : n.title}\n'
          '${n.tags.isEmpty ? '' : n.tags.map((t) => '#$t').join(' ')}\n\n${n.body}')
      .join('\n\n');

  /// 导入 JSON，支持本应用导出格式与旧版 notes 数组。返回导入条数。
  int importJson(String raw) {
    final decoded = jsonDecode(raw);
    var count = 0;
    final existing = notes.map((n) => n.id).toSet();
    if (decoded is List) {
      for (final e in decoded) {
        final item = NoteItem.fromJson(e);
        if (item.id.isEmpty || existing.contains(item.id)) continue;
        notes.add(item);
        existing.add(item.id);
        count++;
      }
    } else if (decoded is Map) {
      final rawNotes = decoded['notes'];
      if (rawNotes is List) {
        for (final e in rawNotes) {
          final item = NoteItem.fromJson(e);
          if (item.id.isEmpty || existing.contains(item.id)) continue;
          notes.add(item);
          existing.add(item.id);
          count++;
        }
      }
      final rawNb = decoded['notebooks'];
      if (rawNb is List) {
        final ids = notebooks.map((n) => n.id).toSet();
        for (final e in rawNb) {
          final nb = NotebookItem.fromJson(e);
          if (ids.add(nb.id)) notebooks.add(nb);
        }
      }
      final rawTags = decoded['tags'];
      if (rawTags is List) {
        final names = tags.map((t) => t.name).toSet();
        for (final e in rawTags) {
          final t = TagItem.fromJson(e);
          if (t.name.isNotEmpty && names.add(t.name)) tags.add(t);
        }
      }
      final rawInbox = decoded['inbox'];
      if (rawInbox is List) {
        final ids = inbox.map((q) => q.id).toSet();
        for (final e in rawInbox) {
          final q = QuickCapture.fromJson(e);
          if (ids.add(q.id)) inbox.add(q);
        }
      }
    } else {
      throw const FormatException('不支持的 JSON 格式');
    }
    if (count > 0) markChanged(immediate: true);
    return count;
  }

  /// 导入 Markdown 文本为一篇新笔记。
  NoteItem importMarkdown(String raw, {String? name}) {
    final lines = raw.replaceAll('\r\n', '\n').split('\n');
    String title = name ?? '';
    var start = 0;
    if (lines.isNotEmpty && lines.first.trim().startsWith('# ')) {
      title = lines.first.trim().substring(2).trim();
      start = 1;
    }
    final body = lines.skip(start).join('\n');
    return createNote(title: title, blocks: parseMarkdownBlocks(body));
  }
}

class ColorOfNotebook {
  final String color;
  final String icon;
  const ColorOfNotebook(this.color, this.icon);
}

/// 解析 #RRGGBB 或 #AARRGGBB 颜色字符串。
Color ofHex(String? hex, Color fallback) {
  if (hex == null) return fallback;
  var s = hex.replaceFirst('#', '');
  if (s.length == 6) s = 'FF$s';
  if (s.length != 8) return fallback;
  final v = int.tryParse(s, radix: 16);
  return v == null ? fallback : Color(v);
}

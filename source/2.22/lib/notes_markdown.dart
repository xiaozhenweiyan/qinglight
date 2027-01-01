import 'dart:io';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'glass.dart';
import 'icons.dart';
import 'notes_media.dart';
import 'notes_store.dart';
import 'theme.dart';

/// 行内 Markdown 富文本：支持 **粗体**、*斜体*、`代码`、[[双向链接]]、[文字](链接)。
List<InlineSpan> buildInlineSpans(
  String text,
  TextStyle base,
  QPalette p, {
  void Function(String)? onWikiTap,
  void Function(String)? onLinkTap,
  Set<String>? wikiNames,
}) {
  final spans = <InlineSpan>[];
  final pattern = RegExp(
    r'(\*\*\*[^*\n]+\*\*\*|\*\*[^*\n]+\*\*|\*[^*\n]+\*|~~[^~\n]+~~|`[^`\n]+`|\[\[[^\[\]\n]+\]\]|\[[^\]\n]+\]\([^)\n]+\)|https?://[^\s\n]+)',
  );
  var cursor = 0;
  for (final m in pattern.allMatches(text)) {
    if (m.start > cursor) {
      spans.add(TextSpan(text: text.substring(cursor, m.start)));
    }
    final token = m.group(0) ?? '';
    if (token.startsWith('***') && token.endsWith('***') && token.length > 6) {
      spans.add(TextSpan(
        text: token.substring(3, token.length - 3),
        style: const TextStyle(fontWeight: FontWeight.w700, fontStyle: FontStyle.italic),
      ));
    } else if (token.startsWith('~~') && token.endsWith('~~') && token.length > 4) {
      spans.add(TextSpan(
        text: token.substring(2, token.length - 2),
        style: const TextStyle(decoration: TextDecoration.lineThrough),
      ));
    } else if (token.startsWith('http://') || token.startsWith('https://')) {
      spans.add(TextSpan(
        text: token,
        style: base.copyWith(
          color: p.accent,
          decoration: TextDecoration.underline,
          decorationColor: p.accent.withOpacity(0.5),
        ),
        recognizer: TapGestureRecognizer()..onTap = () => onLinkTap?.call(token),
      ));
    } else if (token.startsWith('**') && token.endsWith('**') && token.length > 4) {
      spans.add(TextSpan(
        text: token.substring(2, token.length - 2),
        style: const TextStyle(fontWeight: FontWeight.w700),
      ));
    } else if (token.startsWith('`') && token.endsWith('`') && token.length > 2) {
      spans.add(TextSpan(
        text: token.substring(1, token.length - 1),
        style: TextStyle(
          fontFamily: 'monospace',
          fontSize: (base.fontSize ?? 15) - 1,
          color: p.accent,
          backgroundColor: p.field,
        ),
      ));
    } else if (token.startsWith('*') && token.endsWith('*') && token.length > 2) {
      spans.add(TextSpan(
        text: token.substring(1, token.length - 1),
        style: const TextStyle(fontStyle: FontStyle.italic),
      ));
    } else if (token.startsWith('[[') && token.endsWith(']]') && token.length > 4) {
      final name = token.substring(2, token.length - 2).trim();
      final known = wikiNames == null || wikiNames.contains(name.toLowerCase());
      spans.add(WidgetSpan(
        child: GestureDetector(
          onTap: () => onWikiTap?.call(name),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            decoration: BoxDecoration(
              color: known ? p.accentWash : p.field,
              borderRadius: BorderRadius.circular(5),
            ),
            child: Text(
              name,
              style: base.copyWith(
                color: known ? p.accent : p.label2,
                fontWeight: FontWeight.w500,
                decoration: known ? TextDecoration.none : TextDecoration.underline,
              ),
            ),
          ),
        ),
      ));
    } else if (token.startsWith('[')) {
      final match = RegExp(r'^\[([^\]]+)\]\(([^)]+)\)$').firstMatch(token);
      if (match != null) {
        spans.add(TextSpan(
          text: match.group(1),
          style: base.copyWith(
            color: p.accent,
            decoration: TextDecoration.underline,
            decorationColor: p.accent.withOpacity(0.5),
          ),
          recognizer: TapGestureRecognizer()
            ..onTap = () => onLinkTap?.call(match.group(2) ?? ''),
        ));
      } else {
        spans.add(TextSpan(text: token));
      }
    } else {
      spans.add(TextSpan(text: token));
    }
    cursor = m.end;
  }
  if (cursor < text.length) spans.add(TextSpan(text: text.substring(cursor)));
  return spans;
}

RichText inlineMarkdown(
  String text,
  TextStyle base,
  QPalette p, {
  void Function(String)? onWikiTap,
  void Function(String)? onLinkTap,
  Set<String>? wikiNames,
  int? maxLines,
}) {
  return RichText(
    maxLines: maxLines,
    overflow: maxLines == null ? TextOverflow.visible : TextOverflow.ellipsis,
    text: TextSpan(
      style: base,
      children: buildInlineSpans(
        text, base, p,
        onWikiTap: onWikiTap, onLinkTap: onLinkTap, wikiNames: wikiNames,
      ),
    ),
  );
}

/// 块级 Markdown / 阅读模式预览。
class NoteMarkdownView extends StatelessWidget {
  final NoteItem note;
  final QPalette p;
  final void Function(String title)? onWikiTap;
  final void Function(String url)? onLinkTap;
  final void Function(String path)? onAttachmentTap;
  final void Function(bool checked, NoteBlock block)? onToggleTodo;
  const NoteMarkdownView({
    Key? key,
    required this.note,
    required this.p,
    this.onWikiTap,
    this.onLinkTap,
    this.onAttachmentTap,
    this.onToggleTodo,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final blocks = note.blocks.isEmpty ? parseMarkdownBlocks(note.body) : note.blocks;
    final wikiNames = {
      for (final n in NotesRepository.instance.notes)
        if (!n.deleted && n.title.trim().isNotEmpty) n.title.trim().toLowerCase(),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final b in blocks) _block(context, b, wikiNames),
      ],
    );
  }

  Widget _block(BuildContext context, NoteBlock b, Set<String> wikiNames) {
    final textStyle = QType.body.copyWith(color: p.label, fontSize: 15.5, height: 25 / 15.5);
    final callback = (String s) => onLinkTap?.call(s);
    switch (b.type) {
      case 'heading':
        final lvl = (b.meta['level'] as num?)?.toInt() ?? 1;
        final size = lvl == 1 ? 22.0 : (lvl == 2 ? 19.0 : 17.0);
        return Padding(
          padding: const EdgeInsets.fromLTRB(0, 16, 0, 8),
          child: inlineMarkdown(
            b.text,
            QType.headline.copyWith(color: p.label, fontSize: size, fontWeight: FontWeight.w600, height: 1.3),
            p, onWikiTap: onWikiTap, onLinkTap: callback, wikiNames: wikiNames,
          ),
        );
      case 'quote':
        return Padding(
          padding: const EdgeInsets.fromLTRB(0, 8, 0, 8),
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            decoration: BoxDecoration(
              color: p.accentWash,
              borderRadius: const BorderRadius.only(
                topRight: Radius.circular(8), bottomRight: Radius.circular(8)),
              border: Border(left: BorderSide(color: p.accent, width: 3)),
            ),
            child: inlineMarkdown(b.text, textStyle.copyWith(color: p.label2), p,
                onWikiTap: onWikiTap, onLinkTap: callback, wikiNames: wikiNames),
          ),
        );
      case 'bullet':
        return Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.only(top: 2, right: 8),
              child: Container(width: 5, height: 5, decoration: BoxDecoration(color: p.accent, shape: BoxShape.circle)),
            ),
            Expanded(child: inlineMarkdown(b.text, textStyle, p,
                onWikiTap: onWikiTap, onLinkTap: callback, wikiNames: wikiNames)),
          ]),
        );
      case 'numbered':
        return Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Text('•', style: textStyle.copyWith(color: p.accent)),
            ),
            Expanded(child: inlineMarkdown(b.text, textStyle, p,
                onWikiTap: onWikiTap, onLinkTap: callback, wikiNames: wikiNames)),
          ]),
        );
      case 'todo':
        final checked = b.meta['checked'] == true;
        return Padding(
          padding: const EdgeInsets.only(bottom: 5),
          child: QPressable(
            p: p,
            onTap: () => onToggleTodo?.call(!checked, b),
            borderRadius: BorderRadius.circular(8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: 19, height: 19, margin: const EdgeInsets.only(top: 3, right: 10),
                decoration: BoxDecoration(
                  color: checked ? p.accentFill : Colors.transparent,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: checked ? p.accent : p.label3, width: 1.3),
                ),
                child: checked
                    ? Center(child: QIcon('checkmark', size: 12, color: p.accentOnFill, strokeWidth: 2.6))
                    : null,
              ),
              Expanded(child: inlineMarkdown(
                b.text,
                textStyle.copyWith(
                  color: checked ? p.label3 : p.label,
                  decoration: checked ? TextDecoration.lineThrough : null,
                ),
                p, onWikiTap: onWikiTap, onLinkTap: callback, wikiNames: wikiNames,
              )),
            ]),
          ),
        );
      case 'code':
        return Padding(
          padding: const EdgeInsets.fromLTRB(0, 8, 0, 10),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            decoration: BoxDecoration(
              color: p.field, borderRadius: BorderRadius.circular(10),
              border: Border.all(color: p.hairline, width: 0.6),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if ((b.meta['language'] as String?)?.isNotEmpty == true)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(b.meta['language'] as String,
                      style: QType.monoSmall.copyWith(color: p.accent)),
                ),
              SelectableText(b.text, style: QType.monoSmall.copyWith(color: p.label)),
            ]),
          ),
        );
      case 'math':
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: BoxDecoration(
              color: p.accentWash, borderRadius: BorderRadius.circular(10),
              border: Border.all(color: p.hairline, width: 0.6),
            ),
            child: Center(
              child: SelectableText(
                b.text.isEmpty ? '公式' : b.text,
                style: QType.body.copyWith(
                  color: p.label, fontFamily: 'monospace', fontStyle: FontStyle.italic, fontSize: 17),
              ),
            ),
          ),
        );
      case 'table':
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: _buildTable(b.text),
          ),
        );
      case 'image':
        final path = (b.meta['path'] as String?) ?? (b.meta['url'] as String?) ?? b.text;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: _buildImage(context, path, b.text, p),
        );
      case 'link':
        final url = (b.meta['url'] as String?) ?? '';
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: QPressable(
            p: p, borderRadius: BorderRadius.circular(10),
            onTap: () => onLinkTap?.call(url),
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              decoration: BoxDecoration(
                color: p.field, borderRadius: BorderRadius.circular(10),
                border: Border.all(color: p.hairline, width: 0.6),
              ),
              child: Row(children: [
                QIcon('link', size: 17, color: p.accent, strokeWidth: 1.9),
                const SizedBox(width: 10),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(b.text.isEmpty ? url : b.text, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: QType.subBold.copyWith(color: p.label)),
                  const SizedBox(height: 2),
                  Text(url, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: QType.sub.copyWith(color: p.label3, fontSize: 11.5)),
                ])),
                QIcon('arrowUpRight', size: 15, color: p.label3, strokeWidth: 2),
              ]),
            ),
          ),
        );
      case 'attachment':
        final path = (b.meta['path'] as String?) ?? '';
        final name = (b.meta['name'] as String?) ?? b.text;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: QPressable(
            p: p, borderRadius: BorderRadius.circular(10),
            onTap: () => onAttachmentTap?.call(path),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: p.field, borderRadius: BorderRadius.circular(10),
                border: Border.all(color: p.hairline, width: 0.6),
              ),
              child: Row(children: [
                QIcon('docText', size: 17, color: p.accent, strokeWidth: 1.9),
                const SizedBox(width: 10),
                Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: QType.subBold.copyWith(color: p.label))),
                QIcon('arrowUpRight', size: 15, color: p.label3, strokeWidth: 2),
              ]),
            ),
          ),
        );
      default:
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: inlineMarkdown(b.text, textStyle, p,
              onWikiTap: onWikiTap, onLinkTap: callback, wikiNames: wikiNames),
        );
    }
  }

  Widget _buildTable(String raw) {
    final rows = raw.split('\n').where((l) => l.trim().startsWith('|')).toList();
    final cells = rows.map((r) => r.trim().split('|').skip(1).takeWhile((_) => true).toList()
        .where((c) => c != '').toList()).toList();
    final data = cells.where((r) => !r.every((c) => RegExp(r'^[\s:-]+$').hasMatch(c))).toList();
    if (data.isEmpty) return const SizedBox();
    final cols = data.map((r) => r.length).reduce((a, b) => a > b ? a : b);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: p.hairlineStrong, width: 0.6),
      ),
      child: Table(
        defaultColumnWidth: const IntrinsicColumnWidth(),
        border: TableBorder.all(color: p.hairline, width: 0.5),
        children: [
          for (int r = 0; r < data.length; r++)
            TableRow(
              decoration: BoxDecoration(
                color: r == 0 ? p.accentWash : Colors.transparent,
              ),
              children: [
                for (int c = 0; c < cols; c++)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    child: Text(
                      c < data[r].length ? data[r][c].trim() : '',
                      style: QType.sub.copyWith(
                        color: r == 0 ? p.label : p.label2,
                        fontWeight: r == 0 ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildImage(BuildContext context, String path, String caption, QPalette p) {
    Widget image;
    if (path.startsWith('http://') || path.startsWith('https://')) {
      image = Image.network(
        path,
        cacheWidth: 1080,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => _imageError(p, path),
      );
    } else if (path.isNotEmpty && File(path).existsSync()) {
      image = Image.file(
        File(path),
        cacheWidth: 1080,
        fit: BoxFit.contain,
        errorBuilder: (_, __, ___) => _imageError(p, path),
      );
    } else {
      image = _imageError(p, path.isEmpty ? '未选择图片' : path);
    }
    return QPressable(
      p: p, borderRadius: BorderRadius.circular(10),
      onTap: () => showNoteImageViewer(context, path, caption, p),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Container(
          constraints: const BoxConstraints(maxHeight: 320),
          width: double.infinity,
          color: p.field,
          child: image,
        ),
      ),
    );
  }

  Widget _imageError(QPalette p, String label) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          QIcon('camera', size: 24, color: p.label3, strokeWidth: 1.6),
          const SizedBox(height: 8),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: QType.sub.copyWith(color: p.label3)),
        ]),
      );
}

/// 图片全屏缩放查看器：支持双指缩放与拖动、点击关闭。
Future<void> showNoteImageViewer(
  BuildContext context,
  String path,
  String caption,
  QPalette p,
) async {
  if (path.isEmpty) return;
  Widget child;
  if (path.startsWith('http://') || path.startsWith('https://')) {
    child = Image.network(path, errorBuilder: (_, __, ___) => ImageErrorFallback(p));
  } else {
    final f = File(path);
    child = f.existsSync() ? Image.file(f) : ImageErrorFallback(p);
  }
  await Navigator.of(context).push(
    PageRouteBuilder(
      opaque: false,
      pageBuilder: (_, __, ___) => Container(
        color: Colors.black.withOpacity(0.92),
        child: SafeArea(
        child: Stack(children: [
          Positioned.fill(
            child: InteractiveViewer(
              minScale: 0.4,
              maxScale: 4.0,
              child: Center(child: child),
            ),
          ),
          Positioned(
            top: 10, right: 10,
            child: QPressable(
              p: p, borderRadius: BorderRadius.circular(999),
              onTap: () => Navigator.pop(context),
              child: Container(
                width: 40, height: 40,
                decoration: BoxDecoration(color: Colors.white.withOpacity(0.16), shape: BoxShape.circle),
                child: Center(child: QIcon('xmark', size: 20, color: Colors.white, strokeWidth: 2)),
              ),
            ),
          ),
          if (caption.isNotEmpty)
            Positioned(
              left: 16, right: 16, bottom: 20,
              child: Text(caption, textAlign: TextAlign.center,
                  style: QType.sub.copyWith(color: Colors.white.withOpacity(0.8))),
            ),
        ]),
        ),
      ),
    ),
  );
}

class ImageErrorFallback extends StatelessWidget {
  final QPalette p;
  const ImageErrorFallback(this.p, {Key? key}) : super(key: key);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(32),
        child: QIcon('camera', size: 32, color: p.label3, strokeWidth: 1.5),
      );
}

/// 统一处理笔记中的链接 / 附件 / 双链点击。
class NoteLinkHandler {
  static Future<void> openUrl(String url, void Function(String) toast) async {
    if (!url.startsWith('http://') && !url.startsWith('https://')) {
      toast('不支持的链接格式');
      return;
    }
    final ok = await NotesMedia.openUrl(url);
    if (!ok) toast('无法打开链接');
  }

  static Future<void> openAttachment(String path, void Function(String) toast) async {
    if (path.isEmpty) {
      toast('附件路径为空');
      return;
    }
    final ok = await NotesMedia.openFile(path);
    if (!ok) toast('无法打开附件');
  }
}

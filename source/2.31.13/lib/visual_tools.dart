import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import 'glass.dart';
import 'icons.dart';
import 'registry.dart';
import 'theme.dart';
import 'widgets.dart';

/// 像素 / 拼豆等图像类工具共用的原生桥：选相册图片、保存生成的 PNG。
class VisualToolsBridge {
  static const MethodChannel _channel = MethodChannel('com.qinglight.qinglight/visualTools');

  static Future<Map<String, dynamic>?> pickImage() async {
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>('pickImage');
      if (res == null) return null;
      return res.map((k, v) => MapEntry(k.toString(), v));
    } catch (_) {
      return null;
    }
  }

  static Future<bool> savePng(Uint8List bytes, String name) async {
    try {
      final ok = await _channel.invokeMethod<bool>('savePng', {
        'bytes': bytes,
        'name': name,
      });
      return ok == true;
    } catch (_) {
      return false;
    }
  }
}

/// 拼豆色板：常见色号 + 中文色名 + 近似色值，用于把图片颜色量化成可做实物的豆子清单。
class BeadColor {
  final String code;
  final String name;
  final Color color;
  const BeadColor(this.code, this.name, this.color);

  String get hex =>
      '#${(color.value & 0xFFFFFF).toRadixString(16).toUpperCase().padLeft(6, '0')}';
}

class BeadPalette {
  static const List<BeadColor> colors = [
    BeadColor('A1', '纯白', Color(0xFFFFFFFF)),
    BeadColor('A2', '米白', Color(0xFFF5F0E1)),
    BeadColor('A3', '浅灰', Color(0xFFD9D9D9)),
    BeadColor('A4', '中灰', Color(0xFFA6A6A6)),
    BeadColor('A5', '深灰', Color(0xFF666666)),
    BeadColor('A6', '炭黑', Color(0xFF222222)),
    BeadColor('B1', '浅粉', Color(0xFFFFD6E0)),
    BeadColor('B2', '樱粉', Color(0xFFFFA6C1)),
    BeadColor('B3', '玫红', Color(0xFFE84A7F)),
    BeadColor('B4', '桃红', Color(0xFFD6336C)),
    BeadColor('B5', '珊瑚', Color(0xFFFF7F6B)),
    BeadColor('C1', '浅黄', Color(0xFFFFF3B0)),
    BeadColor('C2', '奶黄', Color(0xFFFFE066)),
    BeadColor('C3', '明黄', Color(0xFFFFD400)),
    BeadColor('C4', '橙黄', Color(0xFFFFAA00)),
    BeadColor('C5', '亮橙', Color(0xFFFF7A00)),
    BeadColor('C6', '橘红', Color(0xFFF2542D)),
    BeadColor('D1', '浅绿', Color(0xFFD8F3DC)),
    BeadColor('D2', '嫩绿', Color(0xFF95D5B2)),
    BeadColor('D3', '草绿', Color(0xFF52B788)),
    BeadColor('D4', '深绿', Color(0xFF2D6A4F)),
    BeadColor('D5', '墨绿', Color(0xFF1B4332)),
    BeadColor('E1', '浅蓝', Color(0xFFD6EFFF)),
    BeadColor('E2', '天蓝', Color(0xFF8ECAE6)),
    BeadColor('E3', '亮蓝', Color(0xFF3A86FF)),
    BeadColor('E4', '宝蓝', Color(0xFF1D4ED8)),
    BeadColor('E5', '藏蓝', Color(0xFF1E3A8A)),
    BeadColor('F1', '浅紫', Color(0xFFE9D8FD)),
    BeadColor('F2', '丁香紫', Color(0xFFB57EDC)),
    BeadColor('F3', '深紫', Color(0xFF7B2CBF)),
    BeadColor('G1', '浅肤', Color(0xFFFFE0C2)),
    BeadColor('G2', '肤色', Color(0xFFF1C27D)),
    BeadColor('G3', '浅棕', Color(0xFFB07D4F)),
    BeadColor('G4', '深棕', Color(0xFF6F4518)),
    BeadColor('G5', '咖啡', Color(0xFF4A2C16)),
    BeadColor('H1', '浅青', Color(0xFFCFFAFE)),
    BeadColor('H2', '湖青', Color(0xFF22D3EE)),
    BeadColor('H3', '深青', Color(0xFF0E7490)),
  ];

  /// 人眼加权色差，尽量挑视觉最接近的豆子色号。
  static int distance(Color a, Color b) {
    final dr = a.red - b.red;
    final dg = a.green - b.green;
    final db = a.blue - b.blue;
    return 2 * dr * dr + 4 * dg * dg + 3 * db * db;
  }

  static int nearestIndex(Color c) {
    var best = 0;
    var bestD = distance(c, colors[0].color);
    for (var i = 1; i < colors.length; i++) {
      final d = distance(c, colors[i].color);
      if (d < bestD) {
        bestD = d;
        best = i;
      }
    }
    return best;
  }

  static BeadColor nearest(Color c) => colors[nearestIndex(c)];

  /// 统计每个色号使用的豆子数量，按用量从多到少排序。
  static List<MapEntry<BeadColor, int>> tally(List<List<int>> indices) {
    final counts = <int, int>{};
    for (final row in indices) {
      for (final idx in row) {
        counts[idx] = (counts[idx] ?? 0) + 1;
      }
    }
    final entries = counts.entries
        .map((e) => MapEntry(colors[e.key], e.value))
        .toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return entries;
  }
}

/// 图像格化纯函数：按目标行列对 RGBA 原始像素取块内平均色。
class PixelGrid {
  /// bytes 为 ui.ImageByteFormat.rawRgba 的数据，宽高为原图像素尺寸。
  static List<List<Color>> sample(
    Uint8List bytes,
    int width,
    int height,
    int cols,
    int rows,
  ) {
    if (width <= 0 || height <= 0 || cols <= 0 || rows <= 0) return const [];
    final out = <List<Color>>[];
    for (int y = 0; y < rows; y++) {
      final y0 = (y * height) ~/ rows;
      final y1 = max(y0 + 1, ((y + 1) * height) ~/ rows);
      final stepY = max(1, (y1 - y0) ~/ 8);
      final row = <Color>[];
      for (int x = 0; x < cols; x++) {
        final x0 = (x * width) ~/ cols;
        final x1 = max(x0 + 1, ((x + 1) * width) ~/ cols);
        final stepX = max(1, (x1 - x0) ~/ 8);
        int r = 0, g = 0, b = 0, n = 0;
        for (int py = y0; py < y1; py += stepY) {
          for (int px = x0; px < x1; px += stepX) {
            final i = (py * width + px) * 4;
            if (i + 2 >= bytes.length) continue;
            r += bytes[i];
            g += bytes[i + 1];
            b += bytes[i + 2];
            n++;
          }
        }
        row.add(n == 0
            ? const Color(0xFF000000)
            : Color.fromRGBO((r / n).round(), (g / n).round(), (b / n).round(), 1));
      }
      out.add(row);
    }
    return out;
  }

  /// 把格化颜色画成最近邻放大、无抗锯齿的像素 PNG。
  static Future<Uint8List> renderPng(List<List<Color>> grid, int cellSize) async {
    final rows = grid.length;
    final cols = grid.isEmpty ? 0 : grid[0].length;
    final w = max(1, cols * cellSize);
    final h = max(1, rows * cellSize);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
        Paint()..color = const Color(0xFF10141C));
    for (int y = 0; y < rows; y++) {
      for (int x = 0; x < grid[y].length; x++) {
        canvas.drawRect(
          Rect.fromLTWH(x * cellSize.toDouble(), y * cellSize.toDouble(),
              cellSize.toDouble(), cellSize.toDouble()),
          Paint()..color = grid[y][x],
        );
      }
    }
    final image = await recorder.endRecording().toImage(w, h);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  }
}

/// 图片类工具通用状态：选图、解码、生成格化数据。
abstract class _ImageToolState<T extends StatefulWidget> extends State<T> {
  String? _imagePath;
  String? _imageName;
  int _srcWidth = 0;
  int _srcHeight = 0;
  List<List<Color>> _grid = const [];
  bool _busy = false;
  String? _error;

  ToolContext get ctx;
  QPalette get p => ctx.p;
  int get gridSize;

  Future<void> pickAndBuild() async {
    setState(() { _busy = true; _error = null; });
    final info = await VisualToolsBridge.pickImage();
    if (!mounted) return;
    if (info == null || info['path'] == null) {
      setState(() => _busy = false);
      return;
    }
    _imagePath = info['path'].toString();
    _imageName = info['name']?.toString();
    try {
      final bytes = await File(_imagePath!).readAsBytes();
      final image = await decodeImageFromList(bytes);
      if (!mounted) return;
      _srcWidth = image.width;
      _srcHeight = image.height;
      final longSide = max(image.width, image.height);
      final cols = image.width >= image.height
          ? gridSize
          : max(1, (gridSize * image.width / longSide).round());
      final rows = image.height > image.width
          ? gridSize
          : max(1, (gridSize * image.height / longSide).round());
      final raw = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (!mounted) return;
      if (raw == null) throw const FormatException('无法读取图片像素');
      _grid = PixelGrid.sample(
        raw.buffer.asUint8List(raw.offsetInBytes, raw.lengthInBytes),
        image.width, image.height, cols, rows,
      );
      setState(() => _busy = false);
      await buildResult();
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = '图片处理失败：${e.toString().replaceFirst('FormatException: ', '')}';
        });
      }
    }
  }

  Future<void> rebuildFromCurrent() async {
    if (_grid.isEmpty) return;
    setState(() { _busy = true; _error = null; });
    await buildResult();
    if (mounted) setState(() => _busy = false);
  }

  Future<void> buildResult();

  Widget buildPickerBlock(String title) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    FieldLabel('image', title, p: p, first: true),
    Group(p: p, bottomGap: 14, child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        QGlassButton('image', _imagePath == null ? '从相册选择图片' : '重新选择图片',
          p: p, solid: true, minWidth: 0, height: 42,
          onTap: _busy ? null : pickAndBuild),
        if (_imageName != null) ...[
          const SizedBox(height: 10),
          Text('$_imageName · $_srcWidth × $_srcHeight',
            style: QType.sub.copyWith(color: p.label2, fontSize: 12)),
        ],
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(_error!, style: QType.sub.copyWith(color: p.destructive, fontSize: 12)),
        ],
        if (_busy) ...[
          const SizedBox(height: 10),
          Row(children: [
            SizedBox(width: 14, height: 14,
              child: CircularProgressIndicator(strokeWidth: 2, color: p.accent)),
            const SizedBox(width: 8),
            Text('正在处理图片…', style: QType.sub.copyWith(color: p.label3, fontSize: 12)),
          ]),
        ],
      ]),
    )),
  ]);

  Widget sizeSelector(List<int> options, int current, ValueChanged<int> onPick) {
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (final n in options)
        QPressable(
          p: p, borderRadius: BorderRadius.circular(999),
          onTap: () => onPick(n),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
            decoration: BoxDecoration(
              color: current == n ? p.accentWash : p.field,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: current == n ? p.accentLine : p.hairline, width: 0.8),
            ),
            child: Text('$n 格', style: QType.sub.copyWith(
              color: current == n ? p.accent : p.label2, fontSize: 12)),
          ),
        ),
    ]);
  }
}

/// 像素转化：选一张图，按格数重采样成无抗锯齿的像素画，可直接保存到相册。
class PixelConvertPanel extends StatefulWidget {
  final ToolContext ctx;
  const PixelConvertPanel({Key? key, required this.ctx}) : super(key: key);
  @override
  State<PixelConvertPanel> createState() => _PixelConvertPanelState();
}

class _PixelConvertPanelState extends _ImageToolState<PixelConvertPanel> {
  int _size = 32;
  final int _cell = 10;
  Uint8List? _png;
  int _colors = 0;

  @override
  ToolContext get ctx => widget.ctx;
  @override
  int get gridSize => _size;

  @override
  Future<void> buildResult() async {
    if (_grid.isEmpty) return;
    final colors = <int>{};
    for (final row in _grid) {
      for (final c in row) colors.add(c.value);
    }
    _png = await PixelGrid.renderPng(_grid, _cell);
    if (!mounted) return;
    setState(() => _colors = colors.length);
  }

  Future<void> _save() async {
    final bytes = _png;
    if (bytes == null) return;
    final ok = await VisualToolsBridge.savePng(bytes, '轻light像素画.png');
    if (!mounted) return;
    ctx.onToast(ok ? '像素画已保存到相册' : '保存失败，请检查相册权限');
  }

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    buildPickerBlock('选一张图片转成像素画'),
    FieldLabel('grid', '像素格数（按长边）', p: p),
    Group(p: p, bottomGap: 14, child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: sizeSelector(const [16, 24, 32, 48, 64], _size, (n) async {
        if (n == _size) return;
        setState(() => _size = n);
        await rebuildFromCurrent();
      }),
    )),
    if (_png != null) ...[
      FieldLabel('drop', '像素效果预览', p: p),
      Group(p: p, bottomGap: 14, child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          Container(
            key: const ValueKey('pixel-preview'),
            constraints: const BoxConstraints(maxHeight: 320),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.memory(_png!, filterQuality: FilterQuality.none,
                width: _grid.isEmpty ? null : _grid[0].length * _cell.toDouble(),
                height: _grid.length * _cell.toDouble()),
            ),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: Text(
              '${_grid.isEmpty ? 0 : _grid[0].length} × ${_grid.length} 像素 · $_colors 种颜色',
              style: QType.sub.copyWith(color: p.label2, fontSize: 12))),
            QGlassButton('share', '保存到相册', p: p, minWidth: 0,
              height: 38, compact: true, onTap: _save),
          ]),
        ]),
      )),
    ] else if (_imagePath != null && !_busy)
      Text('已选图片，请调整格数或重新选择',
        style: QType.sub.copyWith(color: p.label3, fontSize: 12)),
  ]);
}

/// 拼豆转化：图片按格平均色映射到拼豆色板，输出带色号的图纸、用量清单与可保存图片。
class BeadConvertPanel extends StatefulWidget {
  final ToolContext ctx;
  const BeadConvertPanel({Key? key, required this.ctx}) : super(key: key);
  @override
  State<BeadConvertPanel> createState() => _BeadConvertPanelState();
}

class _BeadConvertPanelState extends _ImageToolState<BeadConvertPanel> {
  int _size = 24;
  List<List<int>> _indices = const [];
  Uint8List? _chartPng;
  final GlobalKey _chartKey = GlobalKey();

  @override
  ToolContext get ctx => widget.ctx;
  @override
  int get gridSize => _size;

  @override
  Future<void> buildResult() async {
    if (_grid.isEmpty) return;
    _indices = _grid
        .map((row) => row.map(BeadPalette.nearestIndex).toList())
        .toList();
    setState(() {});
    await Future<void>.delayed(const Duration(milliseconds: 60));
    if (!mounted) return;
    final ctx = _chartKey.currentContext;
    if (ctx == null) return;
    final boundary = ctx.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return;
    final image = await boundary.toImage(pixelRatio: 2.0);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    if (mounted && data != null) {
      setState(() => _chartPng = data.buffer.asUint8List());
    }
  }

  Future<void> _copyList() async {
    final tally = BeadPalette.tally(_indices);
    if (tally.isEmpty) return;
    final text = tally
        .map((e) => '${e.key.code} ${e.key.name} ${e.key.hex} × ${e.value} 颗')
        .join('\n');
    ctx.onToast('已复制拼豆色号清单');
    await Clipboard.setData(ClipboardData(text: text));
  }

  Future<void> _saveChart() async {
    final bytes = _chartPng;
    if (bytes == null) {
      ctx.onToast('图纸还在生成，请稍等');
      return;
    }
    final ok = await VisualToolsBridge.savePng(bytes, '轻light拼豆图纸.png');
    if (!mounted) return;
    ctx.onToast(ok ? '拼豆图纸已保存到相册' : '保存失败，请检查相册权限');
  }

  @override
  Widget build(BuildContext context) {
    final tally = _indices.isEmpty ? const <MapEntry<BeadColor, int>>[] : BeadPalette.tally(_indices);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    buildPickerBlock('选一张图片转成拼豆图纸'),
    FieldLabel('grid', '拼豆宽度（按原图比例自动算高度）', p: p),
    Group(p: p, bottomGap: 14, child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: sizeSelector(const [16, 24, 32, 40], _size, (n) async {
        if (n == _size) return;
        setState(() => _size = n);
        await rebuildFromCurrent();
      }),
    )),
    if (_indices.isNotEmpty) ...[
      FieldLabel('squares', '拼豆色号图纸', p: p),
      Group(p: p, bottomGap: 14, child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.all(12),
        child: RepaintBoundary(
          key: _chartKey,
          child: _BeadChart(indices: _indices),
        ),
      )),
      Row(children: [
        Expanded(child: Text(
          '共 ${_indices.isEmpty ? 0 : _indices[0].length} × ${_indices.length} 颗 · '
          '${tally.length} 种色号',
          style: QType.sub.copyWith(color: p.label2, fontSize: 12))),
        QGlassButton('share', '保存图纸', p: p, minWidth: 0,
          height: 38, compact: true, onTap: _saveChart),
      ]),
      const SizedBox(height: 14),
      FieldLabel('docText', '色号用量清单', p: p),
      Group(p: p, bottomGap: 16, child: Column(children: [
        for (final e in tally) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(children: [
              Container(width: 22, height: 22,
                decoration: BoxDecoration(
                  color: e.key.color, borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: p.hairlineStrong, width: 0.7))),
              const SizedBox(width: 10),
              SizedBox(width: 34, child: Text(e.key.code,
                style: QType.mono.copyWith(color: p.label, fontSize: 13))),
              Expanded(child: Text(e.key.name,
                style: QType.sub.copyWith(color: p.label2, fontSize: 12.5))),
              Text('× ${e.value}',
                style: QType.mono.copyWith(color: p.accent, fontSize: 13)),
            ]),
          ),
          if (e != tally.last) Divider(height: 1, color: p.hairline),
        ],
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
          child: QGlassButton('docOnDoc', '复制色号清单', p: p,
            minWidth: 0, height: 38, compact: true, onTap: _copyList),
        ),
      ])),
    ],
    ]);
  }
}

class _BeadChart extends StatelessWidget {
  final List<List<int>> indices;
  const _BeadChart({Key? key, required this.indices}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    const cell = 20.0;
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: const Color(0xFF141921),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final row in indices)
          Row(children: [
            for (final idx in row)
              Container(
                width: cell, height: cell,
                decoration: BoxDecoration(
                  color: BeadPalette.colors[idx].color,
                  border: Border.all(color: const Color(0x66FFFFFF), width: 0.4),
                ),
                alignment: Alignment.center,
                child: Text(
                  BeadPalette.colors[idx].code,
                  style: TextStyle(
                    fontSize: 7.5,
                    color: BeadPalette.colors[idx].color.computeLuminance() > 0.45
                        ? const Color(0xFF111111)
                        : const Color(0xFFFFFFFF),
                    fontWeight: FontWeight.w700),
                ),
              ),
          ]),
      ]),
    );
  }
}

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'align.dart';
import 'glass.dart';
import 'icons.dart';
import 'molecule.dart';
import 'store.dart';
import 'theme.dart';

/// 冲浪：极简手机浏览器。
/// 新标签页：上方动态水分子、中间偏上搜索栏、下方历史记录；
/// 浏览网页：顶部 SafeArea 之下留出可点击间距的单行地址栏（左返回 · 网址 · 右退回），
/// 网页铺满到底部，无搜索分类、标签数、菜单、收藏等干扰元素。
class SurfPage extends StatefulWidget {
  final QPalette p;
  final ValueChanged<bool> onBrowsingChanged;
  /// 离开冲浪页时暂停水分子动画，避免常驻挂载空转。
  final bool active;
  const SurfPage({
    Key? key,
    required this.p,
    required this.onBrowsingChanged,
    this.active = true,
  }) : super(key: key);

  @override
  State<SurfPage> createState() => SurfPageState();
}

class SurfPageState extends State<SurfPage> {
  final TextEditingController _addr = TextEditingController();
  WebViewController? _controller;
  String? _url;
  String? _finishedUrl;
  bool _loading = false;
  String _error = '';
  List<Map<String, String>> _history = [];

  /// 手机浏览器 UA：让站点返回移动版页面，而不是桌面版。
  static const String mobileUserAgent =
      'Mozilla/5.0 (Linux; Android 12; Pixel 6) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36';

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  void _loadHistory() {
    final raw = Store.get<dynamic>('surfHistory', []);
    if (raw is List) {
      _history = raw
          .whereType<Map>()
          .where((m) => m['url'] is String)
          .map((m) => {'url': m['url'] as String, 'title': (m['title'] as String?) ?? ''})
          .toList();
    }
  }

  void _saveHistory(String url) {
    final host = Uri.tryParse(url)?.host ?? url;
    _history = [
      {'url': url, 'title': host},
      ..._history.where((m) => m['url'] != url),
    ];
    if (_history.length > 10) _history = _history.sublist(0, 10);
    Store.set('surfHistory', _history);
  }

  void _clearHistory() {
    setState(() => _history = []);
    Store.set('surfHistory', []);
  }

  @override
  void dispose() {
    _addr.dispose();
    super.dispose();
  }

  /// 首次访问时才创建控制器；命令由官方插件排队，等原生视图创建后自动执行。
  WebViewController _ensureController() {
    final existing = _controller;
    if (existing != null) return existing;
    late final WebViewController c;
    c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setUserAgent(mobileUserAgent)
      ..setBackgroundColor(widget.p.bg)
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (request) {
          final uri = Uri.tryParse(request.url);
          if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
            widget.onBrowsingChanged(false);
            return NavigationDecision.prevent;
          }
          return NavigationDecision.navigate;
        },
        onPageStarted: (url) {
          _finishedUrl = null;
          _loading = true;
          if (mounted && _error.isNotEmpty) setState(() => _error = '');
        },
        onPageFinished: (url) {
          if (!mounted) return;
          setState(() {
            _url = url;
            _finishedUrl = url;
            _loading = false;
            _error = '';
            _addr.text = url;
          });
          _saveHistory(url);
        },
        onWebResourceError: (e) {
          if (!mounted) return;
          final target = _url;
          if (target == null || _finishedUrl == target) return;
          _checkAfterError(c, target);
        },
      ));
    _controller = c;
    return c;
  }

  /// 延迟核验：主框架已完成或页面已有正文且不是浏览器错误页，视为加载成功。
  Future<void> _checkAfterError(WebViewController c, String target) async {
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted || _url != target) return;
    if (_finishedUrl == target) {
      if (_error.isNotEmpty) setState(() => _error = '');
      return;
    }
    try {
      final res = await c.runJavaScriptReturningResult(
        'document.readyState + "|" + (document.body ? document.body.innerText.length : 0)',
      );
      final s = res.toString().replaceAll('"', '');
      final parts = s.split('|');
      final ready = parts.isNotEmpty ? parts.first : '';
      final len = parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0;
      if (ready == 'complete' && len > 40 && !s.contains('ERR_')) {
        if (mounted && _url == target) setState(() { _loading = false; _error = ''; });
        return;
      }
    } catch (_) {}
    if (mounted && _url == target) {
      setState(() {
        _loading = false;
        _error = '网页加载失败，请检查网络或换个网址重试';
      });
    }
  }

  String _normalize(String raw) {
    var s = raw.trim();
    if (s.isEmpty) return '';
    if (!RegExp(r'^https?://', caseSensitive: false).hasMatch(s)) {
      if (RegExp(r'^[\w-]+(\.[\w-]+)+(/\S*)?$').hasMatch(s)) {
        s = 'https://$s';
      } else {
        s = 'https://www.bing.com/search?q=${Uri.encodeComponent(s)}';
      }
    }
    return s;
  }

  void _go(String raw) {
    final url = _normalize(raw);
    if (url.isEmpty) return;
    setState(() {
      _addr.text = url;
      _url = url;
      _finishedUrl = null;
      _loading = true;
      _error = '';
    });
    _saveHistory(url);
    widget.onBrowsingChanged(true);
    final c = _ensureController();
    c.loadRequest(Uri.parse(url)).catchError((_) {
      if (mounted) setState(() => _error = '浏览器组件未能启动，请重试');
    });
  }

  void leave() {
    setState(() {
      _url = null;
      _finishedUrl = null;
      _loading = false;
      _error = '';
      _addr.clear();
    });
    widget.onBrowsingChanged(false);
  }

  bool get isBrowsing => _url != null;

  bool handleBack() {
    if (_url == null) return false;
    leave();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return QAlign.scope(child: _url != null ? _browseView() : _homeView());
  }

  /// 新标签页：上水分子 → 中间偏上搜索栏 → 下方历史记录。
  Widget _homeView() {
    final p = widget.p;
    final bottom = MediaQuery.of(context).padding.bottom + 104;
    return Column(children: [
      // 上方区域居中承载水分子，搜索栏落在中间偏上，历史记录在下
      Expanded(
        flex: 3,
        child: Center(
          child: QWaterMolecule(
            key: const ValueKey('surf-water-molecule'),
            size: 100, p: p, active: widget.active,
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 22),
        child: Container(
          height: 54,
          padding: const EdgeInsets.fromLTRB(18, 0, 8, 0),
          decoration: BoxDecoration(
            color: p.dark ? Colors.white.withOpacity(0.075) : Colors.white.withOpacity(0.84),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: p.hairline, width: 0.7),
            boxShadow: [BoxShadow(color: Colors.black.withOpacity(p.dark ? 0.22 : 0.06),
              blurRadius: 20, offset: const Offset(0, 8))],
          ),
          child: Row(children: [
            QIcon('search', size: 19, color: p.label3, strokeWidth: 2),
            const SizedBox(width: 10),
            Expanded(child: TextField(
              controller: _addr,
              onSubmitted: _go,
              textInputAction: TextInputAction.go,
              style: QType.body.copyWith(color: p.label, fontSize: 15),
              cursorColor: p.accent,
              decoration: InputDecoration(
                isDense: true, contentPadding: EdgeInsets.zero,
                border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none,
                hintText: '搜索或输入网址',
                hintStyle: QType.body.copyWith(color: p.label3, fontSize: 15, fontWeight: FontWeight.w400),
              ),
            )),
            QPressable(p: p, borderRadius: BorderRadius.circular(999),
              onTap: () => _go(_addr.text),
              child: SizedBox(width: 40, height: 40,
                child: Center(child: QIcon('arrowUpRight', size: 19, color: p.accent, strokeWidth: 2.2)))),
          ]),
        ),
      ),
      const SizedBox(height: 22),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Row(children: [
          Expanded(child: QAlign.text('历史记录',
            style: QType.subBold.copyWith(color: p.label2))),
          if (_history.isNotEmpty)
            QPressable(p: p, borderRadius: BorderRadius.circular(999),
              onTap: _clearHistory,
              child: Padding(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: QAlign.text('清空', style: QType.sub.copyWith(color: p.accent)))),
        ]),
      ),
      const SizedBox(height: 8),
      Expanded(flex: 4, child: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, bottom),
        child: _history.isEmpty
            ? Center(child: QAlign.text('暂无记录', style: QType.sub.copyWith(color: p.label3)))
            : ListView.separated(
                itemCount: _history.length,
                separatorBuilder: (_, __) => Divider(height: 0.5, thickness: 0.5, color: p.hairline),
                itemBuilder: (_, i) {
                  final item = _history[i];
                  return QPressable(
                    p: p, borderRadius: BorderRadius.circular(10),
                    onTap: () => _go(item['url']!),
                    child: SizedBox(height: 48, child: Center(child: Row(children: [
                      QIcon('link', size: 16, color: p.label3, strokeWidth: 1.9),
                      const SizedBox(width: 10),
                      Expanded(child: QAlign.text(item['title'] ?? item['url']!,
                        maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: QType.body.copyWith(color: p.label, fontSize: 14))),
                    ]))),
                  );
                },
              ),
      )),
    ]);
  }

  /// 浏览网页：SafeArea 之下留 6px 间距的单行地址栏，保证可点击、不贴顶。
  Widget _browseView() {
    final p = widget.p;
    return QAlign.scope(
      child: Column(children: [
        SafeArea(top: true, bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
            child: _addressBar(p),
          ),
        ),
        if (_loading)
          SizedBox(height: 2, child: LinearProgressIndicator(
            minHeight: 2, color: p.accent, backgroundColor: p.accent.withOpacity(0.10),
          )),
        if (_error.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Row(children: [
              Expanded(child: QAlign.text(_error, style: QType.sub.copyWith(color: p.destructive))),
              const SizedBox(width: 8),
              QPressable(p: p, borderRadius: BorderRadius.circular(999),
                onTap: () => _go(_addr.text),
                child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: QAlign.text('重试', style: QType.sub.copyWith(color: p.accent, fontWeight: FontWeight.w500)))),
            ]),
          ),
        Expanded(child: _controller != null
            ? RepaintBoundary(child: WebViewWidget(controller: _controller!))
            : const SizedBox.expand()),
      ]),
    );
  }

  Future<void> _backOrLeave() async {
    final c = _controller;
    if (c != null) {
      try {
        if (await c.canGoBack()) {
          await c.goBack();
          return;
        }
      } catch (_) {}
    }
    leave();
  }

  Widget _addressBar(QPalette p) {
    return Container(
      height: 44,
      padding: const EdgeInsets.fromLTRB(6, 0, 6, 0),
      decoration: BoxDecoration(
        color: p.dark ? Colors.white.withOpacity(0.08) : Colors.white.withOpacity(0.82),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: p.hairline, width: 0.5),
      ),
      child: Row(children: [
        QPressable(p: p, borderRadius: BorderRadius.circular(999),
          onTap: _backOrLeave,
          child: SizedBox(width: 34, height: 34,
            child: Center(child: QIcon('chevLeft', size: 19, color: p.label, strokeWidth: 2.1)))),
        const SizedBox(width: 4),
        Expanded(child: TextField(
          controller: _addr,
          onSubmitted: _go,
          style: QType.body.copyWith(color: p.label, fontSize: 14),
          cursorColor: p.accent,
          decoration: InputDecoration(
            isDense: true, contentPadding: EdgeInsets.zero,
            border: InputBorder.none, enabledBorder: InputBorder.none, focusedBorder: InputBorder.none,
            hintText: '搜索或输入网址',
            hintStyle: QType.body.copyWith(color: p.label3, fontSize: 14, fontWeight: FontWeight.w400),
          ),
        )),
        QPressable(p: p, borderRadius: BorderRadius.circular(999),
          onTap: leave,
          child: SizedBox(width: 34, height: 34,
            child: Center(child: QIcon('xmark', size: 17, color: p.label, strokeWidth: 2.1)))),
      ]),
    );
  }
}

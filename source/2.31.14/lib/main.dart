import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'accent_picker.dart';
import 'account.dart';
import 'chrono_service.dart';
import 'pomodoro.dart';
import 'account_page.dart';
import 'align.dart';
import 'brand_backdrop.dart';
import 'glass.dart';
import 'grid_bg.dart';
import 'icons.dart';
import 'layout.dart';
import 'motion.dart';
import 'nav_bar.dart';
import 'panels.dart';
import 'recent.dart';
import 'registry.dart';
import 'scanner.dart';
import 'settings_page.dart';
import 'store.dart';
import 'surf.dart';
import 'theme.dart';
import 'tool_bundle.dart';
import 'tools.dart';
import 'update.dart';
import 'update_dialog.dart';
import 'version.dart';
import 'widgets.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Store.init();
  await AccountStore.init();
  ChronoService.instance.init();
  PomodoroService.instance.init();
  registerBuiltInTools(toolRegistry);
  QMotion.reduce.value = Store.get('reduce', false);
  runApp(const QingLightApp());
}

/// 滚动到边缘的发光颜色跟随主题色，不再出现系统默认青色。
class QScrollBehavior extends ScrollBehavior {
  final Color accent;
  const QScrollBehavior(this.accent);
  @override
  Widget buildOverscrollIndicator(BuildContext context, Widget child, ScrollableDetails details) {
    return GlowingOverscrollIndicator(color: accent, axisDirection: details.direction, child: child);
  }
}

class QingLightApp extends StatefulWidget {
  const QingLightApp({Key? key}) : super(key: key);
  @override
  State<QingLightApp> createState() => _QingLightAppState();
}

class _QingLightAppState extends State<QingLightApp> with WidgetsBindingObserver {
  String _page = 'tools';
  bool _surfBrowsing = false;
  int _slideDir = 1;
  int _darkMode = 0; // 0 跟随系统 / 1 浅色 / 2 深色
  bool _reduce = false;
  String _layout = layoutGrid;
  String _gridAlign = gridAlignCenter;
  /// 分类内长按拖动生成的自定义工具顺序（全局 id 列表）。
  List<String> _toolOrder = [];
  /// 分类滚动锚点：快捷目录点击后据此平滑定位到对应分组。
  final Map<String, GlobalKey> _groupAnchors = {};
  final Map<String, GlobalKey> _sheetGroupAnchors = {};
  /// 「快捷目录」全量索引弹层：不打字也能一键直达任意分类与工具。
  bool _quickCatalog = false;
  String? _quickGroup;
  String _accentId = 'auto';
  int? _bgColor;
  int _buttonColor = 0xFFFF9F4A;
  bool _layoutPicker = false;
  bool _accentPicker = false;
  bool _submenuOpen = false;
  /// 工具分类「更多」自绘模态层所在分组；null 表示关闭
  String? _groupSheet;
  UpdateInfo? _updateInfo;
  double _updateProgress = 0;
  List<UpdateSpeedProbe>? _updateProbes;
  String _updateSourceLabel = '';
  String _updateSwitchHint = '';
  int _updateBps = 0;
  int _updateReceived = 0;
  int _updateTotal = 0;
  bool _updating = false;
  bool _updatePrompted = false;
  /// 更新弹窗全局互斥锁：连点「检查更新」或启动自动检测同时触发时只保留一个弹窗。
  bool _updateDialogOpen = false;
  final ValueNotifier<String> _updatePhase = ValueNotifier('checking');
  UpdateCheckResult? _updateCheckResult;
  int _lastBackTap = 0;
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  final GlobalKey<SurfPageState> _surfKey = GlobalKey<SurfPageState>();
  final GlobalKey<QNavBarState> _navBarKey = GlobalKey<QNavBarState>();
  QToolSpec? _sheetTool;
  bool Function()? _toolBackHandler;
  String _sheetSeed = '';
  String? _toast;
  String? _toastActionText;
  VoidCallback? _toastAction;
  String? _topToast;
  bool _topToastError = false;
  List<Map<String, dynamic>>? _undoLog;
  final TextEditingController _instant = TextEditingController();
  final TextEditingController _search = TextEditingController();
  List<Map<String, dynamic>> _log = [];

  // 不能在此处用 MediaQuery.of(context)：build 位于 MaterialApp 之外，
  // 否则首帧会抛 "No MediaQuery widget ancestor found" 导致灰屏。
  bool get _dark => _darkMode == 2 ||
      (_darkMode == 0 && WidgetsBinding.instance.window.platformBrightness == Brightness.dark);
  QPalette? _paletteCache;
  String? _paletteKey;
  QPalette get p {
    final key = '$_dark|$_accentId|$_bgColor|$_buttonColor';
    if (_paletteCache != null && _paletteKey == key) return _paletteCache!;
    _paletteKey = key;
    return _paletteCache = (_accentId == 'custom' || Q_COLOR_SCHEMES.any((s) => s.id == _accentId))
        ? QPalette.fromColors(_dark, _bgColor, _buttonColor)
        : QPalette.fromAccent(_dark, qAccentById(_accentId));
  }
  double get _bottomInset => MediaQueryData.fromWindow(WidgetsBinding.instance.window).padding.bottom;
  double get _contentBottom => 150 + _bottomInset;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (toolRegistry.all.isEmpty) registerBuiltInTools(toolRegistry);
    final legacyDark = Store.get<bool?>('dark', null);
    _darkMode = Store.get<int?>('darkMode', null) ?? (legacyDark == null ? 0 : (legacyDark ? 2 : 1));
    _reduce = Store.get('reduce', false);
    QMotion.reduce.value = _reduce;
    _layout = Store.get('layout', layoutGrid);
    _gridAlign = Store.get('gridAlign', gridAlignCenter);
    final order = Store.get<dynamic>('toolOrder', []);
    if (order is List) _toolOrder = order.whereType<String>().toList();
    for (final g in toolRegistry.groups) {
      _groupAnchors.putIfAbsent(g, () => GlobalKey());
      _sheetGroupAnchors.putIfAbsent(g, () => GlobalKey());
    }
    _accentId = Store.get('accent', 'auto');
    _bgColor = Store.get<int?>('bgColor', null);
    _buttonColor = Store.get('buttonColor', 0xFFFF9F4A);
    _loadLog();
    ChronoService.instance.onMessage = (msg) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showTopToast(msg);
      });
    };
    ChronoService.instance.coarseRevision.addListener(_onChronoChanged);
    PomodoroService.instance.coarseRevision.addListener(_onChronoChanged);
    PomodoroService.instance.onMessage = (msg) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showTopToast(msg);
      });
    };
    // 首帧后再发起网络检查，发现新版本由用户决定是否更新。
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkUpdateOnLaunch());
  }

  void _onChronoChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _retryTimer?.cancel();
    if (_retryCompleter != null && !_retryCompleter!.isCompleted) {
      _retryCompleter!.complete();
    }
    ChronoService.instance.coarseRevision.removeListener(_onChronoChanged);
    ChronoService.instance.onMessage = null;
    WidgetsBinding.instance.removeObserver(this);
    _updatePhase.dispose();
    _instant.dispose();
    _search.dispose();
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() {
    if (_darkMode == 0 && mounted) setState(() {});
  }

  void _loadLog() {
    final raw = Store.get<dynamic>('log', []);
    if (raw is List) {
      _log = raw.whereType<Map<String, dynamic>>().toList();
    } else if (raw is String) {
      try {
        final d = jsonDecode(raw);
        if (d is List) _log = d.whereType<Map<String, dynamic>>().toList();
      } catch (_) {}
    }
  }

  void _clearLog() {
    // 先留一份快照：清除动作依旧立即生效，但误触时可在提示条里直接撤销
    final previous = List<Map<String, dynamic>>.from(_log);
    setState(() {
      _log = [];
      _undoLog = previous.isNotEmpty ? previous : null;
    });
    Store.set('log', []);
    if (previous.isEmpty) {
      _showToast('还没有使用记录');
    } else {
      _showToast('已清除使用记录', actionText: '撤销', onAction: () {
        final restored = _undoLog;
        if (restored == null) return;
        setState(() => _log = restored);
        Store.set('log', restored);
        _undoLog = null;
        _showToast('已恢复使用记录');
      });
    }
  }

  void _openTool(String id, [String seed = '']) {
    // 记录与打开工具合并为一次根状态提交，避免连续两次全树 build
    final next = <Map<String, dynamic>>[
      {'id': id, 'at': DateTime.now().millisecondsSinceEpoch},
      ..._log.where((item) => item['id'] != id),
    ];
    if (next.length > 20) next.removeRange(20, next.length);
    _log = next;
    Store.set('log', next);
    setState(() {
      _sheetTool = toolRegistry.byId(id);
      _sheetSeed = seed;
    });
  }

  static const _order = ['tools', 'recent', 'search', 'surf', 'settings', 'account'];

  void _switchPage(String page) {
    if (_page == page) return;
    // 切页时收起软键盘，避免键盘滞留在目标页面上遮住内容
    FocusManager.instance.primaryFocus?.unfocus();
    final from = _order.indexOf(_page);
    final to = _order.indexOf(page);
    setState(() {
      _slideDir = to >= from ? 1 : -1;
      _page = page;
      _surfBrowsing = page == 'surf' && (_surfKey.currentState?.isBrowsing ?? false);
    });
  }

  /// 系统返回键逐层回退：更新层 → 工具页 → 弹层 → 子节点 → 冲浪网页 → 主界面 → 顶部胶囊提示 → 二次确认退出。
  /// 注意：WillPopScope 必须位于 MaterialApp 之内，才能把回调注册到根路由；
  /// 放在 MaterialApp 之外时 ModalRoute.of(context) 为 null，返回键会直接退出应用。
  Future<bool> _handlePop() async {
    if (_updateInfo != null) {
      if (_updating) {
        _showTopToast('正在下载更新，请稍候');
      } else {
        setState(() => _updateInfo = null);
      }
      return false;
    }
    if (_quickCatalog) {
      setState(() => _quickCatalog = false);
      return false;
    }
    if (_groupSheet != null) {
      setState(() => _groupSheet = null);
      return false;
    }
    if (_sheetTool != null) {
      // 先询问当前工具是否有内部层级要返回（如随手记编辑器 → 随手记首页）
      if (_toolBackHandler != null && _toolBackHandler!()) {
        return false;
      }
      setState(() => _sheetTool = null);
      return false;
    }
    if (_layoutPicker) {
      setState(() => _layoutPicker = false);
      return false;
    }
    if (_accentPicker) {
      setState(() => _accentPicker = false);
      return false;
    }
    if (_submenuOpen) {
      setState(() => _submenuOpen = false);
      return false;
    }
    if (_page == 'surf' && (_surfKey.currentState?.handleBack() ?? false)) {
      return false;
    }
    if (_page != 'tools') {
      _switchPage('tools');
      return false;
    }
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - _lastBackTap < 2200) {
      return true;
    }
    _lastBackTap = now;
    setState(() => _topToast = '再次返回将退出轻light');
    return false;
  }

  void _showToast(String text, {String? actionText, VoidCallback? onAction}) => setState(() {
    _toast = text;
    _toastActionText = actionText;
    _toastAction = onAction;
  });
  void _showTopToast(String text, {bool error = false}) =>
      setState(() { _topToast = text; _topToastError = error; });

  Future<void> _copy(String text) async {
    if (text.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    _showToast('已复制到剪贴板');
  }

  /// 每次打开软件自动检测是否有新版本；有则弹窗显示更新内容，
  /// 由用户选择「立即更新」或「稍后更新」。本次启动只提示一次。
  ///
  /// 冷启动时手机网络 / DNS 往往还没就绪，单次检测很容易失败，所以这里做
  /// 多轮短间隔重试；任意页面（首页 / 设置 / 冲浪 / 工具页）都会弹出弹窗。
  Future<void> _checkUpdateOnLaunch() async {
    if (_updatePrompted || _updating || _updateDialogOpen) return;
    _updatePrompted = true; // 先占位，避免重复触发
    for (var round = 0; round < 4; round++) {
      if (!mounted) return;
      if (round > 0) {
        // 间隔递增：0.7s / 1.4s / 2.1s，等网络就绪
        await _retryDelay(Duration(milliseconds: 700 * round));
        if (!mounted) return;
      }
      final res = await UpdateChecker.checkDetailed(retries: 0);
      if (!mounted) return;
      if (res.failed) continue; // 网络还没好，下一轮再试
      final info = res.info;
      if (info == null) return; // 已是最新版本
      final ok = await _showUpdateDialog(info);
      if (ok == true && mounted) await _downloadAndInstall(info);
      return;
    }
    if (!mounted) return;
    _updatePrompted = false; // 允许回到前台或手动检查时再次触发
    // 检测失败时给一次轻提示，避免用户以为“根本没在检测更新”
    _showTopToast('检查更新失败，可在设置里手动检查', error: true);
  }

  Completer<void>? _retryCompleter;
  Timer? _retryTimer;

  /// 可取消的延迟：dispose 时取消，避免留下悬挂 Timer。
  Future<void> _retryDelay(Duration d) {
    _retryCompleter = Completer<void>();
    _retryTimer = Timer(d, () {
      if (_retryCompleter != null && !_retryCompleter!.isCompleted) {
        _retryCompleter!.complete();
      }
    });
    return _retryCompleter!.future;
  }

  /// 弹更新选择框：必须使用 MaterialApp 之内的 context（navigatorKey），
  /// 否则 showDialog 找不到 MaterialLocalizations/Navigator 会直接抛异常，
  /// 弹窗永远不出现（此前“自动检测不到新版本”的根因）。
  /// 若此时导航树还没建好，短暂等待后再弹，避免静默丢掉弹窗。
  Future<bool?> _showUpdateDialog(UpdateInfo info) async {
    for (var i = 0; i < 40; i++) {
      final navCtx = _navigatorKey.currentContext;
      if (navCtx != null && mounted) {
        if (_updateDialogOpen) return null;
        _updateDialogOpen = true;
        try {
          return await showUpdateChoiceDialog(navCtx, info: info, p: p);
        } finally {
          _updateDialogOpen = false;
        }
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    return null;
  }

  /// 应用回到前台时再次检查是否有新版本（本次启动已确认过则跳过）。
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed && !_updatePrompted && !_updating) {
      _checkUpdateOnLaunch();
    }
  }

  /// 下载并拉起安装：直接复用已经检测到的版本信息，
  /// 不再重复请求一次 version.json（此前点「立即更新」后还要白等一轮检测）。
  Future<void> _downloadAndInstall(UpdateInfo info) async {
    if (_updating) return;
    setState(() {
      _updating = true;
      _updateProgress = 0;
      _updateInfo = info;
      _updateProbes = const [];
      _updateSourceLabel = '正在测试下载源速度…';
      _updateSwitchHint = '';
      _updateBps = 0;
      _updateReceived = 0;
      _updateTotal = 0;
    });
    // 逐级验证：先单独、充分测已知最快源，通过就直接下载，不测慢源；
    // 只有最快源不可用才测其余备用源，逐级降级，最后 Pages 兜底。
    final probes = await UpdateChecker.probeSources(info);
    if (!mounted) return;
    final usable = probes.where((e) => e.ok).toList();
    setState(() {
      _updateProbes = probes;
      _updateSourceLabel = usable.isEmpty
          ? '测速完成，开始下载…'
          : '已选 ${usable.first.name}（${usable.first.speedLabel}）';
    });
    final dl = await UpdateChecker.download(
      info,
      probes: probes,
      onProgress: (v) {
        if (mounted) setState(() => _updateProgress = v.clamp(0.0, 1.0));
      },
      onStats: ({int received = 0, int total = 0, int bps = 0}) {
        if (!mounted) return;
        setState(() {
          if (received > 0) _updateReceived = received;
          if (total > 0) _updateTotal = total;
          if (bps > 0) _updateBps = bps;
        });
      },
      onStatus: (kind, data) {
        if (!mounted) return;
        setState(() {
          if (kind == 'source') {
            _updateSourceLabel = '正在使用 ${data['name']}';
            _updateSwitchHint = '';
          } else if (kind == 'switch') {
            _updateSwitchHint = (data['reason'] as String?) ?? '当前源响应慢，正在切换…';
          }
        });
      },
    );
    if (!mounted) return;
    if (!dl.ok) {
      setState(() {
        _updating = false;
        _updateInfo = null;
        _updateProbes = null;
      });
      _showToast('下载失败：${dl.error ?? '请检查网络后重试'}');
      return;
    }
    setState(() => _updateProgress = 1);
    final installed = await UpdateChecker.install(dl.path!);
    if (!mounted) return;
    setState(() {
      _updating = false;
      _updateInfo = null;
      _updateProbes = null;
    });
    if (!installed) {
      _showToast('无法调起安装，请在设置中允许「安装未知应用」后到应用更新目录手动安装');
    }
  }

  /// 设置页「检查更新」：点击立刻弹出唯一的「正在检查更新」弹窗，
  /// 检测完毕在原弹窗内切换为「发现新版本 / 已是最新版本 / 检查更新失败」。
  /// 连点多次、或启动自动检测同时命中，都只会存在一个弹窗。
  Future<void> _checkUpdate() async {
    if (_updating || _updateDialogOpen) return;
    _updateDialogOpen = true;
    try {
      BuildContext? navCtx;
      for (var i = 0; i < 40 && navCtx == null && mounted; i++) {
        navCtx = _navigatorKey.currentContext;
        if (navCtx == null) await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      if (navCtx == null || !mounted) return;
      final ctx = navCtx;
      _updatePhase.value = 'checking';
      _updateCheckResult = null;
      // 先弹检测中弹窗，再发起网络检查，用户点击后无需干等
      final dialogFuture = showDialog<bool>(
        context: ctx,
        barrierDismissible: false,
        barrierColor: Colors.black.withOpacity(0.72),
        builder: (_) => ValueListenableBuilder<String>(
          valueListenable: _updatePhase,
          builder: (_, phase, __) => UpdateStatusDialog(
            p: p,
            phase: phase,
            info: _updateCheckResult?.info,
            error: _updateCheckResult?.error,
            onUpdate: () => Navigator.of(ctx).pop(true),
            onLater: () => Navigator.of(ctx).pop(false),
            onClose: () => Navigator.of(ctx).pop(false),
            onRetry: () {
              Navigator.of(ctx).pop(false);
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) _checkUpdate();
              });
            },
          ),
        ),
      );
      UpdateCheckResult res;
      try {
        res = await UpdateChecker.checkDetailed();
      } catch (e) {
        res = UpdateCheckResult(error: '$e');
      }
      if (!mounted) return;
      _updateCheckResult = res;
      if (res.info != null) _updatePrompted = true;
      _updatePhase.value = res.failed
          ? 'failed'
          : (res.info == null ? 'latest' : 'found');
      final ok = await dialogFuture;
      if (ok == true && res.info != null && mounted) {
        await _downloadAndInstall(res.info!);
      }
    } finally {
      _updateDialogOpen = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: QMotion.reduce,
      builder: (context, _, __) => QFlowDriver(child: _buildApp()),
    );
  }

  Widget _buildApp() {
    final pal = p;
    final overlay = _dark
        ? SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent, systemNavigationBarColor: pal.bg)
        : SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent, systemNavigationBarColor: pal.bg);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlay,
      child: MaterialApp(
            debugShowCheckedModeBanner: false,
            navigatorKey: _navigatorKey,
            // 固定中文界面：文字选择菜单显示「剪切/复制/粘贴」，不再是英文
            locale: const Locale('zh', 'CN'),
            supportedLocales: const [Locale('zh', 'CN')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            // 放在 MaterialApp.builder 内，覆盖 MaterialApp 自带的默认 ScrollBehavior；
            // 固定排版比例，避免系统字体放大把设计稿撑散
            builder: (context, child) => ScrollConfiguration(
              behavior: QScrollBehavior(pal.accent),
              child: MediaQuery(
                data: MediaQuery.of(context).copyWith(textScaleFactor: 1.0),
                child: child!,
              ),
            ),
            theme: ThemeData(
              useMaterial3: false,
              brightness: _dark ? Brightness.dark : Brightness.light,
              scaffoldBackgroundColor: pal.bg,
              colorScheme: ColorScheme.fromSwatch(
                primarySwatch: Colors.blue,
                brightness: _dark ? Brightness.dark : Brightness.light,
              ).copyWith(primary: pal.accent),
              textTheme: TextTheme(bodyMedium: QType.body.copyWith(color: pal.label)),
              textSelectionTheme: TextSelectionThemeData(cursorColor: pal.accent, selectionColor: pal.accentWash),
            ),
            home: WillPopScope(
              onWillPop: _handlePop,
              child: Scaffold(
              backgroundColor: pal.bg,
              // 键盘弹出时覆盖底部导航栏，导航栏不跟随键盘上移
              resizeToAvoidBottomInset: false,
              body: Stack(children: [
                Positioned.fill(child: KeyedSubtree(
                  key: const ValueKey('settings-backdrop-image'),
                  child: QGridBackground(
                    p: pal,
                    paused: _sheetTool != null || _layoutPicker || _accentPicker ||
                        (_page == 'surf' && _surfBrowsing),
                  ),
                )),
                // 2.31.13：设置页蒙版只压全局背景、覆盖整屏（含顶栏），
                // 绝不在设置页内部再铺第二套背景，消除两个标题与两个背景的叠层。
                if (_page == 'settings')
                  Positioned.fill(child: ColoredBox(
                    key: const ValueKey('settings-backdrop-veil'),
                    color: pal.dark ? const Color(0x990B0D12) : const Color(0xA6FFFFFF),
                  )),
                // 夜空山景原图已统一由 QGridBackground 绘制，覆盖首页与所有工具页。
                // 冲浪页常驻挂载：切页不销毁 WebView，再次进入瞬间可见
                Positioned.fill(
                  child: Offstage(
                    offstage: _page != 'surf',
                    child: _surfHolder(pal),
                  ),
                ),
                Column(children: [
                  // 设置页自带 Telegram 式唯一标题栏，外层不再重复渲染标题与背景
                  if (_page != 'settings' && !(_page == 'surf' && _surfBrowsing))
                    SafeArea(top: true, bottom: false,
                      // 独立重绘边界：页面内虚化层绝不会把顶部标题一起糊掉
                      child: RepaintBoundary(child: _navBar(pal))),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: QMotion.ms(90),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, anim) => FadeTransition(
                            opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
                            child: SlideTransition(
                              position: Tween<Offset>(
                                begin: Offset(_slideDir * 0.035, 0),
                                end: Offset.zero,
                              ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic)),
                              child: child,
                            ),
                          ),
                      child: RepaintBoundary(
                        key: ValueKey('page-boundary-$_page'),
                        child: _pageView(pal),
                      ),
                    ),
                  ),
                ]),
                // 悬浮玻璃导航栏：浏览网页时隐藏，让手机浏览器铺满整屏
                if (_page != 'surf' || !_surfBrowsing)
                  Positioned(
                    left: 0, right: 0, bottom: 0,
                    child: QNavBar(
                      key: _navBarKey,
                      page: _page, p: pal, bottomInset: _bottomInset,
                      onSelect: _switchPage,
                      onSubmenuChanged: (open) => setState(() => _submenuOpen = open),
                    ),
                  ),
                // 全屏透明监听位于导航栏之上、弹层之下：透明穿透不挡任何点击，
                // 同时保证黄球按下时就在命中链中，手指移到屏幕任意高度只跟 X 轴不断续；
                // 子菜单展开时点其他位置也自动收回。
                Positioned.fill(
                  child: Listener(
                    behavior: HitTestBehavior.translucent,
                    onPointerDown: (e) {
                      if (!_submenuOpen) return;
                      if (_navBarKey.currentState?.isInsideNavZone(e.localPosition.dy) ?? false) {
                        return;
                      }
                      _navBarKey.currentState?.closeSubmenu();
                    },
                    onPointerMove: (e) {
                      if (_navBarKey.currentState?.isSpotGesture ?? false) {
                        _navBarKey.currentState?.handleFullScreenMove(e.localPosition.dx);
                      }
                    },
                    onPointerUp: (e) {
                      if (_navBarKey.currentState?.isSpotGesture ?? false) {
                        _navBarKey.currentState?.handleFullScreenUp();
                      }
                    },
                    onPointerCancel: (e) {
                      if (_navBarKey.currentState?.isSpotGesture ?? false) {
                        _navBarKey.currentState?.handleFullScreenCancel();
                      }
                    },
                  ),
                ),
                if (_sheetTool != null)
                  ToolSheet(
                    tool: _sheetTool!,
                    seed: _sheetSeed,
                    p: pal,
                    onToast: _showToast,
                    onBackHandlerChanged: (h) => _toolBackHandler = h,
                    onClose: () {
                      _toolBackHandler = null;
                      setState(() => _sheetTool = null);
                    },
                  ),
                if (_groupSheet != null) _groupSheetLayer(pal),
                if (_quickCatalog) _quickCatalogLayer(pal),
                if (_toast != null)
                  QToast(_toast!, key: ValueKey('toast-$_toast-$_toastActionText'), p: pal,
                    bottomOffset: _surfBrowsing ? 24 : 176,
                    actionText: _toastActionText, onAction: _toastAction,
                    onDone: () => setState(() {
                      _toast = null;
                      _toastActionText = null;
                      _toastAction = null;
                    })),
                if (_topToast != null)
                  QToast(_topToast!, key: ValueKey('top-toast-$_topToast-$_topToastError'), p: pal, top: true,
                    icon: _topToastError ? 'infoCircle' : null,
                    iconColor: _topToastError ? pal.destructive : null,
                    onDone: () => setState(() => _topToast = null)),
                if (_layoutPicker)
                  LayoutPickerSheet(
                    current: _layout, align: _gridAlign, p: pal,
                    onPick: (mode) {
                      setState(() {
                        _layout = mode;
                        Store.set('layout', mode);
                      });
                      _showToast('已切换为${layoutLabel(mode)}排列');
                    },
                    onPickAlign: (a) {
                      setState(() {
                        _gridAlign = a;
                        Store.set('gridAlign', a);
                      });
                      _showToast('网格已设为${gridAlignLabel(a)}');
                    },
                    onDone: () => setState(() => _layoutPicker = false),
                  ),
                if (_accentPicker)
                  AccentPickerSheet(
                    current: _accentId, p: pal,
                    bgColor: _bgColor, buttonColor: _buttonColor,
                    onPick: (id) {
                      final a = qAccentById(id);
                      setState(() {
                        _accentId = id;
                        _bgColor = null;
                        _buttonColor = _dark ? a.dark : a.light;
                        Store.set('accent', id);
                        Store.set('bgColor', null);
                        Store.set('buttonColor', _buttonColor);
                      });
                    },
                    onPickScheme: (s) {
                      setState(() {
                        _accentId = s.id;
                        _bgColor = s.bg;
                        _buttonColor = s.button;
                        Store.set('accent', s.id);
                        Store.set('bgColor', s.bg);
                        Store.set('buttonColor', s.button);
                      });
                    },
                    onPickBackground: (rgb) {
                      setState(() {
                        _bgColor = rgb;
                        _accentId = 'custom';
                        Store.set('bgColor', rgb);
                        Store.set('accent', 'custom');
                      });
                    },
                    onPickButton: (rgb) {
                      setState(() {
                        _buttonColor = rgb;
                        _accentId = 'custom';
                        Store.set('buttonColor', rgb);
                        Store.set('accent', 'custom');
                      });
                    },
                    onDone: () => setState(() => _accentPicker = false),
                  ),
                if (_updateInfo != null)
                  _updateOverlay(pal),
              ]),
            ),
            ),
          ),
    );
  }

  Widget _updateOverlay(QPalette p) {
    final info = _updateInfo!;
    // 深遮罩 + 实底卡片：设置页的圆形头像、按钮与底部悬浮导航不会透过弹层叠在一起
    return Container(
      color: Colors.black.withOpacity(0.72),
      child: Center(
        child: Padding(
          // 2.31.13：上下内边距对称，避免更新下载小窗视觉偏上
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 64),
          child: QGlassSurface(
            p: p, blur: 12, opacity: 1.0, liveBlur: false,
            backgroundColor: p.dark ? const Color(0xFF18181B) : const Color(0xFFFAFAFC),
            borderRadius: BorderRadius.circular(20),
            shadows: [BoxShadow(color: Colors.black.withOpacity(0.35), blurRadius: 26, offset: const Offset(0, 10))],
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
              child: SizedBox(
                width: 288,
                child: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    QIcon('arrowClockwise', size: 24, color: p.accent, strokeWidth: 1.9),
                    const SizedBox(height: 10),
                    QAlign.text('发现新版本 ${info.versionName}',
                      style: QType.headline.copyWith(color: p.label)),
                    const SizedBox(height: 14),
                  if (_updateProbes != null && _updateProbes!.isNotEmpty) ...[
                    Row(children: [
                      QIcon('bolt', size: 14, color: p.accent, strokeWidth: 2),
                      const SizedBox(width: 5),
                      Text(_updateProbes!.length == 1 ? '最快源检测' : '下载源测速',
                        style: QType.subBold.copyWith(color: p.label2)),
                    ]),
                    const SizedBox(height: 6),
                    for (final probe in _updateProbes!.take(6))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2.5),
                        child: Row(children: [
                          Container(width: 6, height: 6,
                            decoration: BoxDecoration(
                              color: probe.ok ? p.success : p.destructive,
                              borderRadius: BorderRadius.circular(999))),
                          const SizedBox(width: 7),
                          Expanded(child: Text(probe.name,
                            style: QType.sub.copyWith(color: p.label))),
                          Text(probe.speedLabel, style: QType.monoSmall.copyWith(
                            color: probe.ok ? p.label2 : p.destructive)),
                        ]),
                      ),
                    const SizedBox(height: 12),
                  ] else ...[
                    Text('正在测试下载源速度…',
                      style: QType.sub.copyWith(color: p.label2)),
                    const SizedBox(height: 12),
                  ],
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: _updateProgress > 0 ? _updateProgress : null,
                      minHeight: 4,
                      color: p.accent,
                      backgroundColor: p.field,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(_updateSwitchHint.isNotEmpty
                      ? _updateSwitchHint
                      : (_updateProgress <= 0
                          ? '正在连接下载源…'
                          : (_updateProgress >= 1
                              ? '下载完成，正在拉起安装…'
                              : _updateSourceLabel)),
                    style: QType.sub.copyWith(color: p.label2),
                    textAlign: TextAlign.center),
                  const SizedBox(height: 4),
                  Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(_fmtSpeed(_updateBps),
                          style: QType.monoSmall.copyWith(color: p.label)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(_updateTotal > 0
                            ? '${_fmtMB(_updateReceived)} / ${_fmtMB(_updateTotal)}'
                            : '${(_updateProgress * 100).round()}%',
                          style: QType.monoSmall.copyWith(color: p.label)),
                      ),
                    ),
                  ]),
                  if (!_updating) ...[
                    const SizedBox(height: 14),
                    QButton('docOnDoc', '关闭', p: p, minWidth: 100, onTap: () => setState(() => _updateInfo = null)),
                  ],
                ]),
              ),
            ),
          ),
        ),
        ),
      ),
    );
  }

  Widget _navBar(QPalette p) {
    // 首页按设计稿使用左对齐艺术字品牌 + 右侧金色搜索；其余页面保持原有居中标题
    if (_page == 'tools') {
      return QAlign.scope(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 2, 10, 0),
          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            IgnorePointer(child: QBrandWordmark(p: p)),
            const Spacer(),
            QPressable(
              p: p,
              key: const ValueKey('brand-search'),
              borderRadius: BorderRadius.circular(999),
              onTap: () => _switchPage('search'),
              child: SizedBox(width: 40, height: 40,
                child: Center(child: QIcon('search', size: 20, color: p.accent, strokeWidth: 2.0))),
            ),
          ]),
        ),
      );
    }
    final title = {
      'tools': '轻light', 'recent': '最近', 'search': '搜索',
      'surf': '冲浪', 'settings': '设置', 'account': '个人',
    }[_page] ?? '轻light';
    return QAlign.scope(
      child: QAlign.pageTitle(
        title,
        p: p,
        trailing: _page != 'search'
            ? GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _switchPage('search'),
                child: SizedBox(width: 44, height: 44,
                  child: Center(child: QIcon('search', size: 19, color: p.accent, strokeWidth: 2))),
              )
            : null,
      ),
    );
  }

  /// 复用同一个 State / WebViewController，切页不重建 WebView。
  Widget _surfHolder(QPalette p) {
    return SurfPage(
      key: _surfKey, p: p, active: _page == 'surf',
      onBrowsingChanged: (browsing) {
        if (_surfBrowsing != browsing && mounted) {
          setState(() => _surfBrowsing = browsing);
        }
      },
    );
  }

  Widget _pageView(QPalette p) {
    switch (_page) {
      case 'search': return _searchPage(p);
      case 'recent': return RecentPage(
        p: p, log: _log, onOpenTool: _openTool,
        onClearLog: _clearLog, onGoTools: () => _switchPage('tools'),
        bottomPadding: _contentBottom,
      );
      case 'surf': return const SizedBox.expand();
      case 'account': return AccountPage(
        p: p, onToast: _showToast,
        bottomPadding: _contentBottom,
        onClose: () => _switchPage('tools'),
        onOpenSettings: () => _switchPage('settings'),
        onCheckUpdate: _checkUpdate,
      );
      case 'settings': return SettingsPage(
        p: p, dark: _dark, darkMode: _darkMode, reduce: _reduce, updating: _updating,
        accentId: _accentId, layout: _layout, gridAlign: _gridAlign,
        toolCount: toolRegistry.all.length, onToast: _showToast,
        onPickDarkMode: (mode) {
          final sysDark = WidgetsBinding.instance.window.platformBrightness == Brightness.dark;
          final wasDark = _dark;
          final nowDark = mode == 2 || (mode == 0 && sysDark);
          // 自定义背景色（含四色配色方案）会锁死背景明暗，导致「外观模式」点了仍是黑色。
          // 切换外观时若自定义背景明暗与目标不一致，恢复背景跟随系统，同时保留自定义按钮色。
          var clearedCustomBg = false;
          if (_bgColor != null &&
              (Color(_bgColor!).computeLuminance() < 0.34) != nowDark) {
            _bgColor = null;
            Store.set('bgColor', null);
            clearedCustomBg = true;
          }
          setState(() => _darkMode = mode);
          Store.set('darkMode', mode);
          final name = const ['跟随系统', '浅色', '深色'][mode];
          _showToast(clearedCustomBg
              ? '已切换为${nowDark ? '深色' : '浅色'}外观 · 保留自定义按钮色'
              : (nowDark == wasDark
                  ? '已切换为$name · 当前外观不变'
                  : '已切换为${nowDark ? '深色' : '浅色'}外观'));
        },
        onToggleReduce: () {
          setState(() {
            _reduce = !_reduce;
            QMotion.reduce.value = _reduce;
          });
          Store.set('reduce', _reduce);
        },
        onPickAccent: () => setState(() => _accentPicker = true),
        onPickLayout: () => setState(() => _layoutPicker = true),
        onClearLog: _clearLog,
        onCheckUpdate: _checkUpdate,
        onOpenAccount: () => _switchPage('account'),
      );
      default: return _toolsPage(p);
    }
  }

  // ============ 首页：即时工作区 + 吸顶快捷目录 + 全部工具 ============
  Widget _toolsPage(QPalette p) {
    return CustomScrollView(
      key: ValueKey(_page),
      physics: const ClampingScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
          sliver: SliverToBoxAdapter(child: Column(children: [
            _heroCard(p),
            if (PomodoroService.instance.hasActiveTimer) _pomodoroBanner(p),
            if (ChronoService.instance.hasActiveTimer) _runningBanner(p),
            const SizedBox(height: 4),
          ])),
        ),
        // 2.31.12：吸顶栏改为上深下透的柔和渐变蒙版，不再用实底黑块盖住背景
        SliverPersistentHeader(
          pinned: true,
          delegate: _CatalogStickyHeader(
            height: 80,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.55, 1.0],
                  colors: [
                    p.bg.withOpacity(p.dark ? 0.72 : 0.78),
                    p.bg.withOpacity(p.dark ? 0.40 : 0.46),
                    p.bg.withOpacity(0.0),
                  ],
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(children: [
                  _catalogSwitchBar(p),
                  _quickCatalogStrip(p),
                ]),
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, _contentBottom),
          sliver: SliverToBoxAdapter(child: ToolCatalog(
            registry: toolRegistry, mode: _layout, align: _gridAlign, p: p,
            customOrder: _toolOrder.isEmpty ? null : _toolOrder,
            groupKeys: _groupAnchors,
            edgeInset: 20, // 列表 16 + 组内 4：让分类色条贴在屏幕最左缘
            onTap: (t) => _openTool(t.id),
            onMore: (group) => _showGroupSheet(group, p),
            onReorder: (order, group) {
              setState(() => _toolOrder = order);
              Store.set('toolOrder', order);
              _showToast('已调整「$group」分类内的工具顺序');
            },
          )),
        ),
      ],
    );
  }

  /// 快捷目录条：一屏横滑的分类胶囊，点击直接定位到该分类，不用逐个翻也不用打字；
  /// 最左侧「目录」打开全量索引（含最近使用），适合一眼找全工具。
  Widget _quickCatalogStrip(QPalette p) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 2),
      child: SizedBox(
        key: const ValueKey('quick-catalog-strip'),
        height: 32,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(0, 0, 12, 0),
          children: [
            _quickCatalogChip('目录', null, p,
              active: _quickCatalog,
              onTap: () => setState(() => _quickCatalog = true)),
            for (final g in toolRegistry.groups)
              _quickCatalogChip(g, qGroupTint(g), p,
                active: _quickGroup == g,
                onTap: () => _jumpToGroup(g)),
          ],
        ),
      ),
    );
  }

  Widget _quickCatalogChip(String label, Color? dot, QPalette p, {
    bool active = false, required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(right: 7),
      child: QPressable(
        p: p, borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 11),
          decoration: BoxDecoration(
            color: active
                ? p.accent.withOpacity(p.dark ? 0.26 : 0.16)
                : (p.dark ? Colors.white.withOpacity(0.07) : Colors.black.withOpacity(0.05)),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: active ? p.accent.withOpacity(0.60) : p.hairline,
              width: active ? 1.0 : 0.6),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (dot != null) ...[
              Container(width: 6, height: 6,
                decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
              const SizedBox(width: 6),
            ] else ...[
              QIcon('squares', size: 12, color: p.accent, strokeWidth: 2.2),
              const SizedBox(width: 5),
            ],
            Text(label, style: QType.subBold.copyWith(
              color: active ? p.accent : p.label2, fontSize: 12)),
          ]),
        ),
      ),
    );
  }

  /// 在工具页的滚动容器中平滑定位到指定分类。
  void _jumpToGroup(String group, {Map<String, GlobalKey>? anchors}) {
    final ctx = (anchors ?? _groupAnchors)[group]?.currentContext;
    if (ctx == null) return;
    setState(() => _quickGroup = group);
    Scrollable.ensureVisible(ctx,
      duration: QMotion.ms(240), alignment: 0.02, curve: Curves.easeOutCubic);
  }

  /// 设计稿视图切换栏：全部工具（金色下划线）| 网格（切换排列）   目录 / 搜索 >
  Widget _catalogSwitchBar(QPalette p) {
    final line = BorderSide(color: p.hairline, width: 0.8);
    return Container(
      key: const ValueKey('catalog-switch-bar'),
      height: 38,
      // 上边线由首页识别区底部唯一一条分隔线承担，同一处不再叠出双线
      decoration: BoxDecoration(border: Border(bottom: line)),
      child: Row(children: [
        SizedBox(
          height: 38,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('全部工具', style: QType.subBold.copyWith(
              color: p.dark ? const Color(0xFFF2F2F5) : p.label,
              fontSize: 13.5, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Container(width: 22, height: 2,
              decoration: BoxDecoration(color: p.accent, borderRadius: BorderRadius.circular(2))),
          ]),
        ),
        Container(width: 0.8, height: 16, margin: const EdgeInsets.symmetric(horizontal: 10),
          color: p.hairlineStrong),
        QPressable(
          p: p, borderRadius: BorderRadius.circular(8),
          onTap: () => setState(() => _layoutPicker = true),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(layoutLabel(_layout), style: QType.subBold.copyWith(
              color: p.label2, fontSize: 13, fontWeight: FontWeight.w500)),
            const SizedBox(width: 3),
            QIcon('chevDown', size: 12, color: p.label3, strokeWidth: 2),
          ]),
        ),
        const Spacer(),
        QPressable(
          p: p, borderRadius: BorderRadius.circular(8),
          onTap: () => setState(() => _quickCatalog = true),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            QIcon('squares', size: 13, color: p.label2, strokeWidth: 2),
            const SizedBox(width: 3),
            Text('目录', style: QType.subBold.copyWith(
              color: p.label2, fontSize: 13, fontWeight: FontWeight.w500)),
          ]),
        ),
        const SizedBox(width: 12),
        QPressable(
          p: p, borderRadius: BorderRadius.circular(8),
          onTap: () => _switchPage('search'),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text('搜索', style: QType.subBold.copyWith(
              color: p.accent, fontSize: 13.5, fontWeight: FontWeight.w600)),
            const SizedBox(width: 2),
            QIcon('chevRight', size: 13, color: p.accent, strokeWidth: 2.2),
          ]),
        ),
      ]),
    );
  }

  /// 分类「更多 >」：弹出该分类全部工具，保持首页简洁不拥挤。
  /// 改为页面内自绘模态层，避开系统 Dialog 路由注入的异常文字装饰（亮黄下划线）；
  /// 同时统一纸感卡片、墨线分隔与中性按压反馈。
  void _showGroupSheet(String group, QPalette p) {
    final items = toolRegistry.ordered().where((t) => t.group == group).toList();
    if (items.isEmpty) return;
    setState(() => _groupSheet = group);
  }

  Widget _groupSheetLayer(QPalette p) {
    final group = _groupSheet;
    if (group == null) return const SizedBox.shrink();
    final items = toolRegistry.ordered().where((t) => t.group == group).toList();
    void close() { if (mounted) setState(() => _groupSheet = null); }
    return Positioned.fill(
      key: const ValueKey('group-sheet-layer'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: close,
        child: Container(
          color: Colors.black.withOpacity(0.68),
          alignment: Alignment.center,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: GestureDetector(
              onTap: () {},
              // 显式关闭任何继承下来的文字装饰，杜绝弹层文字出现亮黄下划线
              child: DefaultTextStyle(
                style: TextStyle(
                  color: p.label,
                  decoration: TextDecoration.none,
                  decorationColor: Colors.transparent,
                ),
                child: QGlassSurface(
                  key: const ValueKey('group-sheet-card'),
                  p: p, blur: 12, opacity: 1.0, liveBlur: false,
                  backgroundColor: p.dark ? const Color(0xFF111114) : const Color(0xFFEAEAEF),
                  borderRadius: BorderRadius.circular(22),
                  shadows: [
                    BoxShadow(color: Colors.black.withOpacity(0.28),
                      blurRadius: 24, offset: const Offset(0, 10)),
                  ],
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 520),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 16, 10, 12),
                        child: Row(children: [
                          Container(
                            width: 30, height: 30,
                            decoration: BoxDecoration(
                              color: p.accentWash, borderRadius: qPaperRadius(9),
                            ),
                            child: Center(child: QIcon('squares', size: 16,
                              color: p.accent, strokeWidth: 2.1)),
                          ),
                          const SizedBox(width: 10),
                          Expanded(child: Text('$group · ${items.length} 个工具',
                            style: QType.headline.copyWith(
                              color: p.label, fontSize: 18,
                              decoration: TextDecoration.none,
                              decorationColor: Colors.transparent))),
                          QPressable(p: p, borderRadius: BorderRadius.circular(999),
                            onTap: close,
                            child: Padding(padding: const EdgeInsets.all(7),
                              child: QIcon('xmark', size: 18, color: p.label2, strokeWidth: 2))),
                        ]),
                      ),
                      QInkDivider(p),
                      // 2.31.11：「更多」弹层直接复用首页同一套 ToolCatalog，
                      // 网格 / 胶囊 / 双列与对齐方式完全跟随当前设置，不再一律列表行。
                      Flexible(child: ListView(
                        shrinkWrap: true,
                        padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
                        children: [
                          ToolCatalog(
                            registry: toolRegistry,
                            onlyGroups: [group],
                            mode: _layout,
                            align: _gridAlign,
                            p: p,
                            customOrder: _toolOrder.isEmpty ? null : _toolOrder,
                            onTap: (t) {
                              close();
                              _openTool(t.id);
                            },
                          ),
                        ],
                      )),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 快捷目录全量索引：按当前排列方式一屏展示全部分类与工具，
  /// 并置顶「最近使用」，不打字、不逐个翻也能立刻找到想要的工具。
  Widget _quickCatalogLayer(QPalette p) {
    if (!_quickCatalog) return const SizedBox.shrink();
    void close() { if (mounted) setState(() => _quickCatalog = false); }
    final recent = <QToolSpec>[];
    for (final item in _log) {
      final id = item['id'];
      if (id is! String) continue;
      final t = toolRegistry.byId(id);
      if (!recent.any((e) => e.id == t.id)) recent.add(t);
      if (recent.length >= 6) break;
    }
    return Positioned.fill(
      key: const ValueKey('quick-catalog-layer'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: close,
        child: Container(
          color: Colors.black.withOpacity(0.68),
          alignment: Alignment.center,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: GestureDetector(
              onTap: () {},
              child: DefaultTextStyle(
                style: TextStyle(
                  color: p.label,
                  decoration: TextDecoration.none,
                  decorationColor: Colors.transparent,
                ),
                child: QGlassSurface(
                  key: const ValueKey('quick-catalog-card'),
                  p: p, blur: 12, opacity: 1.0, liveBlur: false,
                  backgroundColor: p.dark ? const Color(0xFF111114) : const Color(0xFFEAEAEF),
                  borderRadius: BorderRadius.circular(22),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 620),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 16, 10, 10),
                        child: Row(children: [
                          Container(
                            width: 30, height: 30,
                            decoration: BoxDecoration(
                              color: p.accentWash, borderRadius: qPaperRadius(9),
                            ),
                            child: Center(child: QIcon('squares', size: 16,
                              color: p.accent, strokeWidth: 2.1)),
                          ),
                          const SizedBox(width: 10),
                          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('快捷目录 · ${toolRegistry.all.length} 个工具',
                              style: QType.headline.copyWith(
                                color: p.label, fontSize: 17,
                                decoration: TextDecoration.none,
                                decorationColor: Colors.transparent)),
                            Text('点分类跳转或点工具直接打开',
                              style: QType.sub.copyWith(color: p.label3, fontSize: 11.5)),
                          ])),
                          QPressable(p: p, borderRadius: BorderRadius.circular(999),
                            onTap: close,
                            child: Padding(padding: const EdgeInsets.all(7),
                              child: QIcon('xmark', size: 18, color: p.label2, strokeWidth: 2))),
                        ]),
                      ),
                      if (recent.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                          child: Wrap(spacing: 7, runSpacing: 7, children: [
                            for (final t in recent)
                              QChipButton(t.icon, t.name, p: p, onTap: () {
                                close();
                                _openTool(t.id);
                              }),
                          ]),
                        ),
                        QInkDivider(p),
                      ],
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 8, 14, 2),
                        child: SizedBox(height: 32, child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            for (final g in toolRegistry.groups)
                              Padding(
                                padding: const EdgeInsets.only(right: 6),
                                child: QPressable(p: p, borderRadius: BorderRadius.circular(999),
                                  onTap: () => _jumpToGroup(g, anchors: _sheetGroupAnchors),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10),
                                    decoration: BoxDecoration(
                                      color: qGroupPlate(p, g, strength: 1.3),
                                      borderRadius: BorderRadius.circular(999)),
                                    child: Center(child: Text(g,
                                      style: QType.subBold.copyWith(
                                        color: qGroupIcon(p, g), fontSize: 12))),
                                  ),
                                ),
                              ),
                          ],
                        )),
                      ),
                      Flexible(child: ListView(
                        padding: const EdgeInsets.fromLTRB(10, 4, 10, 12),
                        children: [
                          ToolCatalog(
                            registry: toolRegistry,
                            mode: _layout,
                            align: _gridAlign,
                            p: p,
                            customOrder: _toolOrder.isEmpty ? null : _toolOrder,
                            groupKeys: _sheetGroupAnchors,
                            edgeInset: 10,
                            onTap: (t) {
                              close();
                              _openTool(t.id);
                            },
                          ),
                        ],
                      )),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 首页常驻的「番茄钟运行中」状态条：退出工具也不丢计时，点一下回到番茄钟
  Widget _pomodoroBanner(QPalette p) {
    final pom = PomodoroService.instance;
    final alert = pom.finished;
    final tint = alert
        ? p.destructive
        : (pom.phase == 0 ? p.accent : const Color(0xFF7DC4AE));
    return _timerBannerShell(
      p,
      icon: alert ? 'bell' : 'tomato',
      title: pom.finished
          ? (pom.phase == 0 ? '番茄钟 · 专注完成' : '番茄钟 · 休息结束')
          : '番茄钟 · ${pom.phaseName}中',
      clock: pom.finished ? '完成' : formatPomodoroClock(Duration(milliseconds: pom.remainingMs)),
      alert: alert,
      tint: tint,
      onTap: () => _openTool('pomodoro'),
    );
  }

  /// 首页常驻的「后台计时中」状态条：退出工具也不丢计时，点一下回到计时与秒表
  Widget _runningBanner(QPalette p) {
    final s = ChronoService.instance;
    final cd = s.mode == 0;
    final clock = cd
        ? (s.finished ? '时间到' : formatCountdownClock(Duration(milliseconds: s.remainingMs)))
        : formatStopwatchClock(Duration(milliseconds: s.swElapsedMs));
    final title = cd
        ? (s.finished ? '时间到 · ${s.label}' : '倒计时进行中 · ${s.label}')
        : '秒表计时中';
    // 倒计时结束时状态条转为警示色，离开工具页也能一眼看出「时间到了」
    final alert = cd && s.finished;
    return _timerBannerShell(
      p,
      icon: alert ? 'bell' : (cd ? 'hourglass' : 'stopwatch'),
      title: title,
      clock: clock,
      alert: alert,
      tint: alert ? p.destructive : p.accent,
      onTap: () => _openTool('hourglass'),
    );
  }

  Widget _timerBannerShell(QPalette p, {
    required String icon,
    required String title,
    required String clock,
    required bool alert,
    required Color tint,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 0),
      child: QPressable(
        p: p,
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: alert
                ? p.destructive.withOpacity(p.dark ? 0.18 : 0.10)
                : p.accentWash,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: alert ? p.destructive.withOpacity(0.6) : p.accentLine, width: 0.8),
          ),
          child: Row(children: [
            QIcon(icon, size: 16, color: tint, strokeWidth: 2),
            const SizedBox(width: 9),
            Expanded(child: Text(title,
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: QType.subBold.copyWith(color: alert ? tint : p.label))),
            Text(clock, style: QType.mono.copyWith(color: tint, fontSize: 14)),
            const SizedBox(width: 6),
            QIcon('chevRight', size: 14, color: tint, strokeWidth: 2),
          ]),
        ),
      ),
    );
  }

  Widget _heroCard(QPalette p) => _HeroCard(
    p: p,
    controller: _instant,
    onCopy: _copy,
    onToast: _showToast,
    onOpenTool: _openTool,
    onSurf: _openSurf,
    onSearchTool: _openSearchTool,
  );

  /// 把扫码 / 粘贴内容交给冲浪浏览器：网址直接打开，文字自动搜索
  void _openSurf(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return;
    _switchPage('surf');
    _surfKey.currentState?.go(text);
  }

  /// 把未识别内容带到全局工具搜索页
  void _openSearchTool(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return;
    _search.text = text;
    _search.selection = TextSelection.collapsed(offset: text.length);
    _switchPage('search');
  }

  // ============ 搜索页 ============
  /// 点击常用搜索胶囊后同步把光标放到词尾，方便继续补充关键词（不改变搜索结果逻辑）
  void _applySearchChip(String value) {
    setState(() => _search.text = value);
    _search.selection = TextSelection.collapsed(offset: value.length);
  }

  Widget _searchPage(QPalette p) {
    final q = _search.text.trim();
    final hits = toolRegistry.search(q);
    return ListView(
      key: ValueKey(_page),
      padding: EdgeInsets.fromLTRB(16, 0, 16, _contentBottom),
      children: [
        Row(children: [
          Expanded(child: Container(
            height: 46,
            padding: const EdgeInsets.fromLTRB(12, 0, 6, 0),
            decoration: BoxDecoration(color: p.field, borderRadius: BorderRadius.circular(10)),
            child: Row(children: [
              QIcon('search', size: 17, color: p.label3, strokeWidth: 2),
              const SizedBox(width: 8),
              Expanded(child: TextField(
                key: const ValueKey('search-field'),
                controller: _search,
                onChanged: (_) => setState(() {}),
                style: QType.body.copyWith(color: p.label),
                cursorColor: p.accent,
                decoration: InputDecoration(
                  isDense: true, contentPadding: EdgeInsets.zero, border: InputBorder.none,
                  enabledBorder: InputBorder.none, focusedBorder: InputBorder.none,
                  hintText: '搜索工具',
                  hintStyle: QType.sub.copyWith(color: p.label3, fontSize: 17, fontWeight: FontWeight.w400, letterSpacing: -0.44),
                ),
              )),
              if (q.isNotEmpty)
                QPressable(
                  p: p, borderRadius: BorderRadius.circular(999),
                  onTap: () => setState(() => _search.clear()),
                  child: QIcon('xmarkCircle', size: 16, color: p.label3, strokeWidth: 2),
                ),
            ]),
          )),
          const SizedBox(width: 12),
          QPressable(
            p: p,
            borderRadius: BorderRadius.circular(999),
            onTap: () {
              _search.clear();
              _switchPage('tools');
            },
            child: SizedBox(height: 44, child: Center(
              child: Text('取消', style: QType.body.copyWith(color: p.accent)),
            )),
          ),
        ]),
        const SizedBox(height: 20),
        SectionHead('常用搜索', p: p),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            QChipButton('braces', 'JSON', p: p, onTap: () => _applySearchChip('JSON')),
            QChipButton('clock', '时间戳', p: p, onTap: () => _applySearchChip('时间戳')),
            QChipButton('lock', 'Base64', p: p, onTap: () => _applySearchChip('Base64')),
            QChipButton('drop', '颜色', p: p, onTap: () => _applySearchChip('颜色')),
            QChipButton('key', '密码', p: p, onTap: () => _applySearchChip('密码')),
            QChipButton('link', 'URL', p: p, onTap: () => _applySearchChip('URL')),
          ]),
        ),
        const SizedBox(height: 20),
        SectionHead(q.isEmpty ? '全部工具' : '找到 ${hits.length} 个工具', p: p),
        Group(p: p, child: hits.isEmpty
            ? EmptyState('search', '没有找到工具', '试试其他关键词，或回首页直接粘贴内容',
                buttonText: '回到首页', onButton: () => _switchPage('tools'), p: p)
            : Column(children: [
                for (int i = 0; i < hits.length; i++) ...[
                  if (i > 0) RowDivider(p),
                  ToolRow(tool: hits[i], highlight: q, p: p, onTap: () => _openTool(hits[i].id)),
                ],
              ])),
      ],
    );
  }

}

/// 首页即时识别卡片：独立 StatefulWidget，输入时只重建本卡片，
/// 不触发下方几十个工具格子的重排与重绘，保证打字跟手。
class _HeroCard extends StatefulWidget {
  final QPalette p;
  final TextEditingController controller;
  final ValueChanged<String> onCopy;
  final ValueChanged<String> onToast;
  final Function(String id, [String seed]) onOpenTool;
  /// 扫码 / 未识别内容的去向：自动对接冲浪浏览器、或转到全局工具搜索
  final ValueChanged<String> onSurf;
  final ValueChanged<String> onSearchTool;
  const _HeroCard({Key? key, required this.p, required this.controller,
    required this.onCopy, required this.onToast, required this.onOpenTool,
    required this.onSurf, required this.onSearchTool}) : super(key: key);

  @override
  State<_HeroCard> createState() => _HeroCardState();
}

class _HeroCardState extends State<_HeroCard> {
  int _sampleIndex = 0;

  /// 示例组：第一组与设计稿完全一致；刷新按钮循环切换其余可识别示例
  static const List<List<List<String>>> _sampleGroups = [
    [
      ['clock', '1766769312', '1766769312'],
      ['drop', '#B54D08', '#B54D08'],
      ['braces', '{"name":"light"}', '{"name":"light","local":true}'],
    ],
    [
      ['clock', '1700000000', '1700000000'],
      ['drop', '#3A7BD5', '#3A7BD5'],
      ['braces', '{"ok":true}', '{"ok":true,"from":"light"}'],
    ],
    [
      ['clock', '1767225600', '1767225600'],
      ['drop', '#1E7E43', '#1E7E43'],
      ['braces', '[1,2,3]', '[1,2,3]'],
    ],
  ];

  Future<void> _pasteFromClipboard() async {
    try {
      final data = await Clipboard.getData('text/plain');
      final text = data?.text?.trim() ?? '';
      if (text.isEmpty) {
        widget.onToast('剪贴板还是空的，先复制点内容吧');
        return;
      }
      setState(() => widget.controller.text = text);
      widget.onToast('已粘贴并自动识别');
    } catch (_) {
      widget.onToast('暂时读不到剪贴板，请长按输入框粘贴');
    }
  }

  /// 右侧取景按钮：调起摄像头扫码，扫出的网址 / 文本自动交给冲浪浏览器打开
  Future<void> _scanFromCamera() async {
    final code = await QScanner.scan();
    if (code == null) return;
    setState(() => widget.controller.text = code);
    widget.onSurf(code);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.p;
    final c = widget.controller;
    final match = toolRegistry.detect(c.text);
    final r = match?.result;
    final samples = _sampleGroups[_sampleIndex % _sampleGroups.length];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // 设计稿「│ 粘贴点什么」
      Row(children: [
        QAccentBar(p, height: 16),
        const SizedBox(width: 8),
        Expanded(child: Text('粘贴点什么', style: QType.headline.copyWith(
          color: p.dark ? const Color(0xFFF2F2F5) : p.label,
          fontSize: 14, fontWeight: FontWeight.w500))),
        if (c.text.isNotEmpty)
          QPressable(
            p: p, borderRadius: BorderRadius.circular(999),
            onTap: () => setState(() => c.clear()),
            child: QIcon('xmarkCircle', size: 15, color: p.label3, strokeWidth: 2),
          ),
      ]),
      const SizedBox(height: 10),
      // 设计稿圆角深色识别栏：文档图标 + 输入 + 分隔线 + 取景扫码（自动对接浏览器）
      Container(
        height: 44,
        padding: const EdgeInsets.fromLTRB(12, 0, 3, 0),
        decoration: BoxDecoration(
          color: p.dark ? const Color(0xFF242426) : p.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: p.hairline, width: 0.6),
        ),
        child: Row(children: [
          QIcon('docText', size: 16, color: p.label2, strokeWidth: 1.8),
          const SizedBox(width: 8),
          Expanded(child: TextField(
            controller: c,
            onChanged: (_) => setState(() {}),
            style: QType.mono.copyWith(color: p.label, fontSize: 13),
            cursorColor: p.accent,
            decoration: InputDecoration(
              isDense: true, contentPadding: EdgeInsets.zero, border: InputBorder.none,
              enabledBorder: InputBorder.none, focusedBorder: InputBorder.none,
              hintText: 'JSON、时间戳、HEX 颜色或一段…',
              hintStyle: QType.sub.copyWith(color: p.label3, fontSize: 12.5,
                fontWeight: FontWeight.w400, letterSpacing: -0.2),
            ),
          )),
          Container(width: 0.8, height: 18, margin: const EdgeInsets.only(right: 2),
            color: p.hairlineStrong),
          QPressable(
            p: p, key: const ValueKey('instant-scan'),
            borderRadius: BorderRadius.circular(10),
            onTap: _scanFromCamera,
            child: SizedBox(width: 38, height: 38,
              child: Center(child: QIcon('scan', size: 16, color: p.label2, strokeWidth: 1.8))),
          ),
        ]),
      ),
      const SizedBox(height: 12),
      QSampleHead(
        p: p,
        onShuffle: () => setState(() {
          _sampleIndex++;
          widget.onToast('已换一组示例');
        }),
      ),
      const SizedBox(height: 8),
      Wrap(spacing: 6, runSpacing: 6, children: [
        for (final s in samples) _sampleChip(s[0], s[1], s[2], p),
      ]),
      // 胶囊与下方识别区分隔线之间留出呼吸间距，不紧贴
      const SizedBox(height: 14),
      // 明确识别（非兜底）走对应工具结果；普通文本 / 无法识别时弹出多功能目的地
      if (match != null &&
          !match.tool.fallback &&
          (r!.ok || (r.err != null && r.err!.isNotEmpty)))
        _resultArea(match, p)
      else if (c.text.trim().isNotEmpty)
        _destinationArea(c.text.trim(), p,
          fallbackTool: (match != null && match.tool.fallback) ? match.tool : null),
      if (match != null || c.text.trim().isNotEmpty) const SizedBox(height: 12),
      // 识别区底部唯一一条分隔线：位置随结果自动下移，绝不与目录栏叠出双线
      QInkDivider(p),
    ]);
  }

  Widget _sampleChip(String icon, String label, String val, QPalette p) {
    return QGlassButton(icon, label, p: p, compact: true, minWidth: 0, height: 30,
      iconSize: 11, iconGap: 3,
      textStyle: QType.monoSmall.copyWith(
        color: p.dark ? const Color(0xFFE8E8EC) : p.label, fontSize: 9.5),
      onTap: () => setState(() => widget.controller.text = val));
  }

  /// 粘贴 / 扫码内容无法识别时，自动给出不同目的地：默认去冲浪搜一下，
  /// 也可以转到全局工具搜索，让粘贴区成为真正的多功能入口。
  Widget _destinationArea(String text, QPalette p, {QToolSpec? fallbackTool}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          QIcon('compass', size: 16, color: p.accent, strokeWidth: 2),
          const SizedBox(width: 8),
          Text('没识别出类型，送去哪里？',
            style: QType.subBold.copyWith(color: p.label, fontSize: 13)),
        ]),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 0),
          child: Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 10, children: [
            QButton('atom', '去冲浪搜一下', p: p, solid: true, minWidth: 132,
              onTap: () => widget.onSurf(text)),
            QButton('search', '搜索工具', p: p, minWidth: 108,
              onTap: () => widget.onSearchTool(text)),
            if (fallbackTool != null)
              QButton(fallbackTool.icon, fallbackTool.name, p: p, minWidth: 100,
                onTap: () => widget.onOpenTool(fallbackTool.id, text)),
          ]),
        ),
      ]),
    );
  }

  Widget _resultArea(InstantMatch m, QPalette p) {
    final r = m.result;
    final toolId = m.tool.id;
    final name = m.tool.name;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          QIcon(r.ok ? 'checkCircle' : 'infoCircle', size: 16,
            color: r.ok ? p.accent : p.destructive, strokeWidth: 2),
          const SizedBox(width: 8),
          Text(name, style: QType.subBold.copyWith(color: p.accent)),
        ]),
        const SizedBox(height: 10),
        if (r.ok && r.hex != null)
          Row(children: [
            Container(width: 16, height: 16, margin: const EdgeInsets.only(right: 8),
              decoration: BoxDecoration(color: Color(int.parse('FF${r.hex!.substring(1)}', radix: 16)),
                borderRadius: BorderRadius.circular(4), border: Border.all(color: p.hairline, width: 0.5))),
            Expanded(child: Text(r.text!, style: QType.monoSmall.copyWith(color: p.label))),
          ])
        else
          Text(r.ok ? r.text! : r.err!,
            style: r.ok
                ? QType.monoSmall.copyWith(color: p.label)
                : QType.body.copyWith(color: p.destructive)),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 10, runSpacing: 10,
            children: r.ok
                ? [
                    QButton('docOnDoc', '复制', p: p, solid: true, minWidth: 96, onTap: () => widget.onCopy(r.text!)),
                    QButton('arrowUpRight', '打开工具', p: p, minWidth: 96, onTap: () => widget.onOpenTool(toolId, widget.controller.text)),
                    QButton('atom', '去冲浪', p: p, minWidth: 88, onTap: () => widget.onSurf(widget.controller.text)),
                  ]
                : [
                    QButton('arrowUpRight', '打开工具', p: p, minWidth: 112, onTap: () => widget.onOpenTool(toolId, widget.controller.text)),
                    QButton('atom', '去冲浪', p: p, minWidth: 100, onTap: () => widget.onSurf(widget.controller.text)),
                  ],
          ),
        ),
      ]),
    );
  }
}

String _fmtSpeed(int bps) {
  if (bps <= 0) return '连接中…';
  if (bps >= 1024 * 1024) return '${(bps / (1024 * 1024)).toStringAsFixed(1)} MB/s';
  return '${(bps / 1024).toStringAsFixed(0)} KB/s';
}

String _fmtMB(int bytes) => '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';

/// 首页排列切换栏与快捷目录条的吸顶代理：滚动时始终留在分类列表上方。
class _CatalogStickyHeader extends SliverPersistentHeaderDelegate {
  final double height;
  final Widget child;
  const _CatalogStickyHeader({required this.height, required this.child});

  @override
  double get minExtent => height;
  @override
  double get maxExtent => height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => child;

  @override
  bool shouldRebuild(covariant _CatalogStickyHeader oldDelegate) =>
      oldDelegate.height != height || oldDelegate.child != child;
}

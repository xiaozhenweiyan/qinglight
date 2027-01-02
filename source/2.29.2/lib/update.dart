import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'version.dart';

class UpdateInfo {
  final int versionCode;
  final String versionName;
  final String apk;
  final String notes;
  const UpdateInfo({
    required this.versionCode,
    required this.versionName,
    required this.apk,
    this.notes = '',
  });
}

/// 检查更新的结果：区分「已是最新」「发现新版本」「检查失败」三种情况，
/// 避免网络异常被静默当作“已是最新”，导致用户以为没有新版本。
class UpdateCheckResult {
  final UpdateInfo? info;
  final String? error;
  const UpdateCheckResult({this.info, this.error});
  bool get hasUpdate => info != null;
  bool get failed => error != null;
}

/// 下载结果：成功时 path 非空，失败时 error 给出明确原因。
class UpdateDownloadResult {
  final String? path;
  final String? error;
  const UpdateDownloadResult({this.path, this.error});
  bool get ok => path != null && path!.isNotEmpty;
}

/// 单个下载源的测速结果，用于让用户看到「正在测哪个源、有多快」。
class UpdateSpeedProbe {
  final String name;
  final String url;
  final bool ok;
  final int bps;
  final int latencyMs;
  const UpdateSpeedProbe({
    required this.name,
    required this.url,
    required this.ok,
    required this.bps,
    required this.latencyMs,
  });

        String get speedLabel {
          if (!ok) return '不可用';
          if (bps <= 0) return '默认';
          if (bps >= 1024 * 1024) return '${(bps / (1024 * 1024)).toStringAsFixed(1)} MB/s';
          return '${(bps / 1024).toStringAsFixed(0)} KB/s';
        }

  factory UpdateSpeedProbe.fromMap(Map<dynamic, dynamic> m) => UpdateSpeedProbe(
        name: (m['name'] as String?) ?? '下载源',
        url: (m['url'] as String?) ?? '',
        ok: m['ok'] == true,
        bps: (m['bps'] as num?)?.toInt() ?? 0,
        latencyMs: (m['latencyMs'] as num?)?.toInt() ?? 0,
      );
}

/// 慢源切换判定（与原生下载循环保持一致）：
/// 首轮给足 12 秒宽限，只有「连续 3 秒零字节」或「12 秒内不足 256KB」才换源，
/// 避免把 GitHub Pages 偶发的前几秒抖动误判为源不可用、把用户推到龟速代理。
bool shouldSwitchSource({
  required bool firstRound,
  required int elapsedMs,
  required int receivedBytes,
  required int stalledMs,
}) =>
    stalledMs >= 3000 ||
    (firstRound && elapsedMs >= 12000 && receivedBytes < 256 * 1024);

/// 访问发布站点 version.json 比对版本，发现新版本后由原生层下载并拉起安装。
class UpdateChecker {
  static const String base = 'https://xiaozhenweiyan.github.io/qinglight';
  static const String shareCode = '';
  static const MethodChannel _channel = MethodChannel('com.qinglight.qinglight/update');
  static const MethodChannel _events = MethodChannel('com.qinglight.qinglight/updateEvents');

  /// 仅供测试注入：替换真实的清单请求，避免 widget 测试打网络。
  static Future<UpdateCheckResult> Function()? debugCheck;
  static Future<List<UpdateSpeedProbe>> Function(UpdateInfo info)? debugProbe;
  static Future<UpdateDownloadResult> Function(
    UpdateInfo info, {
    void Function(double progress)? onProgress,
    void Function({int received, int total, int bps})? onStats,
    void Function(String kind, Map<dynamic, dynamic> data)? onStatus,
  })? debugDownload;

  /// 清单地址不带 sharecode：GitHub Pages 无需参数。
  static String metaUrl() => '$base/version.json';

  static String apkUrl(String apk) => '$base/$apk';

  /// 候选下载源（按实测速度排序，原生层不再做任何预检测速）：
  /// GitHub Pages 实测最快（约 8~24MB/s），其次是 GitHub Release，
  /// 免费镜像代理只在前面都失败时兜底。jsDelivr 对 >20MB 的 APK 返回 403，已移除。
  static List<String> apkUrls(UpdateInfo info) {
    final name = info.apk;
    final ver = info.versionName.replaceAll(RegExp(r'[^0-9.]'), '');
    final release =
        'https://github.com/xiaozhenweiyan/qinglight/releases/download/v$ver/$name';
    return <String>[
      apkUrl(name),
      release,
      'https://gh-proxy.com/$release',
      'https://ghproxy.net/$release',
    ];
  }

  /// 备用清单地址（jsDelivr 镜像，仅用于小体积 version.json），当 Pages 访问异常时回退。
  static String metaFallbackUrl() =>
      'https://cdn.jsdelivr.net/gh/xiaozhenweiyan/qinglight@main/version.json';

  /// 解析站点 version.json；返回 null 表示当前已是最新版本。
  static UpdateInfo? parse(String body, {int? currentBuild}) {
    try {
      final data = jsonDecode(body);
      if (data is! Map<String, dynamic>) return null;
      final code = (data['versionCode'] as num?)?.toInt() ?? 0;
      final name = ((data['versionName'] as String?) ?? '').trim();
      // 双保险：即使 versionCode 配错，同版本号名称也不应提示更新（曾出现 2.04 反复提示下载 2.04）
      if (name == appDisplayVersion || name == appVersion) return null;
      if (code <= (currentBuild ?? appBuild)) return null;
      return UpdateInfo(
        versionCode: code,
        versionName: (data['versionName'] as String?) ?? '',
        apk: (data['apk'] as String?) ?? 'qinglight-$appVersion.apk',
        notes: (data['notes'] as String?) ?? '',
      );
    } catch (_) {
      return null;
    }
  }

  /// 检查更新并返回详细结果。内部最多尝试 2 次（首次失败后重试一次），
  /// 修复个别网络抖动时“检测不到新版本”的问题。
  /// 超时压到 3s / 3s / 6s：冷启动网络不好时尽快失败交给上层重试，
  /// 而不是让用户对着「没有反应」等上十几秒。
  static Future<UpdateCheckResult> checkDetailed({
    String? url,
    int? currentBuild,
    int retries = 1,
  }) async {
    if (debugCheck != null) return debugCheck!();
    var lastError = '网络异常';
    for (var attempt = 0; attempt <= retries; attempt++) {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 3);
      try {
        final req = await client
            .getUrl(Uri.parse(url ?? metaUrl()))
            .timeout(const Duration(seconds: 3));
        req.headers.set(HttpHeaders.cacheControlHeader, 'no-cache');
        final res = await req.close().timeout(const Duration(seconds: 6));
        if (res.statusCode != 200) {
          lastError = '服务器返回 ${res.statusCode}';
          await res.drain<void>().catchError((_) {});
          continue;
        }
        final body = await utf8.decoder.bind(res).join().timeout(const Duration(seconds: 6));
        return UpdateCheckResult(info: parse(body, currentBuild: currentBuild));
      } catch (e) {
        lastError = e is TimeoutException ? '请求超时' : '无法连接更新服务器';
      } finally {
        client.close();
      }
    }
    // 主地址失败后尝试备用清单（jsDelivr 镜像，只用于小体积 version.json）
    if (url == null) {
      final client2 = HttpClient();
      client2.connectionTimeout = const Duration(seconds: 3);
      try {
        final req = await client2
            .getUrl(Uri.parse(metaFallbackUrl()))
            .timeout(const Duration(seconds: 3));
        final res = await req.close().timeout(const Duration(seconds: 6));
        if (res.statusCode == 200) {
          final body = await utf8.decoder.bind(res).join().timeout(const Duration(seconds: 6));
          return UpdateCheckResult(info: parse(body, currentBuild: currentBuild));
        }
      } catch (_) {
      } finally {
        client2.close();
      }
    }
    return UpdateCheckResult(error: lastError);
  }

  /// 兼容旧调用：返回 null 表示当前已是最新版本（或检查失败）。
  static Future<UpdateInfo?> check({String? url, int? currentBuild}) async {
    final r = await checkDetailed(url: url, currentBuild: currentBuild);
    return r.info;
  }

  /// 源名称：在弹层里显示人类可读的下载源，而不是一长串 URL。
  static String sourceName(String url) {
    if (url.startsWith(base)) return 'GitHub Pages';
    if (url.startsWith('https://github.com/')) return 'GitHub Release';
    if (url.contains('gh-proxy.com')) return '镜像 1';
    if (url.contains('ghproxy.net')) return '镜像 2';
    return '下载源';
  }

  /// 并行首包测速（原生层最多 2.5 秒），返回按速度降序排列的候选源。
  /// 只读取每个源的前 64KB，不会把 23MB 完整拉一遍，避免重演串行预测速的等待。
  static Future<List<UpdateSpeedProbe>> probeSources(UpdateInfo info) async {
    if (debugProbe != null) return debugProbe!(info);
    final urls = apkUrls(info);
    try {
      final res = await _channel.invokeMethod<Map<dynamic, dynamic>>('probeSources', {
        'urls': urls,
        'names': urls.map(sourceName).toList(),
      });
      final list = (res?['sources'] as List?) ?? const [];
      final probes = list
          .whereType<Map<dynamic, dynamic>>()
          .map(UpdateSpeedProbe.fromMap)
          .toList()
        ..sort((a, b) => b.bps.compareTo(a.bps));
      if (probes.isNotEmpty) return probes;
    } on PlatformException catch (_) {
    } catch (_) {
    }
    // 测速通道不可用时退回默认顺序，由下载过程实时反馈
    return urls
        .asMap()
        .entries
        .map((e) => UpdateSpeedProbe(
              name: sourceName(e.value),
              url: e.value,
              ok: true,
              bps: 0,
              latencyMs: 0,
            ))
        .toList();
  }

  /// 由原生层下载 APK 到应用私有目录，回调 0~1 的进度、实时速率与源切换状态。
  static Future<UpdateDownloadResult> download(
    UpdateInfo info, {
    void Function(double progress)? onProgress,
    void Function({int received, int total, int bps})? onStats,
    void Function(String kind, Map<dynamic, dynamic> data)? onStatus,
    List<UpdateSpeedProbe>? probes,
  }) async {
    if (debugDownload != null) {
      return debugDownload!(
        info,
        onProgress: onProgress,
        onStats: onStats,
        onStatus: onStatus,
      );
    }
    _events.setMethodCallHandler((call) async {
      final args = call.arguments;
      if (args is! Map) return;
      if (call.method == 'progress') {
        final v = args['progress'];
        if (v is num && onProgress != null) {
          onProgress(v.toDouble().clamp(0.0, 1.0));
        }
        onStats?.call(
          received: (args['received'] as num?)?.toInt() ?? 0,
          total: (args['total'] as num?)?.toInt() ?? 0,
          bps: (args['bps'] as num?)?.toInt() ?? 0,
        );
      } else if (call.method == 'speed') {
        onStats?.call(bps: (args['bps'] as num?)?.toInt() ?? 0);
      } else if ((call.method == 'source' || call.method == 'switch') && onStatus != null) {
        onStatus(call.method, args);
      }
    });
    try {
      final probeList = probes ?? const <UpdateSpeedProbe>[];
      final ordered = probeList.isEmpty
          ? apkUrls(info)
          : <String>[
              ...probeList.map((e) => e.url),
              ...apkUrls(info).where((u) => !probeList.any((e) => e.url == u)),
            ];
      final path = await _channel.invokeMethod<String>('downloadApk', {
        'url': apkUrl(info.apk),
        'urls': apkUrls(info),
        'orderedUrls': ordered,
        'orderedNames': ordered.map(sourceName).toList(),
        'fileName': info.apk,
      });
      return UpdateDownloadResult(path: path);
    } on PlatformException catch (e) {
      return UpdateDownloadResult(error: e.message ?? e.code);
    } catch (_) {
      return UpdateDownloadResult(error: '下载失败');
    }
  }

  /// 拉起系统安装器；返回是否成功调起。
  static Future<bool> install(String path) async {
    try {
      final ok = await _channel.invokeMethod<bool>('installApk', {'path': path});
      return ok == true;
    } on PlatformException {
      return false;
    } catch (_) {
      return false;
    }
  }
}

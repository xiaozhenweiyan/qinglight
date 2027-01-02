import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qinglight/layout.dart';
import 'package:qinglight/main.dart';
import 'package:qinglight/store.dart';
import 'package:qinglight/update.dart';
import 'package:qinglight/version.dart';

/// 2.29：并行源测速可见、实时速度反馈、放宽慢源切换阈值。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final w = TestWidgetsFlutterBinding.instance;

  const newer = UpdateInfo(
    versionCode: appBuild + 5,
    versionName: 'alpha 9.99',
    apk: 'qinglight-9.99.apk',
    notes: '下载源测速与实时速度反馈',
  );

  final probes = [
    const UpdateSpeedProbe(
      name: 'GitHub Pages', url: 'https://xiaozhenweiyan.github.io/qinglight/qinglight-9.99.apk',
      ok: true, bps: 25 * 1024 * 1024, latencyMs: 280,
    ),
    const UpdateSpeedProbe(
      name: 'GitHub Release', url: 'https://github.com/xiaozhenweiyan/qinglight/releases/download/v9.99/qinglight-9.99.apk',
      ok: false, bps: 0, latencyMs: 1800,
    ),
    const UpdateSpeedProbe(
      name: '镜像 1', url: 'https://gh-proxy.com/https://github.com/x/qinglight/releases/download/v9.99/qinglight-9.99.apk',
      ok: true, bps: 48 * 1024, latencyMs: 1400,
    ),
    const UpdateSpeedProbe(
      name: '镜像 2', url: 'https://ghproxy.net/https://github.com/x/qinglight/releases/download/v9.99/qinglight-9.99.apk',
      ok: true, bps: 10 * 1024, latencyMs: 1700,
    ),
  ];

  setUp(() async {
    await Store.init();
    Store.set('notes', []);
    Store.set('accent', 'auto');
    Store.set('layout', layoutGrid);
    w.window.physicalSizeTestValue = const Size(390, 844);
    w.window.devicePixelRatioTestValue = 1.0;
  });

  tearDown(() {
    UpdateChecker.debugCheck = null;
    UpdateChecker.debugProbe = null;
    UpdateChecker.debugDownload = null;
    w.window.clearPhysicalSizeTestValue();
    w.window.clearDevicePixelRatioTestValue();
  });

  test('慢源判定给足 12 秒宽限，但仍能识别真慢源', () {
    expect(shouldSwitchSource(
      firstRound: true, elapsedMs: 11000, receivedBytes: 200 * 1024, stalledMs: 0,
    ), isFalse);
    expect(shouldSwitchSource(
      firstRound: true, elapsedMs: 11000, receivedBytes: 600 * 1024, stalledMs: 0,
    ), isFalse);
    // 12 秒仍不足 384KB，属于明显龟速源
    expect(shouldSwitchSource(
      firstRound: true, elapsedMs: 12000, receivedBytes: 200 * 1024, stalledMs: 0,
    ), isTrue);
    // 连续 4 秒零字节才切源
    expect(shouldSwitchSource(
      firstRound: true, elapsedMs: 6000, receivedBytes: 100 * 1024, stalledMs: 3000,
    ), isFalse);
    expect(shouldSwitchSource(
      firstRound: true, elapsedMs: 6000, receivedBytes: 100 * 1024, stalledMs: 4000,
    ), isTrue);
    // 非首轮只看连续零字节
    expect(shouldSwitchSource(
      firstRound: false, elapsedMs: 25000, receivedBytes: 100 * 1024, stalledMs: 0,
    ), isFalse);
  });

  test('逐级验证：最快源可用就只测它，不通才测其余备用源', () async {
    const channel = MethodChannel('com.qinglight.qinglight/update');
    final calls = <List<String>>[];
    final minBpsList = <int>[];
    var fastOk = true;
    channel.setMockMethodCallHandler((call) async {
      if (call.method != 'probeSources') return null;
      final urls = List<String>.from(call.arguments['urls'] as List);
      calls.add(urls);
      minBpsList.add((call.arguments['minBps'] as num?)?.toInt() ?? 0);
      final ok = urls.length == 1 ? fastOk : true;
      return {
        'sources': [
          for (final u in urls)
            {
              'name': UpdateChecker.sourceName(u),
              'url': u,
              'ok': ok,
              'bps': ok ? 8 * 1024 * 1024 : 0,
              'latencyMs': 300,
            },
        ],
      };
    });
    addTearDown(() => channel.setMockMethodCallHandler(null));

    final first = await UpdateChecker.probeSources(newer);
    expect(calls.length, 1);
    expect(calls.first.length, 1); // 只单独测已知最快源
    expect(minBpsList.first, fastSourceMinBps); // 必须达高速门槛才直接开下
    expect(first.length, 1);
    expect(first.first.url.contains('fastly.jsdelivr.net'), true);

    calls.clear();
    minBpsList.clear();
    fastOk = false;
    final fallback = await UpdateChecker.probeSources(newer);
    expect(calls.length, 2);
    expect(calls.first.length, 1);
    expect(calls.last.length, 5); // 最快源未达门槛，才测其余全部备用源
    expect(minBpsList.last, 0);
    expect(fallback.length, 6);
  });

  test('全部备用源保留，最快源优先、Pages 永远兜底', () {
    final urls = UpdateChecker.apkUrls(newer);
    expect(urls.length, 6);
    expect(urls.first.contains('fastly.jsdelivr.net'), true);
    expect(urls.last, 'https://xiaozhenweiyan.github.io/qinglight/qinglight-9.99.apk');
    expect(urls.any((u) => u.contains('gh-proxy.org')), true);
    expect(urls.any((u) => u.contains('gh-proxy.com')), true);
    expect(urls.any((u) => u.contains('ghproxy.net')), true);
    expect(urls.any((u) => u.contains('releases/download')), true);

    // 只有最快源测速通过时：它排第一，慢源保持全部备用顺序，Pages 最后
    final onlyFast = [
      UpdateSpeedProbe(name: '高速镜像', url: urls.first, ok: true, bps: 10 * 1024 * 1024, latencyMs: 210),
    ];
    final ordered = UpdateChecker.orderedDownloadUrls(onlyFast, newer);
    expect(ordered.length, urls.length);
    expect(ordered.first, urls.first);
    expect(ordered.last, urls.last);

    // 最快源挂掉、备用源测出速度时：可用源按速度降序，不可用源后置，Pages 兜底
    final fallbackProbes = [
      UpdateSpeedProbe(name: '高速镜像', url: urls.first, ok: false, bps: 0, latencyMs: 5000),
      UpdateSpeedProbe(name: '镜像 1', url: urls[2], ok: true, bps: 2 * 1024 * 1024, latencyMs: 900),
      UpdateSpeedProbe(name: '镜像 2', url: urls[3], ok: true, bps: 30 * 1024, latencyMs: 1200),
    ];
    final ordered2 = UpdateChecker.orderedDownloadUrls(fallbackProbes, newer);
    expect(ordered2, [
      urls[2], // gh-proxy.org 最快
      urls[3], // 次快的备用镜像
      urls[1], // 未测的 Release 随后
      urls[4], // 未测的慢镜像
      urls[0], // 未达门槛的高速源沉后
      urls[5], // Pages 永远兜底
    ]);
  });

  test('测速结果与源名称可读', () {
    expect(probes[0].speedLabel, '25.0 MB/s');
    expect(probes[1].speedLabel, '不可用');
    expect(probes[2].speedLabel, '48 KB/s');
    expect(UpdateChecker.sourceName(probes[0].url), 'GitHub Pages');
    expect(UpdateChecker.sourceName(probes[1].url), 'GitHub Release');
    expect(UpdateChecker.sourceName(probes[2].url), '镜像 1');
    expect(UpdateChecker.sourceName(probes[3].url), '镜像 2');
    expect(UpdateChecker.sourceName('https://fastly.jsdelivr.net/gh/xiaozhenweiyan/qinglight@main/qinglight-9.99.apk'), '高速镜像');
    expect(UpdateChecker.metaFallbackUrl().contains('fastly.jsdelivr.net'), true);
  });

  testWidgets('点击立即更新先测速并展示结果，下载中显示当前源、实时速度与切源提示', (tester) async {
    final probeGate = Completer<void>();
    final downloadGate = Completer<void>();

    UpdateChecker.debugCheck = () async => const UpdateCheckResult(info: newer);
    UpdateChecker.debugProbe = (_) async {
      await probeGate.future;
      return probes;
    };
    UpdateChecker.debugDownload = (info, {onProgress, onStats, onStatus}) async {
      onStatus?.call('source', {'name': 'GitHub Pages'});
      onProgress?.call(0.5);
      onStats?.call(received: 12 * 1024 * 1024, total: 24 * 1024 * 1024, bps: 12 * 1024 * 1024);
      onStatus?.call('switch', {
        'reason': '当前源响应慢，正在切换到 镜像 1',
        'next': '镜像 1',
      });
      await downloadGate.future;
      return const UpdateDownloadResult(path: '/tmp/fake.apk');
    };

    await tester.pumpWidget(const QingLightApp());
    await tester.pumpAndSettle();
    expect(find.text('立即更新'), findsOneWidget);
    await tester.tap(find.text('立即更新'));
    await tester.pump();

    // 测速阶段立刻给出可见反馈，不让用户干等
    expect(find.text('正在测试下载源速度…'), findsOneWidget);

    probeGate.complete();
    await tester.pumpAndSettle();
    expect(find.text('下载源测速'), findsOneWidget);
    expect(find.text('25.0 MB/s'), findsOneWidget);
    expect(find.text('不可用'), findsOneWidget);
    expect(find.text('48 KB/s'), findsOneWidget);
    expect(find.text('10 KB/s'), findsOneWidget);

    // 下载中的实时速度、已下大小与切源提示
    expect(find.text('12.0 MB/s'), findsOneWidget);
    expect(find.text('12.0 MB / 24.0 MB'), findsOneWidget);
    expect(find.text('当前源响应慢，正在切换到 镜像 1'), findsOneWidget);

    downloadGate.complete();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

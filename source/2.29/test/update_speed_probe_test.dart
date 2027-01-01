import 'dart:async';

import 'package:flutter/material.dart';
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

  test('慢源判定不再误杀 Pages 前几秒抖动，但仍能识别真慢源', () {
    // 旧逻辑 5 秒 <300KB 就换源；新逻辑首轮给足 12 秒宽限
    expect(shouldSwitchSource(
      firstRound: true, elapsedMs: 5000, receivedBytes: 200 * 1024, stalledMs: 0,
    ), isFalse);
    expect(shouldSwitchSource(
      firstRound: true, elapsedMs: 11000, receivedBytes: 600 * 1024, stalledMs: 0,
    ), isFalse);
    // 12 秒仍不足 256KB，属于明显龟速源
    expect(shouldSwitchSource(
      firstRound: true, elapsedMs: 12000, receivedBytes: 200 * 1024, stalledMs: 0,
    ), isTrue);
    // 连续 3 秒零字节立即切源
    expect(shouldSwitchSource(
      firstRound: true, elapsedMs: 4000, receivedBytes: 100 * 1024, stalledMs: 3000,
    ), isTrue);
    // 非首轮只看连续零字节
    expect(shouldSwitchSource(
      firstRound: false, elapsedMs: 12000, receivedBytes: 100 * 1024, stalledMs: 0,
    ), isFalse);
  });

  test('测速结果与源名称可读', () {
    expect(probes[0].speedLabel, '25.0 MB/s');
    expect(probes[1].speedLabel, '不可用');
    expect(probes[2].speedLabel, '48 KB/s');
    expect(UpdateChecker.sourceName(probes[0].url), 'GitHub Pages');
    expect(UpdateChecker.sourceName(probes[1].url), 'GitHub Release');
    expect(UpdateChecker.sourceName(probes[2].url), '镜像 1');
    expect(UpdateChecker.sourceName(probes[3].url), '镜像 2');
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

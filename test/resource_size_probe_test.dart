import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sniffingbrowser/features/sniffer/data/resource_size_probe.dart';
import 'package:sniffingbrowser/features/sniffer/data/sniffer_service.dart';
import 'package:sniffingbrowser/features/sniffer/domain/media_item.dart';
import 'package:sniffingbrowser/features/sniffer/domain/media_type.dart';

void main() {
  test('只有图片 / 视频 / 音频参与探测，HLS / DASH 豁免', () {
    expect(ResourceSizeProbe.isProbeable(MediaType.image), isTrue);
    expect(ResourceSizeProbe.isProbeable(MediaType.video), isTrue);
    expect(ResourceSizeProbe.isProbeable(MediaType.audio), isTrue);
    expect(ResourceSizeProbe.isProbeable(MediaType.hls), isFalse);
    expect(ResourceSizeProbe.isProbeable(MediaType.dash), isFalse);
  });

  test('并发上限 3：10 个探测同时发起，同一时刻最多 3 个在跑', () async {
    int active = 0;
    int peak = 0;
    final ResourceSizeProbe probe = ResourceSizeProbe(
      maxConcurrent: 3,
      fetcher: (MediaItem _) async {
        active++;
        peak = active > peak ? active : peak;
        await Future<void>.delayed(const Duration(milliseconds: 20));
        active--;
        return 2048;
      },
    );

    await Future.wait<void>(
      List<Future<void>>.generate(10, (int i) async {
        await probe.probe(_item('https://a.com/$i.jpg'));
      }),
    );
    expect(peak, 3);
  });

  group('SnifferService 小资源过滤', () {
    late int threshold;
    late ResourceSizeProbe probe;
    late SnifferService sniffer;

    setUp(() {
      threshold = 1024 * 1024;
      probe = ResourceSizeProbe(
        fetcher: (MediaItem item) async {
          return item.url.contains('small') ? 512 : 5 * 1024 * 1024;
        },
      );
      sniffer = SnifferService(sizeProbe: probe, minSizeBytes: () => threshold);
    });

    tearDown(() => sniffer.dispose());

    test('小于阈值的图片不入列表', () async {
      sniffer.capture(url: 'https://a.com/small.jpg');
      await _settle();
      expect(sniffer.count, 0);
    });

    test('大于阈值的图片正常入列表', () async {
      sniffer.capture(url: 'https://a.com/big.jpg');
      await _settle();
      expect(sniffer.count, 1);
      expect(sniffer.items.first.contentLength, isNull);
    });

    test('探测失败（返回 null）时放行', () async {
      final ResourceSizeProbe failing = ResourceSizeProbe(
        fetcher: (MediaItem _) async => null,
      );
      final SnifferService s = SnifferService(
        sizeProbe: failing,
        minSizeBytes: () => threshold,
      );
      s.capture(url: 'https://a.com/small.jpg');
      await _settle();
      expect(s.count, 1);
      s.dispose();
    });

    test('探测本身抛异常时放行', () async {
      final ResourceSizeProbe throwing = ResourceSizeProbe(
        fetcher: (MediaItem _) => throw StateError('probe crashed'),
      );
      final SnifferService s = SnifferService(
        sizeProbe: throwing,
        minSizeBytes: () => threshold,
      );
      s.capture(url: 'https://a.com/small.jpg');
      await _settle();
      // 异常按「拿不到大小」处理：条目照常入列，探测中的 id 也被清理。
      expect(s.count, 1);
      expect(s.items.first.url, 'https://a.com/small.jpg');
      s.dispose();
    });

    test('HLS 不探测，直接入列表', () async {
      sniffer.capture(url: 'https://a.com/small.m3u8');
      await _settle();
      expect(sniffer.count, 1);
    });

    test('阈值为 0 时关闭过滤，同步入列表', () async {
      threshold = 0;
      sniffer.capture(url: 'https://a.com/small.jpg');
      expect(sniffer.count, 1);
      await _settle();
      expect(sniffer.count, 1);
    });

    test('clear 后在途探测结果不回填', () async {
      final CompleterProbe slow = CompleterProbe();
      final SnifferService s = SnifferService(
        sizeProbe: slow.probe,
        minSizeBytes: () => threshold,
      );
      s.capture(url: 'https://a.com/big.jpg');
      s.clear();
      slow.complete(5 * 1024 * 1024);
      await _settle();
      expect(s.count, 0);
      s.dispose();
    });
  });
}

Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 50));

MediaItem _item(String url) => MediaItem(
  id: url,
  url: url,
  type: MediaType.image,
  firstSeenAt: DateTime.now(),
);

/// 可控完成时间的探测器，用来模拟「切页时 HEAD 还在飞」。
class CompleterProbe {
  CompleterProbe() {
    probe = ResourceSizeProbe(fetcher: (MediaItem _) => _completer.future);
  }

  final Completer<int?> _completer = Completer<int?>();
  late final ResourceSizeProbe probe;

  void complete(int size) => _completer.complete(size);
}

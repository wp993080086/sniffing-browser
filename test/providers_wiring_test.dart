import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sniffingbrowser/app/providers.dart';
import 'package:sniffingbrowser/core/platform/storage_paths.dart';
import 'package:sniffingbrowser/features/downloader/data/download_queue.dart';
import 'package:sniffingbrowser/features/settings/data/app_settings.dart';
import 'package:sniffingbrowser/features/transcoder/data/transcode_engine.dart';
import 'package:sniffingbrowser/features/transcoder/data/transcode_queue.dart';
import 'package:sniffingbrowser/features/transcoder/domain/transcode_job.dart';

/// 永远不可用的引擎：让 enqueue 触发 notifyListeners 后任务立即失败，
/// 避免测试机上真的跑起 ffmpeg。
class _UnavailableEngine extends TranscodeEngine {
  @override
  Future<bool> isAvailable() async => false;

  @override
  Future<void> run({
    required String inputPath,
    required String outputPath,
    required TranscodeKind kind,
    required void Function(double progress) onProgress,
    required void Function() isCancelled,
    String? secondaryInputPath,
  }) => throw UnsupportedError('测试环境无引擎');

  @override
  Future<void> cancel(String jobId) async {}
}

/// 回归测试：downloadQueueProvider 不得 watch transcodeQueueProvider。
///
/// Riverpod 的 ChangeNotifierProvider 每次 notifyListeners 都会让依赖它的
/// provider 重建。转码入队第一次通知时，下载队列会被替换成一个全新的空
/// 实例——用户视角就是「点了转换为 MP3，下载页和下载库全部变空」
/// （磁盘记录其实还在）。
void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('sniffing_wiring_test');
    await StoragePaths.initWithRoot(root);
  });

  tearDown(() async {
    await root.delete(recursive: true);
  });

  test('转码队列通知不会替换已存在的下载队列实例', () {
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        appSettingsProvider.overrideWith(
          (Ref ref) => AppSettings(file: File('${root.path}/settings.json')),
        ),
        transcodeQueueProvider.overrideWith(
          (Ref ref) => TranscodeQueue(engine: _UnavailableEngine()),
        ),
      ],
    );
    addTearDown(container.dispose);

    final DownloadQueue before = container.read(downloadQueueProvider);
    expect(before.visibleTasks, isEmpty);

    // 任何一次转码队列通知都不应让 downloadQueueProvider 重建。
    container.read(transcodeQueueProvider).enqueue(
          sourcePath: '${root.path}/video.mp4',
          kind: TranscodeKind.audioToMp3,
        );

    final DownloadQueue after = container.read(downloadQueueProvider);
    expect(identical(before, after), isTrue,
        reason: '转码队列 notifyListeners 触发了 downloadQueueProvider 重建，'
            '下载任务实例被换成空队列');
  });
}

import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sniffingbrowser/core/platform/storage_paths.dart';
import 'package:sniffingbrowser/features/downloader/data/download_queue.dart';
import 'package:sniffingbrowser/features/downloader/data/download_store.dart';
import 'package:sniffingbrowser/features/downloader/data/file_downloader.dart';
import 'package:sniffingbrowser/features/downloader/domain/download_status.dart';
import 'package:sniffingbrowser/features/downloader/domain/download_task.dart';
import 'package:sniffingbrowser/features/sniffer/domain/media_item.dart';
import 'package:sniffingbrowser/features/sniffer/domain/media_type.dart';

/// 页头「全部开始 / 清空内容」的队列行为。
class _SlowAdapter implements HttpClientAdapter {
  const _SlowAdapter(this.delay);

  final Duration delay;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    await Future<void>.delayed(delay);
    return ResponseBody.fromBytes(
      Uint8List(16),
      200,
      headers: <String, List<String>>{
        Headers.contentLengthHeader: <String>['16'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('queue_bulk_test');
    await StoragePaths.initWithRoot(root);
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  Future<void> waitFor(bool Function() ready) async {
    for (int i = 0; i < 100 && !ready(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }

  test('全部开始会恢复暂停、重试失败与已取消的任务', () async {
    final DownloadQueue queue = DownloadQueue(
      downloader: FileDownloader(
        dio: Dio()
          ..httpClientAdapter = const _SlowAdapter(Duration(milliseconds: 800)),
      ),
    );
    addTearDown(queue.dispose);

    final List<DownloadTask> tasks = <DownloadTask>[
      for (int i = 1; i <= 5; i++)
        queue.enqueue(
          MediaItem(
            id: 'm$i',
            url: 'https://example.com/$i.mp4',
            type: MediaType.video,
            firstSeenAt: DateTime.now(),
            fileName: '$i.mp4',
          ),
        ),
    ];
    // 并发上限 3：前三条在跑，后两条还没起请求。
    expect(
      tasks
          .take(3)
          .every((DownloadTask t) => t.status == DownloadStatus.running),
      isTrue,
    );

    final DownloadTask paused = tasks[0];
    final DownloadTask canceled = tasks[1];
    final DownloadTask running = tasks[2];
    final DownloadTask failed = tasks[3];
    final DownloadTask done = tasks[4];

    queue.pause(paused.id);
    await waitFor(() => paused.status == DownloadStatus.paused);
    queue.cancel(canceled.id);
    await waitFor(() => canceled.status == DownloadStatus.canceled);
    failed.fail('网络错误');
    done.complete('${root.path}/done.mp4', containerExt: 'mp4');

    queue.startAll();

    expect(paused.status, isNot(DownloadStatus.paused));
    expect(canceled.status, isNot(DownloadStatus.canceled));
    expect(failed.status, isNot(DownloadStatus.failed));
    expect(canceled.error, isNull);
    expect(failed.error, isNull);
    // 运行中 / 已完成的不能被重新排队。
    expect(running.status, DownloadStatus.running);
    expect(done.status, DownloadStatus.completed);
  });

  test('清空内容会移除全部任务并删除已下载文件', () async {
    final File saved = File('${root.path}/a.mp4');
    await saved.writeAsBytes(<int>[1, 2, 3]);

    final DownloadTask done = DownloadTask(
      id: 'done',
      mediaId: 'm-done',
      url: 'https://example.com/done.mp4',
      type: MediaType.video,
      fileName: 'done.mp4',
      createdAt: DateTime(2026, 12, 3),
    )..setStatus(DownloadStatus.completed);
    done.savedPath = saved.path;
    final DownloadTask failed = DownloadTask(
      id: 'failed',
      mediaId: 'm-failed',
      url: 'https://example.com/failed.mp4',
      type: MediaType.video,
      fileName: 'failed.mp4',
      createdAt: DateTime(2026, 12, 3),
    )..setStatus(DownloadStatus.failed);

    final DownloadStore store = DownloadStore(
      file: File('${root.path}/download_tasks.json'),
    );
    await store.save(<DownloadTask>[done, failed]);
    final DownloadQueue queue = DownloadQueue(store: store);
    addTearDown(queue.dispose);
    await queue.restore();
    final Directory work = StoragePaths.tempDirFor('failed');
    await work.create(recursive: true);

    final int deleted = await queue.clearAll();
    for (int i = 0; i < 100 && await work.exists(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }

    expect(queue.tasks, isEmpty);
    expect(deleted, 1);
    expect(await saved.exists(), isFalse);
    expect(await work.exists(), isFalse);
  });

  test('按状态清空：完成项只删已完成，失败项删失败与已取消', () async {
    final List<File> files = <File>[
      File('${root.path}/done.mp4'),
      File('${root.path}/failed.mp4'),
      File('${root.path}/canceled.mp4'),
    ];
    for (final File file in files) {
      await file.writeAsBytes(<int>[1]);
    }

    DownloadTask build(String id, DownloadStatus status) {
      final DownloadTask t = DownloadTask(
        id: id,
        mediaId: 'm-$id',
        url: 'https://example.com/$id.mp4',
        type: MediaType.video,
        fileName: '$id.mp4',
        createdAt: DateTime(2026, 12, 3),
      )..setStatus(status);
      t.savedPath = '${root.path}/$id.mp4';
      return t;
    }

    final DownloadStore store = DownloadStore(
      file: File('${root.path}/download_tasks.json'),
    );
    await store.save(<DownloadTask>[
      build('done', DownloadStatus.completed),
      build('failed', DownloadStatus.failed),
      build('canceled', DownloadStatus.canceled),
    ]);
    final DownloadQueue queue = DownloadQueue(store: store);
    addTearDown(queue.dispose);
    await queue.restore();

    final int doneDeleted = await queue.clearWhere(
      (DownloadTask t) => t.status == DownloadStatus.completed,
    );
    expect(doneDeleted, 1);
    expect(queue.tasks.map((DownloadTask t) => t.id).toList(), <String>[
      'failed',
      'canceled',
    ]);
    expect(await files[0].exists(), isFalse);
    expect(await files[1].exists(), isTrue);

    final int failedDeleted = await queue.clearWhere(
      (DownloadTask t) =>
          t.status == DownloadStatus.failed ||
          t.status == DownloadStatus.canceled,
    );
    expect(failedDeleted, 2);
    expect(queue.tasks, isEmpty);
    expect(await files[1].exists(), isFalse);
    expect(await files[2].exists(), isFalse);
  });
}

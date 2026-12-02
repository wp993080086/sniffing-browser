import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/theme/app_bar.dart';
import '../../transcoder/presentation/transcode_page.dart';
import '../data/download_queue.dart';
import '../domain/download_task.dart';
import 'download_tile.dart';
import 'library_page.dart';

class DownloadPage extends ConsumerWidget {
  const DownloadPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DownloadQueue queue = ref.watch(downloadQueueProvider);
    // 伴随任务（DASH 自动补的音频轨）不单独展示，它只是合并的中间产物。
    final List<DownloadTask> tasks = queue.visibleTasks;

    return Scaffold(
      appBar: AppAppBar(
        titleText: '下载',
        actions: <Widget>[
          // 下载库只看已落盘的产物，和这个「任务列表」是两个视角。
          IconButton(
            tooltip: '下载库',
            icon: const Icon(Icons.folder_open_outlined),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (BuildContext context) => const LibraryPage(),
              ),
            ),
          ),
          // 转换任务独立成页：它和下载记录解耦，移除下载记录后仍能在这里看到。
          Consumer(
            builder: (BuildContext context, WidgetRef ref, Widget? child) {
              final int active = ref.watch(transcodeQueueProvider).activeCount;
              return IconButton(
                tooltip: '转换',
                icon: active > 0
                    ? Badge(
                        label: Text('$active'),
                        child: const Icon(Icons.sync_alt),
                      )
                    : const Icon(Icons.sync_alt),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (BuildContext context) => const TranscodePage(),
                  ),
                ),
              );
            },
          ),
          if (tasks.any((DownloadTask t) => t.status.isFinished))
            TextButton(
              onPressed: () => ref.read(downloadQueueProvider).clearFinished(),
              child: const Text('清空已完成', style: TextStyle(fontSize: 12)),
            ),
        ],
      ),
      body: tasks.isEmpty
          ? const _Empty()
          // 稿子 .dl-list：padding 6px 16px，卡片间距 12（.dl-card
          // margin-top），首卡不叠加 margin。
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
              itemCount: tasks.length,
              separatorBuilder: (BuildContext context, int index) =>
                  const SizedBox(height: 12),
              itemBuilder: (BuildContext context, int index) =>
                  DownloadTile(task: tasks[index]),
            ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(Icons.download_outlined, size: 40, color: scheme.outline),
          const SizedBox(height: 12),
          Text(
            '还没有下载任务',
            style: TextStyle(fontSize: 14, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

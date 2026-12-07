import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/theme/app_bar.dart';
import '../../../core/theme/app_snack.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/confirm_dialog.dart';
import '../../../core/theme/popup_menu.dart';
import '../../../core/theme/pressable.dart';
import '../../browser/presentation/design_icon.dart';
import '../../transcoder/presentation/transcode_page.dart';
import '../data/download_queue.dart';
import '../domain/download_status.dart';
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
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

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
          // 与任务卡片同一个三点图标：五项都是全局操作，放在页头而不是
          // 每张卡片里。三种清空不可恢复，沿用全站确认弹窗。
          AppMenuButton<String>(
            tooltip: '更多操作',
            itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
              appMenuItem<String>('start', '全部开始'),
              appMenuItem<String>('pause', '全部暂停'),
              appMenuItem<String>('clearDone', '清空完成项'),
              appMenuItem<String>('clearFailed', '清空失败项'),
              appMenuItem<String>('clearAll', '清空全部'),
            ],
            onSelected: (String value) async {
              final DownloadQueue queue = ref.read(downloadQueueProvider);
              switch (value) {
                case 'start':
                  queue.startAll();
                case 'pause':
                  queue.pauseAll();
                case 'clearDone':
                  await _clearTasks(
                    context,
                    ref,
                    title: '清空完成项？',
                    match: (DownloadTask t) =>
                        t.status == DownloadStatus.completed,
                  );
                case 'clearFailed':
                  await _clearTasks(
                    context,
                    ref,
                    title: '清空失败项？',
                    match: (DownloadTask t) =>
                        t.status == DownloadStatus.failed ||
                        t.status == DownloadStatus.canceled,
                  );
                case 'clearAll':
                  await _clearTasks(
                    context,
                    ref,
                    title: '清空全部？',
                    match: (DownloadTask _) => true,
                  );
              }
            },
            child: PressableScale(
              scale: 0.85,
              pressedColor: isDark
                  ? scheme.surfaceContainerHighest
                  : AppColors.fill2,
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 36,
                height: 36,
                child: Center(
                  child: DesignIcon(
                    'common/more',
                    size: 19,
                    color: isDark ? scheme.onSurfaceVariant : AppColors.text2,
                  ),
                ),
              ),
            ),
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

  /// 三种清空共用：先数命中项，确认后删记录与文件，再提示删除结果。
  Future<void> _clearTasks(
    BuildContext context,
    WidgetRef ref, {
    required String title,
    required bool Function(DownloadTask task) match,
  }) async {
    final DownloadQueue queue = ref.read(downloadQueueProvider);
    final int count = queue.tasks.where(match).length;
    if (count == 0) return;
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final bool confirmed = await showConfirmDialog(
      context,
      title: title,
      content: '会删除这些下载任务和文件，已导出到相册 / 下载目录的副本不受影响。',
      confirmText: '清空',
    );
    if (!confirmed) return;
    final int deleted = await queue.clearWhere(match);
    showAppSnackBar(
      messenger,
      '已清空 $count 项${deleted > 0 ? "（文件 $deleted 个）" : ""}',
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

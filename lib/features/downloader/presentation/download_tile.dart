import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/platform/media_exporter.dart';
import '../../../core/platform/platform_info.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format_util.dart';
import '../../transcoder/data/transcode_queue.dart';
import '../../transcoder/domain/transcode_job.dart';
import '../../transcoder/presentation/transcode_page.dart';
import '../domain/download_status.dart';
import '../domain/download_task.dart';

/// 菜单项：稿子 .engine-item 的字号（13px）与行高（38px）。
PopupMenuItem<String> _menuAction(String value, String label) =>
    PopupMenuItem<String>(
      value: value,
      height: 38,
      child: Text(label, style: const TextStyle(fontSize: 13)),
    );

/// 下载列表项。
///
/// 只订阅自己这个任务的三个 notifier，队列里其他任务推进进度不会让它重建。
class DownloadTile extends ConsumerWidget {
  const DownloadTile({super.key, required this.task});

  final DownloadTask task;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        task.progress,
        task.speed,
        task.statusNotifier,
      ]),
      builder: (BuildContext context, Widget? child) {
        final DownloadStatus status = task.status;
        final String? sizeText = _sizeText(status);
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 4, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      task.fileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  _Menu(task: task),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(
                  // 一律用确定值：value 传 null 会变成来回跑的不确定动画，
                  // 暂停 / 取消后看起来像还在下载。等待网络冻在原处，
                  // 失败停在断点。
                  value: task.progress.value,
                  minHeight: 3,
                  backgroundColor: scheme.surfaceContainerHighest,
                ),
              ),
              const SizedBox(height: 6),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        status == DownloadStatus.waitingNetwork
                            ? _RetryCountdown(task: task)
                            : Text(
                                _statusText(status),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: status == DownloadStatus.failed
                                      ? scheme.error
                                      : scheme.onSurfaceVariant,
                                ),
                              ),
                        if (sizeText != null)
                          Text(
                            sizeText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              // outline 太浅（和卡片底色几乎融为一体），
                              // 与状态文字同色保持可读。
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (status == DownloadStatus.running && task.speed.value > 0)
                    Text(
                      FormatUtil.speed(task.speed.value),
                      style: TextStyle(
                        fontSize: 11,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
              _TranscodeStatus(task: task),
            ],
          ),
        );
      },
    );
  }

  /// 下载中才显示字节进度。流媒体没有 Content-Length，
  /// [DownloadTask.updateSegments] 按已完成分片的平均体积估了一个总量。
  String? _sizeText(DownloadStatus status) {
    if (status != DownloadStatus.running &&
        status != DownloadStatus.waitingNetwork &&
        status != DownloadStatus.paused) {
      return null;
    }
    final int received = task.receivedBytes;
    final int? total = task.totalBytes;
    if (received <= 0 && (total == null || total <= 0)) return null;

    final String done = FormatUtil.bytes(received);
    if (task.isStream) {
      final String all = total != null && total > 0
          ? '约 ${FormatUtil.bytes(total)}'
          : '未知大小';
      return '已下载 $done / $all';
    }
    return '已下载 $done / ${FormatUtil.bytes(total)}';
  }

  String _statusText(DownloadStatus status) {
    switch (status) {
      case DownloadStatus.pending:
        return '等待中';
      case DownloadStatus.running:
        if (task.isStream) {
          final int total = task.totalSegments ?? 0;
          if (total <= 0) return '${task.segmentDone} 分片已下载';
          final int percent = (task.segmentDone * 100 / total).round().clamp(
            0,
            100,
          );
          return '${task.segmentDone}/$total 分片 · $percent%';
        }
        final int percent = (task.progress.value * 100).round();
        final String size = FormatUtil.bytes(task.totalBytes);
        return '$percent% · $size';
      case DownloadStatus.waitingNetwork:
        // 正常走 [_RetryCountdown]，它每秒重算剩余秒数；这里只是兜底文案。
        return '等待网络，恢复后自动继续';
      case DownloadStatus.paused:
        return '已暂停';
      case DownloadStatus.completed:
        final List<String> parts = <String>['已完成'];
        if (task.container != null) parts.add(task.container!.toUpperCase());
        // null 表示没有音轨概念（普通文件），只有确实尝试过配对才给结论。
        if (task.mergedAudio == true) parts.add('含音轨');
        if (task.mergedAudio == false) parts.add('无音轨');
        if (task.needsRemux) parts.add('可转为 MP4');
        return parts.join(' · ');
      case DownloadStatus.failed:
        return task.error ?? '下载失败';
      case DownloadStatus.canceled:
        return '已取消';
    }
  }
}

class _Menu extends ConsumerWidget {
  const _Menu({required this.task});

  final DownloadTask task;

  /// 桌面调系统 ffmpeg，Android 调原生 FFmpegKit；鸿蒙原生侧仍未接入。
  static bool get _mediaFeaturesReady =>
      PlatformInfo.isDesktop || PlatformInfo.current == AppPlatform.android;

  String _exportLabel() {
    if (PlatformInfo.isDesktop) return '另存到下载目录';
    switch (MediaExporter.targetFor(task.type)) {
      case ExportTarget.gallery:
        return '保存到相册';
      case ExportTarget.music:
        return '保存到音乐目录';
      case ExportTarget.file:
        return '保存到下载目录';
    }
  }

  /// 这个任务能转成什么。已完成、有本地文件、格式匹配才给入口。
  List<TranscodeKind> _availableKinds(WidgetRef ref) {
    if (!_mediaFeaturesReady) return const <TranscodeKind>[];
    final String? path = task.savedPath;
    if (path == null || task.status != DownloadStatus.completed) {
      return const <TranscodeKind>[];
    }
    if (task.isCompanion) return const <TranscodeKind>[];

    final TranscodeQueue queue = ref.read(transcodeQueueProvider);

    // 合并还没走完时不给任何手动入口：合并成功会覆盖源文件，
    // 这时候去读那个 mp4 可能拿到只写了一半的内容。
    final bool merging = queue.jobs.any(
      (TranscodeJob j) =>
          j.sourceTaskId == task.id &&
          j.kind.needsSecondaryInput &&
          !j.status.isFinished,
    );
    if (merging) return const <TranscodeKind>[];

    // 已经有转换任务（含未完成）就不再提供，避免重复入队。
    // 合并音视频不算 —— 它是队列自动排的收尾动作，不该挡住用户手动转码。
    final bool hasJob = queue.jobs.any(
      (TranscodeJob j) =>
          j.sourceTaskId == task.id && !j.kind.needsSecondaryInput,
    );
    if (hasJob) return const <TranscodeKind>[];

    return <TranscodeKind>[
      for (final TranscodeKind kind in TranscodeKind.values)
        // mergedAudio 直接当「这个文件带音轨吗」的答案：
        // true 是合并产物，false 是纯视频轨，null 是没探测过（普通下载）。
        if (kind.appliesTo(task.type, path, hasAudio: task.mergedAudio)) kind,
    ];
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool canExport =
        task.status == DownloadStatus.completed &&
        _mediaFeaturesReady &&
        task.savedPath != null;
    final List<TranscodeKind> kinds = _availableKinds(ref);
    // 打开只要文件在就行，不要求当前平台有导出 / 转码能力。
    final bool canOpen =
        task.status == DownloadStatus.completed && task.savedPath != null;

    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert, size: 18),
      padding: EdgeInsets.zero,
      position: PopupMenuPosition.under,
      // 菜单样式与稿子 .engine-menu 对齐（白底描边、圆角 12、13px 字）。
      elevation: 8,
      color: Theme.of(context).brightness == Brightness.dark
          ? Theme.of(context).colorScheme.surfaceContainerHighest
          : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: Theme.of(context).brightness == Brightness.dark
              ? Theme.of(context).colorScheme.outline
              : AppColors.border,
        ),
      ),
      itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
        if (task.status == DownloadStatus.running ||
            task.status == DownloadStatus.waitingNetwork ||
            task.status == DownloadStatus.pending) ...<PopupMenuEntry<String>>[
          _menuAction('pause', '暂停'),
          _menuAction('cancel', '取消'),
        ],
        if (task.status == DownloadStatus.paused) _menuAction('resume', '继续'),
        if (task.status.canRetry) _menuAction('retry', '重试'),
        if (canOpen) _menuAction('open', '打开'),
        // 桌面没有系统级分享面板，不展示点了必然无效的入口。
        if (canOpen && PlatformInfo.current == AppPlatform.android)
          _menuAction('share', '分享'),
        if (canExport) _menuAction('export', _exportLabel()),
        for (final TranscodeKind kind in kinds)
          _menuAction('transcode:${kind.name}', kind.label),
        _menuAction('remove', '移除记录'),
      ],
      onSelected: (String value) async {
        final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
        // 后面要跨 await 再导航，先把 Navigator 抓在手里。
        final NavigatorState navigator = Navigator.of(context);
        if (value.startsWith('transcode:')) {
          final String name = value.substring('transcode:'.length);
          final TranscodeKind kind = TranscodeKind.values.firstWhere(
            (TranscodeKind k) => k.name == name,
          );
          final String? path = task.savedPath;
          if (path == null) return;

          final TranscodeQueue queue = ref.read(transcodeQueueProvider);
          if (!await queue.availability()) {
            final String hint = PlatformInfo.isDesktop
                ? '没有找到 ffmpeg，无法转换'
                : '转换引擎不可用，请重启应用后重试';
            messenger
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text(hint),
                  duration: const Duration(seconds: 2),
                ),
              );
            return;
          }

          final TranscodeJob job = queue.enqueue(
            sourcePath: path,
            kind: kind,
            sourceTaskId: task.id,
            displayName: task.fileName,
          );
          messenger
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text('已加入转换队列：${job.displayName}'),
                // 带 action 时 Flutter 默认 persist = true，提示会一直挂着不消失。
                persist: false,
                duration: const Duration(seconds: 4),
                // 进度在独立的转换页，给一条直达入口，别让人回来找那行小字。
                action: SnackBarAction(
                  label: '查看进度',
                  onPressed: () => navigator.push(
                    MaterialPageRoute<void>(
                      builder: (BuildContext context) => const TranscodePage(),
                    ),
                  ),
                ),
              ),
            );
          return;
        }

        switch (value) {
          case 'pause':
            ref.read(downloadQueueProvider).pause(task.id);
          case 'resume':
            ref.read(downloadQueueProvider).resume(task.id);
          case 'cancel':
            ref.read(downloadQueueProvider).cancel(task.id);
          case 'retry':
            ref.read(downloadQueueProvider).retry(task.id);
          case 'open':
            final String? path = task.savedPath;
            if (path == null) return;
            if (!await MediaExporter.openFile(path)) {
              messenger
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  const SnackBar(
                    content: Text('没有找到能打开这个文件的应用'),
                    duration: Duration(seconds: 2),
                  ),
                );
            }
          case 'share':
            final String? path = task.savedPath;
            if (path == null) return;
            if (!await MediaExporter.shareFile(path)) {
              messenger
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  const SnackBar(
                    content: Text('没有找到能分享这个文件的应用'),
                    duration: Duration(seconds: 2),
                  ),
                );
            }
          case 'export':
            final ExportResult result = await ref
                .read(downloadQueueProvider)
                .export(task.id);
            messenger
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text(result.displayMessage),
                  duration: const Duration(seconds: 2),
                ),
              );
          case 'remove':
            ref.read(downloadQueueProvider).remove(task.id);
        }
      },
    );
  }
}

/// 转换状态行。只在有对应转换任务时出现。
class _TranscodeStatus extends ConsumerWidget {
  const _TranscodeStatus({required this.task});

  final DownloadTask task;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TranscodeQueue queue = ref.watch(transcodeQueueProvider);
    TranscodeJob? job;
    for (final TranscodeJob candidate in queue.jobs) {
      if (candidate.sourceTaskId == task.id) {
        job = candidate;
        break;
      }
    }
    if (job == null) return const SizedBox.shrink();

    final TranscodeJob current = job;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        current.statusNotifier,
        current.progress,
      ]),
      builder: (BuildContext context, Widget? _) {
        final String text;
        final Color color;
        switch (current.status) {
          case TranscodeStatus.pending:
            text = '${current.kind.label}：等待中';
            color = scheme.onSurfaceVariant;
          case TranscodeStatus.running:
            final int percent = (current.progress.value * 100).round();
            text = '${current.kind.label}：$percent%';
            color = scheme.primary;
          case TranscodeStatus.completed:
            if (current.kind.needsSecondaryInput) {
              text = '已合并音轨';
            } else if (current.exportMessage == null) {
              text = '已转换为 ${current.kind.extension.toUpperCase()}';
            } else if (current.exported) {
              // 移动端入库成功，把落点直接写出来，别让用户去猜文件在哪。
              text =
                  '已转为 ${current.kind.extension.toUpperCase()}，'
                  '${current.exportMessage}';
            } else {
              text = current.exportMessage!;
            }
            color = scheme.primary;
          case TranscodeStatus.failed:
            text = '转换失败：${current.error ?? "未知原因"}';
            color = scheme.error;
          case TranscodeStatus.canceled:
            text = '转换已取消';
            color = scheme.onSurfaceVariant;
        }

        return Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: color),
                ),
              ),
              if (current.status == TranscodeStatus.running)
                IconButton(
                  icon: const Icon(Icons.close, size: 14),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  tooltip: '取消转换',
                  onPressed: () =>
                      ref.read(transcodeQueueProvider).cancel(current.id),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// 等待网络时的倒计时。
///
/// 只重建自己这一行，不动整张卡片。剩余秒数由任务上的绝对死线反算，
/// 熄屏期间系统即使把定时器压后，亮屏回来也不会偏。
class _RetryCountdown extends StatefulWidget {
  const _RetryCountdown({required this.task});

  final DownloadTask task;

  @override
  State<_RetryCountdown> createState() => _RetryCountdownState();
}

class _RetryCountdownState extends State<_RetryCountdown> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final int remaining = widget.task.retryRemainingSeconds;
    final String prefix = widget.task.retryReason ?? '等待网络';
    final String text = widget.task.retryAt == null
        ? '$prefix，恢复后自动继续'
        : remaining > 0
        ? '$prefix，$remaining 秒后自动重试'
        : '$prefix，正在重试…';
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 11,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }
}

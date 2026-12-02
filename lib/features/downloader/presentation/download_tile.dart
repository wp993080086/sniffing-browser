import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/platform/media_exporter.dart';
import '../../../core/platform/platform_info.dart';
import '../../../core/theme/app_card.dart';
import '../../../core/theme/app_snack.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/popup_menu.dart';
import '../../../core/theme/pressable.dart';
import '../../../core/utils/format_util.dart';
import '../../browser/presentation/design_icon.dart';
import '../../sniffer/domain/media_type.dart';
import '../../transcoder/data/transcode_queue.dart';
import '../../transcoder/domain/transcode_job.dart';
import '../../transcoder/presentation/transcode_page.dart';
import '../domain/download_status.dart';
import '../domain/download_task.dart';
import 'file_icon.dart';

/// 下载列表项。
///
/// 只订阅自己这个任务的三个 notifier，队列里其他任务推进进度不会让它重建。
class DownloadTile extends ConsumerWidget {
  const DownloadTile({super.key, required this.task});

  final DownloadTask task;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[
        task.progress,
        task.speed,
        task.statusNotifier,
      ]),
      builder: (BuildContext context, Widget? child) {
        final DownloadStatus status = task.status;
        // 稿子下载页 .dl-card（AppCard）：min-height 96 内容垂直居中，
        // 状态徽章贴右上角；三段布局 图标 | 信息列 | 更多按钮（⋮ 对齐
        // 稿子 dl-top，与整卡垂直居中）。meta 行单行「速度 · 大小」。
        return AppCard(
          minHeight: 96,
          badge: _StatusBadge(status: status),
          child: Row(
            spacing: 12,
            children: <Widget>[
              FileIcon(
                style: fileIconStyleFor(task.type),
                thumbnailPath: task.type == MediaType.image
                    ? task.savedPath
                    : null,
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  // 稿子 .dl-bar / .dl-meta 的 margin-top 都是 10。
                  spacing: 10,
                  children: <Widget>[
                    Text(
                      task.fileName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        color: isDark
                            ? scheme.onSurface
                            : AppColors.text1,
                      ),
                    ),
                    // 完成态不再画满值进度条（稿子完成卡没有 bar）；其余
                    // 状态一律用确定值：value 传 null 会变成来回跑的不
                    // 确定动画，暂停 / 取消后看起来像还在下载。
                    // 等待网络冻在原处，失败停在断点。
                    // 轨道色对应稿子 .bar 的 fill-2。
                    if (status != DownloadStatus.completed)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: task.progress.value,
                          minHeight: 6,
                          backgroundColor: scheme.surfaceContainerHighest,
                        ),
                      ),
                    ...?_metaRow(context, status),
                    _TranscodeStatus(task: task),
                  ],
                ),
              ),
              _Menu(task: task),
            ],
          ),
        );
      },
    );
  }

  /// 稿子 `.dl-meta` 单行：速度 / 大小拼一行（等待网络是动态倒计时，
  /// 失败 / 取消给错误原因，排队与完成态见各自分支）；无内容返回 null
  /// 不占行。失败 / 取消用语义色，其余跟稿子 text-3 一致用 onSurfaceVariant。
  List<Widget>? _metaRow(BuildContext context, DownloadStatus status) {
    // 等待网络是按秒刷新的倒计时（含自定义原因），单独渲染。
    if (status == DownloadStatus.waitingNetwork) {
      return <Widget>[_RetryCountdown(task: task)];
    }
    final String? text = switch (status) {
      DownloadStatus.running || DownloadStatus.paused => _sizeText(status),
      DownloadStatus.pending => null,
      DownloadStatus.completed => _completedText(),
      DownloadStatus.failed || DownloadStatus.canceled => task.error ?? '下载失败',
      DownloadStatus.waitingNetwork => null,
    };
    final bool isError =
        status == DownloadStatus.failed || status == DownloadStatus.canceled;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color color = isError ? scheme.error : scheme.onSurfaceVariant;
    final String? speed =
        status == DownloadStatus.running && task.speed.value > 0
        ? FormatUtil.speed(task.speed.value)
        : null;
    if (speed == null && text == null) return null;
    return <Widget>[
      if (speed == null)
        Text(
          text!,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11, color: color),
        )
      else
        // 稿子 .dl-meta .speed：速度数字用更亮的 text-2，与灰色说明分层。
        Text.rich(
          TextSpan(
            style: TextStyle(fontSize: 11, color: color),
            children: <InlineSpan>[
              TextSpan(
                text: speed,
                style: TextStyle(
                  fontSize: 11,
                  color: isDark ? scheme.onSurface : AppColors.text2,
                ),
              ),
              if (text != null) ...<InlineSpan>[
                const TextSpan(text: ' · '),
                TextSpan(text: text),
              ],
            ],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
    ];
  }

  /// 完成态的附属信息（容器格式 / 音轨结论 / 可转码提示）。
  String _completedText() {
    final List<String> parts = <String>['已完成'];
    if (task.container != null) parts.add(task.container!.toUpperCase());
    // null 表示没有音轨概念（普通文件），只有确实尝试过配对才给结论。
    if (task.mergedAudio == true) parts.add('含音轨');
    if (task.mergedAudio == false) parts.add('无音轨');
    if (task.needsRemux) parts.add('可转为 MP4');
    return parts.join(' · ');
  }

  /// 下载中 / 暂停时显示进度信息。流媒体没有 Content-Length，
  /// [DownloadTask.updateSegments] 按已完成分片的平均体积估了一个总量；
  /// 分片进度是流任务的主要信息，没有字节统计也要显示。
  String? _sizeText(DownloadStatus status) {
    if (status != DownloadStatus.running &&
        status != DownloadStatus.waitingNetwork &&
        status != DownloadStatus.paused) {
      return null;
    }
    if (task.isStream) {
      final int segTotal = task.totalSegments ?? 0;
      final List<String> parts = <String>[
        if (segTotal > 0) '${task.segmentDone}/$segTotal 分片',
      ];
      final int received = task.receivedBytes;
      final int? total = task.totalBytes;
      if (received > 0) {
        final String all = total != null && total > 0
            ? '约 ${FormatUtil.bytes(total)}'
            : '未知大小';
        parts.add('已下载 ${FormatUtil.bytes(received)} / $all');
      }
      return parts.isEmpty ? null : parts.join(' · ');
    }
    final int received = task.receivedBytes;
    final int? total = task.totalBytes;
    if (received <= 0 && (total == null || total <= 0)) return null;

    final String done = FormatUtil.bytes(received);
    return '已下载 $done / ${FormatUtil.bytes(total)}';
  }
}

/// 稿子 `.dl-tag` + `.tag`：状态徽章贴卡片右上角（top:0 / right:0，不伸出
/// 卡片）：右上圆角对齐卡片（16），左下收胶囊，只画左侧与底部描边。
/// 颜色对应稿子语义色：run=info / ok=success / wait=warning / err=error，
/// 中性态用 fill-2 底。深色下统一深底 + 语义字色。
class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final DownloadStatus status;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final (Color bg, Color fg, String label) = switch (status) {
      DownloadStatus.running => (AppColors.infoBg, AppColors.info, '下载中'),
      DownloadStatus.completed => (
        AppColors.successBg,
        AppColors.success,
        '已完成',
      ),
      DownloadStatus.waitingNetwork => (
        AppColors.warningBg,
        AppColors.warning,
        // 不写「等待网络」：403 等原因触发的等待也会进这里，meta 行的
        // 倒计时会给出具体原因。
        '等待重试',
      ),
      DownloadStatus.failed => (AppColors.errorBg, AppColors.error, '下载失败'),
      DownloadStatus.canceled => (AppColors.errorBg, AppColors.error, '已取消'),
      DownloadStatus.pending => (AppColors.fill2, AppColors.text2, '等待中'),
      DownloadStatus.paused => (AppColors.fill2, AppColors.text2, '已暂停'),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isDark ? scheme.surfaceContainerHighest : bg,
        borderRadius: const BorderRadius.only(
          topRight: Radius.circular(16),
          bottomLeft: Radius.circular(8),
        ),
        border: Border(
          left: BorderSide(
            color: isDark ? scheme.outlineVariant : AppColors.border,
          ),
          bottom: BorderSide(
            color: isDark ? scheme.outlineVariant : AppColors.border,
          ),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          height: 1.0,
          fontWeight: FontWeight.w500,
          color:
              isDark && status == DownloadStatus.pending ||
                  isDark && status == DownloadStatus.paused
              ? scheme.onSurfaceVariant
              : fg,
        ),
      ),
    );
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
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool canExport =
        task.status == DownloadStatus.completed &&
        _mediaFeaturesReady &&
        task.savedPath != null;
    final List<TranscodeKind> kinds = _availableKinds(ref);
    // 打开只要文件在就行，不要求当前平台有导出 / 转码能力。
    final bool canOpen =
        task.status == DownloadStatus.completed && task.savedPath != null;

    // 稿子 .more-btn：36×36，按下缩放 + fill-2 底，与下载库统一。
    // 菜单为全站统一的 .engine-menu 样式（AppMenuButton）。
    return AppMenuButton<String>(
      tooltip: '更多操作',
      itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
        if (task.status == DownloadStatus.running ||
            task.status == DownloadStatus.waitingNetwork ||
            task.status == DownloadStatus.pending) ...<PopupMenuEntry<String>>[
          appMenuItem<String>('pause', '暂停'),
          appMenuItem<String>('cancel', '取消'),
        ],
        if (task.status == DownloadStatus.paused)
          appMenuItem<String>('resume', '继续'),
        if (task.status.canRetry) appMenuItem<String>('retry', '重试'),
        if (canOpen) appMenuItem<String>('open', '打开'),
        // 桌面没有系统级分享面板，不展示点了必然无效的入口。
        if (canOpen && PlatformInfo.current == AppPlatform.android)
          appMenuItem<String>('share', '分享'),
        if (canExport) appMenuItem<String>('export', _exportLabel()),
        for (final TranscodeKind kind in kinds)
          appMenuItem<String>('transcode:${kind.name}', kind.label),
        appMenuItem<String>('remove', '移除记录'),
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
            showAppSnackBar(messenger, hint);
            return;
          }

          final TranscodeJob job = queue.enqueue(
            sourcePath: path,
            kind: kind,
            sourceTaskId: task.id,
            displayName: task.fileName,
          );
          showAppSnackBar(
            messenger,
            '已加入转换队列：${job.displayName}',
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
              showAppSnackBar(messenger, '没有找到能打开这个文件的应用');
            }
          case 'share':
            final String? path = task.savedPath;
            if (path == null) return;
            if (!await MediaExporter.shareFile(path)) {
              showAppSnackBar(messenger, '没有找到能分享这个文件的应用');
            }
          case 'export':
            final ExportResult result = await ref
                .read(downloadQueueProvider)
                .export(task.id);
            showAppSnackBar(messenger, result.displayMessage);
          case 'remove':
            ref.read(downloadQueueProvider).remove(task.id);
        }
      },
      child: PressableScale(
        scale: 0.85,
        pressedColor: isDark ? scheme.surfaceContainerHighest : AppColors.fill2,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 36,
          height: 36,
          child: Center(
            child: DesignIcon(
              'more',
              size: 19,
              color: isDark ? scheme.onSurfaceVariant : AppColors.text2,
            ),
          ),
        ),
      ),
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

        return Row(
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

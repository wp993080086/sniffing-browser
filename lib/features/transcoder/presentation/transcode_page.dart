import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../../app/providers.dart';
import '../../../core/platform/media_exporter.dart';
import '../../../core/theme/app_bar.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/pressable.dart';
import '../../../core/utils/format_util.dart';
import '../../browser/presentation/design_icon.dart';
import '../data/transcode_queue.dart';
import '../domain/transcode_job.dart';

/// 列表过滤 tab，对应稿子 `.chips` 里的三颗筛选 chip。
enum _Filter { running, pending, done }

/// 转换任务列表。
///
/// 之前进度只在下载项里挂一行小字，点过「转为 MP3」之后既没入口也没全局视图；
/// 移除下载记录后连那行小字都会消失。这里把转换任务独立成一个列表，
/// 和下载记录解耦，任务本身还会落盘（见 `TranscodeStore`）。
class TranscodePage extends ConsumerStatefulWidget {
  const TranscodePage({super.key});

  @override
  ConsumerState<TranscodePage> createState() => _TranscodePageState();
}

class _TranscodePageState extends ConsumerState<TranscodePage> {
  _Filter _filter = _Filter.running;

  @override
  Widget build(BuildContext context) {
    final TranscodeQueue queue = ref.watch(transcodeQueueProvider);
    final List<TranscodeJob> jobs = queue.jobs;
    final bool hasFinished = jobs.any(
      (TranscodeJob job) => job.status.isFinished,
    );

    return Scaffold(
      appBar: AppAppBar(
        titleText: '转换',
        actions: <Widget>[
          if (hasFinished)
            TextButton(
              onPressed: () => ref.read(transcodeQueueProvider).clearFinished(),
              child: const Text('清空已完成', style: TextStyle(fontSize: 12)),
            ),
        ],
      ),
      body: jobs.isEmpty
          ? const _Empty(
              title: '还没有转换任务',
              desc: '在下载列表里点某条记录的 ⋮\n选择「转为 MP3 / 转为 MP4」',
            )
          : Column(
              children: <Widget>[
                // 稿子 .chips：进行中 / 排队中 / 已完成 三颗筛选 chip
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                  child: Row(
                    spacing: 8,
                    children: <Widget>[
                      _Chip(
                        label: '进行中',
                        count: jobs
                            .where(
                              (TranscodeJob j) =>
                                  j.status == TranscodeStatus.running,
                            )
                            .length,
                        selected: _filter == _Filter.running,
                        onTap: () => setState(() => _filter = _Filter.running),
                      ),
                      _Chip(
                        label: '排队中',
                        count: jobs
                            .where(
                              (TranscodeJob j) =>
                                  j.status == TranscodeStatus.pending,
                            )
                            .length,
                        selected: _filter == _Filter.pending,
                        onTap: () => setState(() => _filter = _Filter.pending),
                      ),
                      _Chip(
                        label: '已完成',
                        count: jobs
                            .where((TranscodeJob j) => j.status.isFinished)
                            .length,
                        selected: _filter == _Filter.done,
                        onTap: () => setState(() => _filter = _Filter.done),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: _JobList(
                    jobs: jobs.where(_matchesFilter).toList(),
                    filter: _filter,
                  ),
                ),
              ],
            ),
    );
  }

  bool _matchesFilter(TranscodeJob job) {
    switch (_filter) {
      case _Filter.running:
        return job.status == TranscodeStatus.running;
      case _Filter.pending:
        return job.status == TranscodeStatus.pending;
      case _Filter.done:
        return job.status.isFinished;
    }
  }
}

/// 稿子 `.job-list`：卡片列表，上下留白对齐 `.job-list` 的 padding。
class _JobList extends StatelessWidget {
  const _JobList({required this.jobs, required this.filter});

  final List<TranscodeJob> jobs;
  final _Filter filter;

  @override
  Widget build(BuildContext context) {
    if (jobs.isEmpty) {
      return switch (filter) {
        _Filter.running => const _Empty(title: '没有进行中的任务', desc: ''),
        _Filter.pending => const _Empty(title: '没有排队的任务', desc: ''),
        _Filter.done => const _Empty(title: '还没有完成的任务', desc: ''),
      };
    }
    return ListView.builder(
      // 稿子 .job-list：padding 6 16 90（页面底部留 FAB 空间，这里没有 FAB，收窄）
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
      itemCount: jobs.length,
      itemBuilder: (BuildContext context, int index) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: _JobCard(job: jobs[index]),
      ),
    );
  }
}

/// 稿子 `.job-card`：白底圆角卡，按下 scale(.98) + shadow-2。
class _JobCard extends ConsumerWidget {
  const _JobCard({required this.job});

  final TranscodeJob job;

  /// 完成后的落点。Android 入库成功时是「已保存到「音乐/SniffingBrowser」」，
  /// 桌面没有入库这一步，退回显示产物文件名。
  String _doneText() {
    if (job.kind.needsSecondaryInput) return '已合并到原视频文件';
    final String? message = job.exportMessage;
    if (message != null && message.isNotEmpty) return message;
    return '产物：${p.basename(job.outputPath)}';
  }

  Future<void> _open(BuildContext context) async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final bool ok = await MediaExporter.openFile(
      job.mediaUri ?? job.artifactPath,
    );
    if (!ok) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('没有找到能打开这个文件的应用'),
            duration: Duration(seconds: 2),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return PressableScale(
      scale: 0.98,
      // 只有完成的任务点卡片有动作：直接打开产物。其余状态点卡片无意义。
      onTap: job.status == TranscodeStatus.completed
          ? () => _open(context)
          : null,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark
              ? Theme.of(context).colorScheme.surfaceContainerHighest
              : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark
                ? Theme.of(context).colorScheme.outlineVariant
                : AppColors.border,
          ),
          boxShadow: isDark
              ? null
              : const <BoxShadow>[
                  // 稿子 --shadow-1: 0 1px 4px rgba(31,35,58,.06)
                  BoxShadow(
                    color: Color(0x0F1F233A),
                    offset: Offset(0, 1),
                    blurRadius: 4,
                  ),
                ],
        ),
        child: ListenableBuilder(
          listenable: Listenable.merge(<Listenable>[
            job.statusNotifier,
            job.progress,
          ]),
          builder: (BuildContext context, Widget? child) {
            final TranscodeStatus status = job.status;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  spacing: 12,
                  children: <Widget>[
                    _LeadingIcon(status: status, progress: job.progress.value),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            job.displayName ?? p.basename(job.sourcePath),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w500,
                              color: isDark
                                  ? Theme.of(context).colorScheme.onSurface
                                  : AppColors.text1,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            spacing: 6,
                            children: <Widget>[
                              _Tag(_kindTag(), _TagVariant.brand),
                              _Tag(_statusLabel(status), _variantFor(status)),
                              // 稿子进行中卡片的补充说明（HLS 合并 → H.264）
                              if (status == TranscodeStatus.running)
                                Text(
                                  _kindDetail(),
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: isDark
                                        ? Theme.of(
                                            context,
                                          ).colorScheme.onSurfaceVariant
                                        : AppColors.text3,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    _Menu(job: job),
                  ],
                ),
                ...?_detailRows(context, status, isDark),
              ],
            );
          },
        ),
      ),
    );
  }

  /// 稿子 `.job-detail` 虚线分隔行。排队中/已取消没有可展示的明细，不给行。
  List<Widget>? _detailRows(
    BuildContext context,
    TranscodeStatus status,
    bool isDark,
  ) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final List<Widget> cells;
    switch (status) {
      case TranscodeStatus.running:
        cells = <Widget>[
          _DetailCell('输出', job.kind.extension.toUpperCase()),
          _DetailCell('方式', job.kind.isLossless ? '无损转封装' : '重编码'),
        ];
      case TranscodeStatus.completed:
        final String size = _outputSize();
        cells = <Widget>[
          Flexible(
            child: Text(
              _doneText(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                color: isDark ? scheme.onSurfaceVariant : AppColors.text3,
              ),
            ),
          ),
          if (size.isNotEmpty) _DetailCell('输出', size),
        ];
      case TranscodeStatus.failed:
        return <Widget>[
          const SizedBox(height: 10),
          _DashedLine(color: isDark ? scheme.outlineVariant : AppColors.border),
          const SizedBox(height: 10),
          Text(
            '${job.kind.label} · ${job.error ?? '失败'}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              color: isDark ? scheme.error : AppColors.error,
            ),
          ),
        ];
      case TranscodeStatus.pending:
      case TranscodeStatus.canceled:
        return null;
    }

    return <Widget>[
      const SizedBox(height: 10),
      _DashedLine(color: isDark ? scheme.outlineVariant : AppColors.border),
      const SizedBox(height: 10),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: cells),
    ];
  }

  /// 产物文件大小；文件还没落盘（异常中断）时返回空串，隐藏这一格。
  String _outputSize() {
    final File file = File(job.artifactPath);
    if (!file.existsSync()) return '';
    return FormatUtil.bytes(file.lengthSync());
  }

  /// 稿子 meta 里的品牌小 tag：转 MP4 / 转 MP3 / 合并。
  String _kindTag() {
    switch (job.kind) {
      case TranscodeKind.tsToMp4:
        return '转 MP4';
      case TranscodeKind.audioToMp3:
        return '转 MP3';
      case TranscodeKind.dashMerge:
        return '合并';
    }
  }

  /// 进行中卡片的补充说明，对应稿子的「HLS 合并 → H.264」。
  String _kindDetail() {
    switch (job.kind) {
      case TranscodeKind.tsToMp4:
        return 'TS 无损转封装';
      case TranscodeKind.audioToMp3:
        return '音频重编码';
      case TranscodeKind.dashMerge:
        return '音视频轨合并';
    }
  }

  /// 状态 tag 文案，按稿子口径（转码中 / 排队中）而不是 domain 的「转换中」。
  String _statusLabel(TranscodeStatus status) {
    switch (status) {
      case TranscodeStatus.pending:
        return '排队中';
      case TranscodeStatus.running:
        return '转码中';
      case TranscodeStatus.completed:
        return '已完成';
      case TranscodeStatus.failed:
        return '失败';
      case TranscodeStatus.canceled:
        return '已取消';
    }
  }

  _TagVariant _variantFor(TranscodeStatus status) {
    switch (status) {
      case TranscodeStatus.pending:
        return _TagVariant.wait;
      case TranscodeStatus.running:
        return _TagVariant.run;
      case TranscodeStatus.completed:
        return _TagVariant.ok;
      case TranscodeStatus.failed:
        return _TagVariant.err;
      case TranscodeStatus.canceled:
        return _TagVariant.plain;
    }
  }
}

/// 卡片左侧：进行中是渐变进度环，其余状态是 52px 状态图标（稿子同款布局）。
class _LeadingIcon extends StatelessWidget {
  const _LeadingIcon({required this.status, required this.progress});

  final TranscodeStatus status;
  final double progress;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    switch (status) {
      case TranscodeStatus.running:
        return _ProgressRing(progress: progress);
      case TranscodeStatus.pending:
        return DesignIcon('clock', size: 52, color: AppColors.warning);
      case TranscodeStatus.completed:
        return DesignIcon('check-circle', size: 52, color: AppColors.success);
      case TranscodeStatus.failed:
        return DesignIcon('alert', size: 52, color: AppColors.error);
      case TranscodeStatus.canceled:
        return DesignIcon(
          'clock',
          size: 52,
          color: isDark ? scheme.onSurfaceVariant : AppColors.text3,
        );
    }
  }
}

/// 稿子 `.ring`：52×52 环形进度，轨道 fill-2、进度为品牌渐变，中央百分比。
class _ProgressRing extends StatelessWidget {
  const _ProgressRing({required this.progress});

  final double progress;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return SizedBox(
      width: 52,
      height: 52,
      child: Stack(
        children: <Widget>[
          CustomPaint(
            size: const Size(52, 52),
            painter: _RingPainter(
              progress: progress,
              track: isDark ? scheme.surfaceContainerHighest : AppColors.fill2,
            ),
          ),
          Center(
            child: Text(
              '${(progress * 100).round()}%',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isDark ? scheme.primary : AppColors.brand6,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.progress, required this.track});

  final double progress;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    const double strokeWidth = 5;
    final Offset center = size.center(Offset.zero);
    // 稿子 viewBox 52、r=22、stroke 5：外缘留 1.5px 空隙
    final double radius = size.shortestSide / 2 - strokeWidth / 2 - 1.5;
    final Rect rect = Rect.fromCircle(center: center, radius: radius);

    final Paint trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = track;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress <= 0) return;
    final Paint fg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      // 稿子 #ring-grad：对角线渐变 accent → brand
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[AppColors.accent5, AppColors.brand5],
      ).createShader(rect);
    canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * progress, false, fg);
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.track != track;
}

/// 稿子 `.job-detail` 的虚线分隔线。
class _DashedLine extends StatelessWidget {
  const _DashedLine({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 1,
      width: double.infinity,
      child: CustomPaint(painter: _DashedLinePainter(color)),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  _DashedLinePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    const double dash = 3;
    const double gap = 3;
    for (double x = 0; x < size.width; x += dash + gap) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(math.min(x + dash, size.width), 0),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DashedLinePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// 稿子 `.job-detail` 的「输出 48.2 MB」格子：灰标签 + 品牌色数值。
class _DetailCell extends StatelessWidget {
  const _DetailCell(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Text.rich(
      TextSpan(
        text: '$label ',
        style: TextStyle(
          fontSize: 10,
          color: isDark ? scheme.onSurfaceVariant : AppColors.text3,
        ),
        children: <InlineSpan>[
          TextSpan(
            text: value,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: isDark ? scheme.primary : AppColors.brand6,
            ),
          ),
        ],
      ),
    );
  }
}

/// 稿子 `.tag` 的五种配色 + 无配色的 plain（已取消）。
enum _TagVariant { brand, run, wait, ok, err, plain }

/// 稿子 `.tag`：10px 圆角小标签。
class _Tag extends StatelessWidget {
  const _Tag(this.text, this.variant);

  final String text;
  final _TagVariant variant;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    final (Color bg, Color fg) = switch (variant) {
      _TagVariant.brand when isDark => (
        scheme.primaryContainer,
        scheme.onPrimaryContainer,
      ),
      _TagVariant.brand => (AppColors.brand1, AppColors.brand6),
      _TagVariant.run when isDark => (
        scheme.secondaryContainer,
        scheme.onSecondaryContainer,
      ),
      _TagVariant.run => (AppColors.infoBg, AppColors.info),
      _TagVariant.wait when isDark => (
        scheme.tertiaryContainer,
        scheme.onTertiaryContainer,
      ),
      _TagVariant.wait => (AppColors.warningBg, AppColors.warning),
      _TagVariant.ok when isDark => (scheme.primaryContainer, scheme.primary),
      _TagVariant.ok => (AppColors.successBg, AppColors.success),
      _TagVariant.err => (AppColors.errorBg, AppColors.error),
      _TagVariant.plain => (
        isDark ? scheme.surfaceContainerHighest : AppColors.fill2,
        isDark ? scheme.onSurfaceVariant : AppColors.text2,
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: fg),
      ),
    );
  }
}

/// 稿子 `.chips` 里的筛选 chip，选中态为品牌渐变 + 按压阴影。
class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    // 稿子 .chip:active { transform:scale(.94) }
    return PressableScale(
      scale: 0.94,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: selected
              ? null
              : (isDark ? scheme.surfaceContainerHighest : Colors.white),
          gradient: selected
              ? const LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: <Color>[AppColors.accent5, AppColors.brand5],
                )
              : null,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? Colors.transparent
                : (isDark ? scheme.outline : AppColors.border),
          ),
          boxShadow: selected
              ? const <BoxShadow>[
                  // 稿子 --shadow-brand-press: 0 3px 10px rgba(132,101,255,.30)
                  BoxShadow(
                    color: Color(0x4D8465FF),
                    offset: Offset(0, 3),
                    blurRadius: 10,
                  ),
                ]
              : null,
        ),
        child: Text(
          '$label $count',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: selected
                ? Colors.white
                : (isDark ? scheme.onSurfaceVariant : AppColors.text2),
          ),
        ),
      ),
    );
  }
}

class _Menu extends ConsumerWidget {
  const _Menu({required this.job});

  final TranscodeJob job;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bool running =
        job.status == TranscodeStatus.running ||
        job.status == TranscodeStatus.pending;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    // 稿子 .more-btn：32×32 透明底圆角钮，按下缩放 + fill-2 底。
    return PopupMenuButton<String>(
      tooltip: '更多操作',
      position: PopupMenuPosition.under,
      padding: EdgeInsets.zero,
      itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
        if (job.status == TranscodeStatus.completed)
          const PopupMenuItem<String>(value: 'open', child: Text('打开')),
        if (running)
          const PopupMenuItem<String>(value: 'cancel', child: Text('取消')),
        if (job.status.isFinished)
          const PopupMenuItem<String>(value: 'retry', child: Text('重试')),
        const PopupMenuItem<String>(value: 'remove', child: Text('移除记录')),
      ],
      onSelected: (String value) async {
        final TranscodeQueue queue = ref.read(transcodeQueueProvider);
        switch (value) {
          case 'open':
            // 先抓 messenger：await 之后 context 可能已经失效。
            final ScaffoldMessengerState messenger = ScaffoldMessenger.of(
              context,
            );
            final bool ok = await MediaExporter.openFile(
              job.mediaUri ?? job.artifactPath,
            );
            if (!ok) {
              messenger
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  const SnackBar(
                    content: Text('没有找到能打开这个文件的应用'),
                    duration: Duration(seconds: 2),
                  ),
                );
            }
          case 'cancel':
            queue.cancel(job.id);
          case 'retry':
            queue.retry(job.id);
          case 'remove':
            queue.remove(job.id);
        }
      },
      child: PressableScale(
        scale: 0.85,
        pressedColor: isDark ? scheme.surfaceContainerHighest : AppColors.fill2,
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 32,
          height: 32,
          child: Center(
            child: DesignIcon(
              'more',
              size: 17,
              color: isDark ? scheme.onSurfaceVariant : AppColors.text2,
            ),
          ),
        ),
      ),
    );
  }
}

/// 稿子 `.empty`：swap 大图标 + 标题 + 说明。
class _Empty extends StatelessWidget {
  const _Empty({required this.title, required this.desc});

  final String title;
  final String desc;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            DesignIcon(
              'swap',
              size: 52,
              color: isDark ? scheme.primary : AppColors.brand4,
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: isDark ? scheme.onSurface : AppColors.text1,
              ),
            ),
            if (desc.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                desc,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.7,
                  color: isDark ? scheme.onSurfaceVariant : AppColors.text3,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

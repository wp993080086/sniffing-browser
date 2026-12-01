import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/platform/media_exporter.dart';
import '../../../core/platform/platform_info.dart';
import '../../../core/theme/app_bar.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/confirm_dialog.dart';
import '../../../core/theme/pressable.dart';
import '../../../core/utils/format_util.dart';
import '../../browser/presentation/design_icon.dart';
import '../../sniffer/domain/media_type.dart';
import '../data/download_queue.dart';
import '../domain/download_task.dart';
import '../domain/download_status.dart';

/// 菜单项：稿子 .engine-item 的字号（13px）与行高（38px）。
PopupMenuItem<String> _menuAction(String value, String label) =>
    PopupMenuItem<String>(
      value: value,
      height: 38,
      child: Text(label, style: const TextStyle(fontSize: 13)),
    );

/// 已下载媒体库。
///
/// 和「下载」页的分工：下载页看的是**任务**（含进行中、失败），这里看的是
/// **产物**（已经落盘的文件）。用户想找「我下过的那个视频」时来这里，不必
/// 在一堆失败记录里翻。
///
/// 列表直接来自 DownloadQueue 里 completed 的任务，不另建索引 —— 记录本来
/// 就跟着队列落盘，多存一份只会两边不同步。
class LibraryPage extends ConsumerStatefulWidget {
  const LibraryPage({super.key});

  @override
  ConsumerState<LibraryPage> createState() => _LibraryPageState();
}

class _LibraryPageState extends ConsumerState<LibraryPage> {
  final TextEditingController _search = TextEditingController();

  /// 多选模式下选中的任务 id。空集表示不在多选模式。
  final Set<String> _selected = <String>{};

  bool get _selecting => _selected.isNotEmpty;

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _toggle(String id) {
    setState(() {
      if (!_selected.remove(id)) _selected.add(id);
    });
  }

  void _exitSelect() => setState(_selected.clear);

  @override
  Widget build(BuildContext context) {
    final DownloadQueueTasks tasks = DownloadQueueTasks(
      ref.watch(downloadQueueProvider).visibleTasks,
    );
    final String query = _search.text.trim().toLowerCase();
    final List<DownloadTask> matched = tasks.completed
        .where(
          (DownloadTask t) =>
              t.savedPath != null &&
              (query.isEmpty || t.fileName.toLowerCase().contains(query)),
        )
        .toList();
    // 任务可能被别处删掉（下载页移除记录），选中集合要跟着收口，
    // 否则「删除 3 项」实际只删得掉 2 个。
    _selected.removeWhere(
      (String id) => !matched.any((DownloadTask t) => t.id == id),
    );

    return Scaffold(
      appBar: AppAppBar(
        leading: _selecting
            ? IconButton(
                icon: const Icon(Icons.close, size: 20),
                tooltip: '取消多选',
                onPressed: _exitSelect,
              )
            : null,
        titleText: _selecting ? '已选 ${_selected.length} 项' : '下载库',
        actions: _selecting
            ? <Widget>[
                IconButton(
                  icon: const Icon(Icons.select_all, size: 20),
                  tooltip: '全选',
                  onPressed: () => setState(() {
                    if (_selected.length == matched.length) {
                      _selected.clear();
                    } else {
                      _selected
                        ..clear()
                        ..addAll(matched.map((DownloadTask t) => t.id));
                    }
                  }),
                ),
                IconButton(
                  icon: const Icon(Icons.movie_creation_outlined, size: 20),
                  tooltip: '转码',
                  onPressed: () => _transcode(matched),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, size: 20),
                  tooltip: '删除',
                  onPressed: () => _delete(matched),
                ),
              ]
            : <Widget>[
                if (matched.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Center(
                      child: Text(
                        '${matched.length} 项',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  ),
              ],
      ),
      body: Column(
        children: <Widget>[
          // 稿子 .search-wrap + .field：46px 描边圆角输入框
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: _SearchField(controller: _search),
          ),
          Expanded(
            child: matched.isEmpty
                ? _Empty(hasQuery: query.isNotEmpty)
                : ListView(
                    children: <Widget>[
                      for (final LibraryGroup group in LibraryGroup.values)
                        if (matched.any(
                          (DownloadTask t) => groupFor(t.type) == group,
                        ))
                          _Group(
                            group: group,
                            tasks: matched
                                .where(
                                  (DownloadTask t) => groupFor(t.type) == group,
                                )
                                .toList(),
                            selected: _selected,
                            selecting: _selecting,
                            onToggle: _toggle,
                            onDelete: (DownloadTask task) =>
                                _delete(<DownloadTask>[task]),
                          ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  /// 批量转码。按类型自动挑能做的转换，跳过无需转换的项。
  void _transcode(List<DownloadTask> matched) {
    final List<String> ids = _selected.toList();
    final DownloadQueue queue = ref.read(downloadQueueProvider);
    final int queued = queue.transcodeFiles(ids);
    final int skipped = ids.length - queued;
    _exitSelect();
    _toast(
      queued == 0
          ? '选中的文件都不需要转换'
          : '已加入转换队列 $queued 项'
                '${skipped > 0 ? "，$skipped 项无需转换" : ""}',
    );
  }

  /// 删除选中的记录与文件。会先确认 —— 文件删掉后只能重下。
  Future<void> _delete(List<DownloadTask> matched) async {
    final List<String> ids = _selected.isEmpty
        ? matched.map((DownloadTask t) => t.id).toList()
        : _selected.toList();
    if (ids.isEmpty) return;

    final bool confirmed = await _confirmDelete(ids.length);
    if (!confirmed) return;

    final int deleted = await ref.read(downloadQueueProvider).deleteFiles(ids);
    if (!mounted) return;
    _exitSelect();
    _toast('已删除 ${ids.length} 项${deleted > 0 ? "（文件 $deleted 个）" : ""}');
  }

  Future<bool> _confirmDelete(int count) async {
    return showConfirmDialog(
      context,
      title: '删除 $count 项？',
      content: '会一并删除应用目录里的文件，已导出到相册 / 下载目录的副本不受影响。',
      confirmText: '删除',
    );
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
      );
  }
}

/// 把队列任务整理成下载库关心的集合。单独一层是为了让分组逻辑可单测，
/// 不必起 Widget 测试就能验证「只有 completed 且有文件才进来」。
class DownloadQueueTasks {
  DownloadQueueTasks(this.all);

  final List<DownloadTask> all;

  List<DownloadTask> get completed => all
      .where(
        (DownloadTask t) =>
            t.status == DownloadStatus.completed && t.savedPath != null,
      )
      .toList();
}

/// 下载库的分组。HLS / DASH 合并后都是视频文件，归到视频组。
enum LibraryGroup {
  video,
  audio,
  image,
  other;

  String get label => switch (this) {
    LibraryGroup.video => '视频',
    LibraryGroup.audio => '音频',
    LibraryGroup.image => '图片',
    LibraryGroup.other => '其他',
  };
}

LibraryGroup groupFor(MediaType type) => switch (type) {
  MediaType.audio => LibraryGroup.audio,
  MediaType.image => LibraryGroup.image,
  MediaType.video || MediaType.hls || MediaType.dash => LibraryGroup.video,
  MediaType.other => LibraryGroup.other,
};

class _Group extends StatelessWidget {
  const _Group({
    required this.group,
    required this.tasks,
    required this.selected,
    required this.selecting,
    required this.onToggle,
    required this.onDelete,
  });

  final LibraryGroup group;
  final List<DownloadTask> tasks;
  final Set<String> selected;
  final bool selecting;
  final void Function(String id) onToggle;
  final void Function(DownloadTask task) onDelete;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    // 稿子没有分组标题（纯平铺）；这里保留分组是因为多选/批量转码按组语义
    // 更清楚，样式对齐稿子的 .sec-label。
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 16, 6),
          child: Text(
            '${group.label} ${tasks.length}',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.5,
              color: scheme.primary,
            ),
          ),
        ),
        for (final (int i, DownloadTask task) in tasks.indexed) ...<Widget>[
          if (i > 0)
            Divider(
              height: 1,
              indent: 52,
              color: Theme.of(context).brightness == Brightness.dark
                  ? scheme.outlineVariant
                  : AppColors.border,
            ),
          _LibraryTile(
            task: task,
            group: group,
            selected: selected.contains(task.id),
            selecting: selecting,
            onToggle: onToggle,
            onDelete: onDelete,
          ),
        ],
      ],
    );
  }
}

/// 稿子 `.file-item`：彩色图标块 + 名称/元信息行 + 更多按钮。
/// 多选态保留原有的勾选圆圈入口。
class _LibraryTile extends ConsumerWidget {
  const _LibraryTile({
    required this.task,
    required this.group,
    required this.selected,
    required this.selecting,
    required this.onToggle,
    required this.onDelete,
  });

  final DownloadTask task;
  final LibraryGroup group;
  final bool selected;
  final bool selecting;
  final void Function(String id) onToggle;
  final void Function(DownloadTask task) onDelete;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final String size = FormatUtil.bytes(task.totalBytes);
    final _FileIconStyle iconStyle = _iconStyleFor(group);

    final Widget row = Row(
      spacing: 12,
      children: <Widget>[
        if (selecting)
          Icon(
            selected ? Icons.check_circle : Icons.radio_button_unchecked,
            size: 20,
            color: selected ? scheme.primary : scheme.outline,
          )
        else
          _FileIcon(style: iconStyle),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 3,
            children: <Widget>[
              Text(
                task.fileName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: isDark ? scheme.onSurface : AppColors.text1,
                ),
              ),
              Text(
                [
                  if (size.isNotEmpty) size,
                  task.container?.toUpperCase() ?? '',
                ].where((String s) => s.isNotEmpty).join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  color: isDark ? scheme.onSurfaceVariant : AppColors.text3,
                ),
              ),
            ],
          ),
        ),
        if (!selecting)
          // 稿子 .more-btn：36×36，按下缩放 + fill-2 底。菜单样式与稿子
          // .engine-menu 对齐（白底描边、圆角 12、13px 字）。
          PopupMenuButton<String>(
            padding: EdgeInsets.zero,
            tooltip: '更多操作',
            position: PopupMenuPosition.under,
            elevation: 8,
            color: isDark ? scheme.surfaceContainerHighest : Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: isDark ? scheme.outline : AppColors.border,
              ),
            ),
            itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
              _menuAction('open', '打开'),
              if (PlatformInfo.current == AppPlatform.android)
                _menuAction('share', '分享'),
              _menuAction('export', '导出'),
              _menuAction('remove', '移除记录'),
              _menuAction('delete', '删除文件'),
            ],
            onSelected: (String value) async {
              final ScaffoldMessengerState messenger = ScaffoldMessenger.of(
                context,
              );
              final String? path = task.savedPath;
              final DownloadQueue queue = ref.read(downloadQueueProvider);
              switch (value) {
                case 'open':
                  if (path != null && !await MediaExporter.openFile(path)) {
                    messenger.showSnackBar(
                      const SnackBar(
                        content: Text('没有找到能打开这个文件的应用'),
                        duration: Duration(seconds: 2),
                      ),
                    );
                  }
                case 'share':
                  if (path != null && !await MediaExporter.shareFile(path)) {
                    messenger.showSnackBar(
                      const SnackBar(
                        content: Text('没有找到能分享这个文件的应用'),
                        duration: Duration(seconds: 2),
                      ),
                    );
                  }
                case 'export':
                  final ExportResult result = await queue.export(task.id);
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(result.displayMessage),
                      duration: const Duration(seconds: 2),
                    ),
                  );
                case 'remove':
                  queue.remove(task.id);
                case 'delete':
                  // 删文件不可逆，走多选里那条带确认的路径，不在这里另写一套。
                  onToggle(task.id);
                  onDelete(task);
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
                    'more',
                    size: 19,
                    color: isDark ? scheme.onSurfaceVariant : AppColors.text2,
                  ),
                ),
              ),
            ),
          ),
      ],
    );

    return PressableScale(
      scale: 0.985,
      onTap: selecting
          ? () => onToggle(task.id)
          : () async {
              final String? path = task.savedPath;
              if (path == null) return;
              if (!await MediaExporter.openFile(path)) {
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('没有找到能打开这个文件的应用'),
                    duration: Duration(seconds: 2),
                  ),
                );
              }
            },
      // 长按进多选：比先找「多选」按钮顺手，和系统文件管理器一致。
      onLongPress: () => onToggle(task.id),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: row,
      ),
    );
  }
}

/// 类型图标块的配色，对应稿子 .f-icon 的 purple / violet / green / blue。
class _FileIconStyle {
  const _FileIconStyle(this.background, this.icon, this.iconName);

  final Color background;
  final Color icon;
  final String iconName;
}

_FileIconStyle _iconStyleFor(LibraryGroup group) {
  switch (group) {
    case LibraryGroup.video:
      return _FileIconStyle(AppColors.brand1, AppColors.brand5, 'film');
    case LibraryGroup.audio:
      return _FileIconStyle(
        AppColors.accent1,
        const Color(0xFF9A16D8),
        'music',
      );
    case LibraryGroup.image:
      return _FileIconStyle(AppColors.successBg, AppColors.success, 'image');
    case LibraryGroup.other:
      return _FileIconStyle(AppColors.infoBg, AppColors.info, 'file');
  }
}

/// 44×44 彩色图标块，对应稿子 `.f-icon`。
class _FileIcon extends StatelessWidget {
  const _FileIcon({required this.style});

  final _FileIconStyle style;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: isDark
            ? Theme.of(context).colorScheme.surfaceContainerHighest
            : style.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark
              ? Theme.of(context).colorScheme.outlineVariant
              : style.icon.withValues(alpha: 0.22),
        ),
      ),
      child: Center(
        child: DesignIcon(style.iconName, size: 21, color: style.icon),
      ),
    );
  }
}

/// 稿子 `.search-wrap` + `.field`：46px、1.5px 描边、圆角 12、聚焦品牌描边。
class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color hint = isDark ? scheme.onSurfaceVariant : AppColors.text3;

    return Focus(
      child: Builder(
        builder: (BuildContext context) {
          final bool focused = Focus.of(context).hasFocus;
          return Container(
            height: 46,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: isDark ? scheme.surfaceContainerHighest : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                width: 1.5,
                color: focused
                    ? (isDark ? scheme.primary : AppColors.brand5)
                    : (isDark ? scheme.outline : AppColors.borderStrong),
              ),
            ),
            child: Row(
              children: <Widget>[
                DesignIcon('search', size: 18, color: hint),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: controller,
                    style: const TextStyle(fontSize: 14),
                    // 点输入框以外的任意位置都收起键盘（默认行为在移动端不可靠）
                    onTapOutside: (_) =>
                        FocusManager.instance.primaryFocus?.unfocus(),
                    decoration: InputDecoration(
                      isDense: true,
                      border: InputBorder.none,
                      hintText: '搜索文件名',
                      hintStyle: TextStyle(fontSize: 14, color: hint),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.hasQuery});

  final bool hasQuery;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          DesignIcon(
            hasQuery ? 'search' : 'folder',
            size: 52,
            color: isDark ? scheme.primary : AppColors.brand4,
          ),
          const SizedBox(height: 16),
          Text(
            hasQuery ? '没有匹配的文件' : '下载库还是空的',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: isDark ? scheme.onSurface : AppColors.text1,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            hasQuery ? '换个关键词试试' : '下载完成的文件会出现在这里',
            style: TextStyle(
              fontSize: 12,
              color: isDark ? scheme.onSurfaceVariant : AppColors.text3,
            ),
          ),
        ],
      ),
    );
  }
}

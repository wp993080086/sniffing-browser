import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/theme/app_bar.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/pressable.dart';
import '../../browser/presentation/design_icon.dart';
import '../data/history_service.dart';
import '../domain/history_entry.dart';
import 'empty_hint.dart';

/// 历史记录页。
///
/// 按天分组，最新的在最前。点一条就在当前页签打开并关掉本页——历史页是
/// 中途经过的地方，不该留在返回栈里。
class HistoryPage extends ConsumerWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final HistoryService history = ref.watch(historyProvider);
    final List<HistoryEntry> entries = List<HistoryEntry>.of(history.entries)
      ..sort(
        (HistoryEntry a, HistoryEntry b) => b.visitedAt.compareTo(a.visitedAt),
      );

    return Scaffold(
      appBar: AppAppBar(
        titleText: '历史记录',
        actions: <Widget>[
          if (entries.isNotEmpty)
            TextButton(
              onPressed: () => _confirmClear(context, ref),
              child: const Text('清空', style: TextStyle(fontSize: 12)),
            ),
        ],
      ),
      body: entries.isEmpty
          ? const EmptyHint(
              iconName: 'history',
              title: '还没有浏览记录',
              hint: '打开过的网页会出现在这里',
            )
          : ListView.builder(
              // 稿子 .entry-list：padding 8 16 90（底部留手势条空间）
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
              itemCount: _rowCount(entries),
              itemBuilder: (BuildContext context, int index) {
                final _Row row = _rowAt(entries, index);
                final String? label = row.label;
                if (label != null) return _DayHeader(label: label);
                // 稿子分隔线只在条目之间画（上一行也是条目时）
                final bool showDivider =
                    index > 0 && _rowAt(entries, index - 1).label == null;
                return _HistoryTile(
                  entry: row.entry!,
                  showDivider: showDivider,
                );
              },
            ),
    );
  }

  /// 行数 = 条目数 + 日期小标题数。用函数算而不是先摊平成 List，
  /// 500 条时能省一次全量对象分配。
  static int _rowCount(List<HistoryEntry> entries) {
    int rows = entries.length;
    String? last;
    for (final HistoryEntry entry in entries) {
      final String label = _dayLabel(entry.visitedAt);
      if (label != last) {
        rows++;
        last = label;
      }
    }
    return rows;
  }

  static _Row _rowAt(List<HistoryEntry> entries, int index) {
    int cursor = 0;
    String? last;
    for (final HistoryEntry entry in entries) {
      final String label = _dayLabel(entry.visitedAt);
      if (label != last) {
        if (cursor == index) return _Row.header(label);
        cursor++;
        last = label;
      }
      if (cursor == index) return _Row.item(entry);
      cursor++;
    }
    // 越界不该发生（行数由 _rowCount 保证），兜底返回最后一条。
    return _Row.item(entries.last);
  }

  Future<void> _confirmClear(BuildContext context, WidgetRef ref) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('清空浏览记录？'),
        content: const Text('收藏夹不受影响。'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('清空'),
          ),
        ],
      ),
    );
    if (ok == true) ref.read(historyProvider).clear();
  }
}

/// 「今天 / 昨天 / 11月13日」。
String _dayLabel(DateTime time) {
  final DateTime now = DateTime.now();
  final DateTime today = DateTime(now.year, now.month, now.day);
  final DateTime day = DateTime(time.year, time.month, time.day);
  final int diff = today.difference(day).inDays;
  if (diff == 0) return '今天';
  if (diff == 1) return '昨天';
  if (now.year == time.year) return '${time.month}月${time.day}日';
  return '${time.year}年${time.month}月${time.day}日';
}

String _clock(DateTime time) {
  final String hh = time.hour.toString().padLeft(2, '0');
  final String mm = time.minute.toString().padLeft(2, '0');
  return '$hh:$mm';
}

/// ListView 的一行：要么是日期小标题，要么是一条记录。
class _Row {
  const _Row.header(this.label) : entry = null;
  const _Row.item(this.entry) : label = null;

  final String? label;
  final HistoryEntry? entry;
}

/// 稿子 `.date-label`：11px text-3 加粗。
class _DayHeader extends StatelessWidget {
  const _DayHeader({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 8, 2, 4),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: Theme.of(context).brightness == Brightness.dark
              ? scheme.onSurfaceVariant
              : AppColors.text3,
        ),
      ),
    );
  }
}

/// 稿子 `.entry`：34×34 图标块 + 标题/元信息；`:active` scale .985，
/// 点按打开，长按删除（稿子没画删除入口）。
class _HistoryTile extends ConsumerWidget {
  const _HistoryTile({required this.entry, required this.showDivider});

  final HistoryEntry entry;

  /// 上一行也是条目时，行顶画一条缩进到文本起点的分隔线。
  final bool showDivider;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color desc = isDark ? scheme.onSurfaceVariant : AppColors.text3;

    return Column(
      children: <Widget>[
        if (showDivider)
          Container(
            height: 1,
            margin: const EdgeInsets.only(left: 46),
            color: isDark ? scheme.outlineVariant : AppColors.border,
          ),
        PressableScale(
          scale: 0.985,
          onTap: () {
            Navigator.of(context).pop();
            ref.read(tabManagerProvider).navigate(entry.url);
          },
          onLongPress: () => ref.read(historyProvider).remove(entry.url),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Row(
              spacing: 12,
              children: <Widget>[
                // 稿子 .e-icon：34×34 圆角 8，fill-2 底
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: isDark
                        ? scheme.surfaceContainerHighest
                        : AppColors.fill2,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Center(
                    child: DesignIcon('globe', size: 16, color: desc),
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        entry.displayTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: isDark ? scheme.onSurface : AppColors.text1,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${entry.host} · ${_clock(entry.visitedAt)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 10, color: desc),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/theme/app_bar.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/pressable.dart';
import '../../browser/presentation/design_icon.dart';
import '../data/bookmark_service.dart';
import '../domain/bookmark_entry.dart';
import 'empty_hint.dart';

/// 收藏夹。
///
/// 和历史上的差别不只是「谁存的」：收藏是用户自己挑的，所以默认长期保留，
/// 只有主动取消才会消失；也不按天分组，按加入时间倒序一条到底。
class BookmarkPage extends ConsumerWidget {
  const BookmarkPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final BookmarkService bookmarks = ref.watch(bookmarkProvider);
    final List<BookmarkEntry> entries =
        List<BookmarkEntry>.of(bookmarks.entries)..sort(
          (BookmarkEntry a, BookmarkEntry b) =>
              b.createdAt.compareTo(a.createdAt),
        );

    return Scaffold(
      appBar: AppAppBar(
        titleText: '收藏夹',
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
              iconName: 'star',
              title: '还没有收藏',
              hint: '点地址栏右侧的星标收藏当前页',
            )
          : ListView.separated(
              // 稿子 .entry-list：padding 8 16 90（底部留手势条空间）
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
              itemCount: entries.length,
              separatorBuilder: (BuildContext context, int index) =>
                  // 稿子分隔线缩进到文本起点（图标 34 + 间距 12）
                  Container(
                    height: 1,
                    margin: const EdgeInsets.only(left: 46),
                    color: Theme.of(context).dividerColor,
                  ),
              itemBuilder: (BuildContext context, int index) =>
                  _BookmarkTile(entry: entries[index]),
            ),
    );
  }

  Future<void> _confirmClear(BuildContext context, WidgetRef ref) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('清空收藏夹？'),
        content: const Text('浏览记录不受影响。'),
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
    if (ok == true) ref.read(bookmarkProvider).clear();
  }
}

/// 稿子 `.entry`：图标块 + 标题/域名 + 右侧实心星标；`:active` scale .985，
/// 点按打开，星标按下 scale .85 并取消收藏。
class _BookmarkTile extends ConsumerWidget {
  const _BookmarkTile({required this.entry});

  final BookmarkEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color desc = isDark ? scheme.onSurfaceVariant : AppColors.text3;

    return PressableScale(
      scale: 0.985,
      onTap: () {
        Navigator.of(context).pop();
        ref.read(tabManagerProvider).navigate(entry.url);
      },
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
              child: Center(child: DesignIcon('globe', size: 16, color: desc)),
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
                    entry.host,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 10, color: desc),
                  ),
                ],
              ),
            ),
            // 稿子 .e-star.on：34×34 圆钮，实心星标品牌色，按压 scale .85
            PressableScale(
              scale: 0.85,
              onTap: () => ref.read(bookmarkProvider).remove(entry.url),
              child: SizedBox(
                width: 34,
                height: 34,
                child: Center(
                  child: DesignIcon(
                    'star-fill',
                    size: 17,
                    color: isDark ? scheme.primary : AppColors.brand6,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

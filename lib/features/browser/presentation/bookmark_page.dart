import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/theme/app_bar.dart';
import '../../../core/theme/app_card.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/confirm_dialog.dart';
import '../../../core/theme/pressable.dart';
import '../../browser/presentation/design_icon.dart';
import '../../downloader/presentation/file_icon.dart';
import '../data/bookmark_service.dart';
import '../domain/bookmark_entry.dart';
import 'empty_hint.dart';

/// 收藏夹。
///
/// 和历史上的差别不只是「谁存的」：收藏是用户自己挑的，所以默认长期保留，
/// 只有主动取消才会消失；也不按天分组，按加入时间倒序一条到底。
///
/// 条目卡片与下载任务卡同款（AppCard + 44 图标块 + 右侧操作钮）。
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
              iconName: 'common/star',
              title: '还没有收藏',
              hint: '点地址栏右侧的星标收藏当前页',
            )
          : ListView.separated(
              // 顶部 6、卡片间距 12，对齐下载页卡片列表；底部留手势条空间
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 90),
              itemCount: entries.length,
              separatorBuilder: (BuildContext context, int index) =>
                  const SizedBox(height: 12),
              itemBuilder: (BuildContext context, int index) =>
                  _BookmarkTile(entry: entries[index]),
            ),
    );
  }

  Future<void> _confirmClear(BuildContext context, WidgetRef ref) async {
    final bool ok = await showConfirmDialog(
      context,
      title: '清空收藏夹？',
      content: '浏览记录不受影响。',
      confirmText: '清空',
    );
    if (ok) ref.read(bookmarkProvider).clear();
  }
}

/// 任务卡样式的收藏条目：44 图标块 + 标题/域名 + 右侧实心星标。
/// 点按打开，星标按下 scale .85 并取消收藏；整卡按压 scale .98。
class _BookmarkTile extends ConsumerWidget {
  const _BookmarkTile({required this.entry});

  final BookmarkEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color desc = isDark ? scheme.onSurfaceVariant : AppColors.text3;

    return PressableScale(
      scale: 0.98,
      onTap: () {
        Navigator.of(context).pop();
        ref.read(tabManagerProvider).navigate(entry.url);
      },
      child: AppCard(
        child: Row(
          spacing: 12,
          children: <Widget>[
            // 稿子 .f-icon 同规格图标块（44×44，purple 配色）
            FileIcon(
              style: const FileIconStyle(
                AppColors.brand1,
                AppColors.brand5,
                'common/globe',
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 10,
                children: <Widget>[
                  Text(
                    entry.displayTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: isDark ? scheme.onSurface : AppColors.text1,
                    ),
                  ),
                  Text(
                    entry.host,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: desc),
                  ),
                ],
              ),
            ),
            // 稿子 .more-btn 规格：36×36，按压 scale .85 + fill-2 底
            PressableScale(
              scale: 0.85,
              onTap: () => ref.read(bookmarkProvider).remove(entry.url),
              pressedColor: isDark
                  ? scheme.surfaceContainerHighest
                  : AppColors.fill2,
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 36,
                height: 36,
                child: Center(
                  child: DesignIcon(
                    'common/star-fill',
                    size: 19,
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

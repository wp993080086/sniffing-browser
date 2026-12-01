import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/pressable.dart';
import '../../browser/providers/tab_manager.dart';
import '../data/sniffer_service.dart';
import '../domain/media_item.dart';
import '../domain/media_type.dart';
import '../../browser/presentation/design_icon.dart';
import 'resource_tile.dart';

/// 打开资源面板（底部抽屉）。
///
/// 视觉 1:1 对照 design/mobile/sniff.html 的 `.drawer`：
/// fill-1 底、顶部圆角 22、自定义 grabber。高度取页面总高度的 80%
/// （稿子写的 78% 以用户要求为准）。
Future<void> showResourcePanel(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    backgroundColor: Colors.transparent,
    builder: (BuildContext context) => Container(
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark
            ? Theme.of(context).colorScheme.surfaceContainerLow
            : AppColors.fill1,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      ),
      height: MediaQuery.of(context).size.height * 0.8,
      child: const ResourcePanel(),
    ),
  );
}

class ResourcePanel extends ConsumerStatefulWidget {
  const ResourcePanel({super.key});

  @override
  ConsumerState<ResourcePanel> createState() => _ResourcePanelState();
}

class _ResourcePanelState extends ConsumerState<ResourcePanel> {
  /// null 表示“全部”。
  MediaType? _filter;

  @override
  Widget build(BuildContext context) {
    // 嗅探结果是「当前页签」自己的那一份。切页签时 tabManager 通知重建，
    // 面板会跟着换成另一个页签的列表。
    final TabManager tabs = ref.watch(tabManagerProvider);
    return ListenableBuilder(
      listenable: tabs.activeSniffer,
      builder: (BuildContext context, Widget? child) =>
          _buildPanel(context, tabs.activeSniffer),
    );
  }

  Widget _buildPanel(BuildContext context, SnifferService sniffer) {
    final List<MediaItem> all = sniffer.items;
    final List<MediaItem> visible = _filter == null
        ? all
        : all.where((MediaItem item) => item.type == _filter).toList();

    return Column(
      children: <Widget>[
        // 稿子 .grabber：44×4 圆角条
        Container(
          margin: const EdgeInsets.only(top: 10),
          width: 44,
          height: 4,
          decoration: BoxDecoration(
            color: Theme.of(context).brightness == Brightness.dark
                ? Theme.of(context).colorScheme.outlineVariant
                : AppColors.borderStrong,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        _DrawerHead(sniffer: sniffer, count: all.length),
        // 稿子空态抽屉没有 chips 行，头部下面直接是空态
        if (all.isNotEmpty)
          _DrawerChips(
            sniffer: sniffer,
            filter: _filter,
            onSelect: (MediaType? type) => setState(() => _filter = type),
          ),
        Expanded(
          child: visible.isEmpty
              ? const _EmptyState()
              : ListView.separated(
                  // 稿子 .res-list：上下 8、左右 16、底部 24
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: visible.length,
                  separatorBuilder: (BuildContext context, int index) =>
                      Divider(
                        height: 1,
                        indent: 60,
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Theme.of(context).colorScheme.outlineVariant
                            : AppColors.border,
                      ),
                  itemBuilder: (BuildContext context, int index) =>
                      ResourceTile(item: visible[index]),
                ),
        ),
      ],
    );
  }
}

/// 抽屉头：标题 + 计数 + 清空，对应稿子 `.drawer-head`。
class _DrawerHead extends StatelessWidget {
  const _DrawerHead({required this.sniffer, required this.count});

  final SnifferService sniffer;
  final int count;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color brand = isDark ? scheme.primary : AppColors.brand6;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: Row(
        children: <Widget>[
          Text(
            '捕获到的资源',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: isDark ? scheme.onSurface : AppColors.text1,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$count',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: isDark ? scheme.onSurfaceVariant : AppColors.text3,
            ),
          ),
          const Spacer(),
          if (count > 0)
            // 稿子 .clear:active { background:var(--brand-1); transform:scale(.94) }
            PressableScale(
              scale: 0.94,
              onTap: sniffer.clear,
              pressedColor: isDark ? scheme.primaryContainer : AppColors.brand1,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Text(
                  '清空',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: brand,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 类型筛选 chips，对应稿子 `.chips` / `.chip`：
/// 白底描边胶囊，选中态品牌渐变 + 白字 + 左侧 check。
/// 0 计数的类型也显示（稿子如此），只是不带数字。
class _DrawerChips extends StatelessWidget {
  const _DrawerChips({
    required this.sniffer,
    required this.filter,
    required this.onSelect,
  });

  final SnifferService sniffer;

  /// null 表示「全部」。
  final MediaType? filter;
  final ValueChanged<MediaType?> onSelect;

  @override
  Widget build(BuildContext context) {
    final List<MediaItem> all = sniffer.items;
    return SizedBox(
      height: 38,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
        children: <Widget>[
          _DrawerChip(
            label: '全部',
            count: all.length,
            selected: filter == null,
            onTap: () => onSelect(null),
          ),
          for (final MediaType type in <MediaType>[
            MediaType.image,
            MediaType.video,
            MediaType.audio,
            MediaType.hls,
          ])
            _DrawerChip(
              label: type.label,
              count: sniffer.countOf(type),
              selected: filter == type,
              onTap: () => onSelect(type),
            ),
        ],
      ),
    );
  }
}

class _DrawerChip extends StatelessWidget {
  const _DrawerChip({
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
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    // 稿子 .chip:active { transform:scale(.94) }
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: PressableScale(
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
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (selected) ...<Widget>[
                DesignIcon('check', size: 14, color: Colors.white),
                const SizedBox(width: 5),
              ],
              Text(
                count > 0 ? '$label $count' : label,
                style: TextStyle(
                  // 胶囊总高 38、上下 padding 占掉 24，文字实际可用只有
                  // 14px，不压行高的话 12px 字（默认行高 ~16.8）会上下被裁。
                  height: 1.0,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: selected
                      ? Colors.white
                      : (isDark ? scheme.onSurfaceVariant : AppColors.text2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 抽屉空态，对应稿子 `.empty.empty-drawer`。
class _EmptyState extends StatelessWidget {
  const _EmptyState();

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
              'radar',
              size: 52,
              color: isDark ? scheme.primary : AppColors.brand4,
            ),
            const SizedBox(height: 16),
            Text(
              '还没有捕获到资源',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: isDark ? scheme.onSurface : AppColors.text1,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '打开一个含图片、音频或视频的页面，\n播放一下视频再回到这里看看。',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                height: 1.7,
                color: isDark ? scheme.onSurfaceVariant : AppColors.text3,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

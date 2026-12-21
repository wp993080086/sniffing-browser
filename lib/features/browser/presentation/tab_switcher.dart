import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/drawer_sheet.dart';
import '../../../core/theme/pressable.dart';
import '../../browser/providers/browser_tab.dart';
import '../providers/tab_manager.dart';
import 'design_icon.dart';

/// 打开页签切换器。
///
/// 用底部 Modal 而不是自定义浮层：返回手势关掉它由 Navigator 自己处理，
/// 不用和浏览器的 PopScope 抢优先级。
///
/// 视觉 1:1 对照 design/tabs.html 的 `.drawer`：fill-1 底、顶部圆角
/// 22、高度取页面总高度的 80%。
Future<void> showTabSwitcher(BuildContext context) {
  // 高度取页面总高度的 80%。
  return showDrawerSheet<void>(
    context: context,
    builder: (BuildContext context) => SizedBox(
      height: MediaQuery.of(context).size.height * 0.8,
      child: const _TabSwitcherSheet(),
    ),
  );
}

class _TabSwitcherSheet extends ConsumerWidget {
  const _TabSwitcherSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TabManager tabs = ref.watch(tabManagerProvider);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color brand = isDark ? scheme.primary : AppColors.brand6;

    return Column(
      children: <Widget>[
        // 稿子 .grabber：44×4 圆角条
        Container(
          margin: const EdgeInsets.only(top: 10),
          width: 44,
          height: 4,
          decoration: BoxDecoration(
            color: isDark ? scheme.outlineVariant : AppColors.borderStrong,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        // 稿子 .drawer-head：标题 + 计数 + 全部关闭
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Row(
            children: <Widget>[
              Text(
                '页签',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  color: isDark ? scheme.onSurface : AppColors.text1,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${tabs.tabCount}',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: isDark ? scheme.onSurfaceVariant : AppColors.text3,
                ),
              ),
              const Spacer(),
              // 起始页常驻，新建等价于回起始页；这里换成更实用的「全部关闭」。
              if (tabs.tabCount > 0)
                PressableScale(
                  scale: 0.94,
                  onTap: () {
                    ref.read(tabManagerProvider).closeAllTabs();
                    Navigator.of(context).pop();
                  },
                  pressedColor: isDark
                      ? scheme.primaryContainer
                      : AppColors.brand1,
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: Text(
                      '全部关闭',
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
        ),
        // 稿子 .tab-grid：两栏等高卡片，间距 12，底部留 24
        Expanded(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              // 卡片内容固定（域名一行 + 名称两行 + 底部色块）。
              // 148 = 上下 32 padding + 域名 14 + 名称两行 36.4 + 间距 16，
              // 剩余约 50 给色块；标题不足两行也按两行占位，卡片高度一致。
              const double cardHeight = 148;
              final double cardWidth = (constraints.maxWidth - 12) / 2;
              return GridView.count(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: cardWidth / cardHeight,
                children: <Widget>[
                  for (final BrowserTab tab in tabs.tabs)
                    _TabCard(tab: tab, active: tab.id == tabs.activeId),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

/// 没有 title 时退回一句占位，不要拿域名再显示一遍 —— 上面那行已经写了。
String _title(BrowserTab tab) {
  final String title = tab.page.title.trim();
  if (title.isNotEmpty) return title;
  return tab.displayHost.isEmpty ? '新页签' : '未命名页面';
}

/// 页签卡片，对应稿子 `.tab-card`：圆角 16、1.5px 描边、白底；
/// 激活态 brand-1 底 + brand-5 描边 + 3px 光环。
/// 起始页是 `.fixed` 变体：图标 + 文案居中，没有关闭键。
class _TabCard extends ConsumerWidget {
  const _TabCard({required this.tab, required this.active});

  final BrowserTab tab;
  final bool active;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color brand = isDark ? scheme.primary : AppColors.brand5;
    // 标题固定占两行高度（随系统字号缩放），色块随之收缩，卡片高度保持一致。
    final double titleHeight =
        MediaQuery.textScalerOf(context).scale(13) * 1.4 * 2;

    // 稿子 .tab-card:active { transform:scale(.97) }
    return PressableScale(
      scale: 0.97,
      onTap: () {
        ref.read(tabManagerProvider).activateTab(tab.id);
        Navigator.of(context).pop();
      },
      child: Container(
        decoration: BoxDecoration(
          color: active
              // 深色下 primaryContainer 与未选中卡片的 surfaceContainerHighest
              // 明度接近，选中态认不出来；压到 surface 靠亮紫描边和光环区分。
              ? (isDark ? scheme.surface : AppColors.brand1)
              : (isDark ? scheme.surfaceContainerHighest : Colors.white),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: active
                ? brand
                : (isDark ? scheme.outline : AppColors.border),
            width: 1.5,
          ),
          boxShadow: active
              ? const <BoxShadow>[
                  // 稿子 .tab-card.on: 0 0 0 3px rgba(117,121,255,.12)
                  BoxShadow(color: Color(0x1F7579FF), spreadRadius: 3),
                ]
              : null,
        ),
        // 内边距由内容层自己承担：关闭键按稿子是贴着卡片角的绝对定位
        // （.close-btn top:2px right:2px），套在 padding 里会往内缩一圈，
        // 看起来卡在圆角和文字之间，就是「布局乱」的来源。
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: tab.pinned
                    // 起始页：固定不可关闭，图标 + 文案居中
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        spacing: 8,
                        children: <Widget>[
                          DesignIcon('common/home', size: 26, color: brand),
                          Text(
                            '主页',
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.4,
                              fontWeight: FontWeight.w600,
                              color: isDark
                                  ? scheme.onSurface
                                  : AppColors.text1,
                            ),
                          ),
                        ],
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 8,
                        children: <Widget>[
                          Text(
                            tab.displayHost.isEmpty ? '新页签' : tab.displayHost,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10,
                              height: 1.4,
                              color: isDark
                                  ? scheme.onSurfaceVariant
                                  : AppColors.text3,
                            ),
                          ),
                          // 稿子 .name：标题超宽省略；固定两行高度，
                          // 短标题也占满两行，卡片底部色块对齐且随之缩小。
                          SizedBox(
                            width: double.infinity,
                            height: titleHeight,
                            child: Text(
                              _title(tab),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.4,
                                fontWeight: FontWeight.w600,
                                color: isDark
                                    ? scheme.onSurface
                                    : AppColors.text1,
                              ),
                            ),
                          ),
                          // 稿子 .preview：渐变浅底预览块（margin-top:auto 贴底）。
                          // 必须 Expanded + 撑满宽度：Container 不定宽会缩成
                          // 图标大小（CSS 块级元素默认撑满一行，Flutter 不是）；
                          // 与 Spacer 分剩余空间会把块压扁、标题下留大空隙。
                          // 字体放大、文字变高时块体收缩让位，不会溢出。
                          Expanded(
                            child: Container(
                              width: double.infinity,
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  begin: Alignment.bottomCenter,
                                  end: Alignment.topCenter,
                                  colors: <Color>[
                                    Color(0x14B224EF),
                                    Color(0x147579FF),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isDark
                                      ? scheme.outlineVariant
                                      : AppColors.brand2,
                                ),
                              ),
                              child: Center(
                                child: _TabFavicon(tab: tab, color: brand),
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
            // 起始页没有关闭键：它是浏览器的一部分，不是用户开的窗口。
            // 稿子 .close-btn：top:2px right:2px 贴卡片角（图标中心距角 18px）；
            // :active { background:var(--fill-2); transform:scale(.85) }
            if (!tab.pinned)
              Positioned(
                top: 2,
                right: 2,
                child: Tooltip(
                  message: '关闭页签',
                  child: PressableScale(
                    scale: 0.85,
                    onTap: () => ref.read(tabManagerProvider).closeTab(tab.id),
                    pressedColor: isDark
                        ? scheme.surfaceContainerHighest
                        : AppColors.fill2,
                    borderRadius: BorderRadius.circular(16),
                    child: SizedBox(
                      width: 32,
                      height: 32,
                      child: Center(
                        child: DesignIcon(
                          'common/close',
                          size: 18,
                          color: isDark
                              ? scheme.onSurfaceVariant
                              : AppColors.text3,
                        ),
                      ),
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

/// 页签卡片色块里的图标：读到站点图标就用站点图标，否则回退默认影片图标。
/// 两者尺寸一致（22），切换时不会跳动。
class _TabFavicon extends StatelessWidget {
  const _TabFavicon({required this.tab, required this.color});

  final BrowserTab tab;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final String url = tab.page.faviconUrl;
    final Widget fallback = DesignIcon('media/film', size: 22, color: color);
    if (url.isEmpty) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: Image.network(
        url,
        width: 22,
        height: 22,
        fit: BoxFit.contain,
        loadingBuilder:
            (BuildContext context, Widget child, ImageChunkEvent? progress) =>
                progress == null ? child : fallback,
        errorBuilder:
            (BuildContext context, Object error, StackTrace? stackTrace) =>
                fallback,
      ),
    );
  }
}

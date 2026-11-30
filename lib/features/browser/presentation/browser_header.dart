import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/pressable.dart';
import '../../downloader/presentation/download_page.dart';
import '../../settings/presentation/settings_page.dart';
import '../providers/tab_manager.dart';
import 'address_bar.dart';
import 'design_icon.dart';
import 'tab_switcher.dart';

/// 顶栏，两层。
///
/// 第一层是导航与输入（后退 / 前进 / 地址栏 / 刷新），第二层是「能干什么」
/// （搜索引擎、下载、设置）。分开的理由很实际：以前全塞在 52px 的
/// AppBar 里，地址栏只剩一半宽度，功能按钮还得跟标题抢位置。
///
/// 视觉 1:1 对照 design/mobile/browser.html 的 `.toolbar`。
///
/// 日志入口不在这里：它和「设置 → 排查」是同一个页面，留两个入口只会让人
/// 猜哪个才是正路。
class BrowserHeader extends ConsumerWidget {
  const BrowserHeader({super.key, required this.onNavigate});

  final ValueChanged<String> onNavigate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TabManager browser = ref.watch(tabManagerProvider);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    // 顶栏不再是 AppBar，状态栏图标的明暗要自己声明，否则深色主题下看不见。
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
          .copyWith(statusBarColor: Colors.transparent),
      child: Material(
        color: scheme.surface,
        child: SafeArea(
          bottom: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              AddressBar(onSubmit: onNavigate),
              const _ToolbarRow(),
              ValueListenableBuilder<double>(
                valueListenable: browser.progress,
                builder: (BuildContext context, double value, Widget? child) {
                  // 留着 2px 占位，加载开始/结束不会让网页整体跳一下。
                  if (value >= 1 || value <= 0) {
                    return const SizedBox(height: 2);
                  }
                  return LinearProgressIndicator(value: value, minHeight: 2);
                },
              ),
              Container(
                height: 1,
                color: isDark ? scheme.outlineVariant : AppColors.border,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 第二行：引擎切换 + 盾牌 / 页签 / 下载 / 设置。
/// 稿子 `.tb-row`：上边距 4px，左右 16，底部 8，按钮间距 4px。
class _ToolbarRow extends StatelessWidget {
  const _ToolbarRow();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Row(
        spacing: 4,
        children: <Widget>[
          _EngineButton(),
          Spacer(),
          _RedirectGuardButton(),
          _TabsButton(),
          _DownloadButton(),
          _SettingsButton(),
        ],
      ),
    );
  }
}

/// 搜索引擎切换。放在第二层最左：它影响的是「输入会被当成什么」，属于功能而非导航。
///
/// 对应稿子 `.engine-chip`（描边胶囊）+ `.engine-menu`（150px 下拉，
/// 选中项 brand-1 底 + 右侧勾）。
class _EngineButton extends ConsumerWidget {
  const _EngineButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final SearchEngine engine = ref.watch(tabManagerProvider).searchEngine;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color brand = isDark ? scheme.primary : AppColors.brand6;

    return PopupMenuButton<SearchEngine>(
      tooltip: '切换搜索引擎',
      padding: EdgeInsets.zero,
      position: PopupMenuPosition.under,
      elevation: 8,
      color: isDark ? scheme.surfaceContainerHighest : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: isDark ? scheme.outline : AppColors.border),
      ),
      // 稿子 .engine-menu 宽 150px
      constraints: const BoxConstraints(minWidth: 150),
      onSelected: (SearchEngine value) =>
          ref.read(tabManagerProvider).setSearchEngine(value),
      itemBuilder: (BuildContext context) => <PopupMenuEntry<SearchEngine>>[
        for (final SearchEngine item in SearchEngine.values)
          PopupMenuItem<SearchEngine>(
            value: item,
            height: 38,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: item == engine
                    ? (isDark ? scheme.primaryContainer : AppColors.brand1)
                    : null,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: <Widget>[
                  Text(
                    item.label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: item == engine
                          ? FontWeight.w600
                          : FontWeight.w400,
                      color: item == engine
                          ? brand
                          : (isDark ? scheme.onSurface : AppColors.text1),
                    ),
                  ),
                  const Spacer(),
                  if (item == engine)
                    DesignIcon('check', size: 15, color: brand),
                ],
              ),
            ),
          ),
      ],
      // 稿子 .engine-chip:active { transform:scale(.95); background:var(--brand-1) }
      child: PressableScale(
        scale: 0.95,
        pressedColor: isDark ? scheme.primaryContainer : AppColors.brand1,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: isDark ? scheme.surfaceContainerHighest : Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: isDark ? scheme.outline : AppColors.borderStrong,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              DesignIcon('search', size: 14, color: brand),
              const SizedBox(width: 6),
              Text(
                engine.label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: isDark ? scheme.onSurface : AppColors.text1,
                ),
              ),
              const SizedBox(width: 6),
              DesignIcon('chev-down', size: 14, color: brand),
            ],
          ),
        ),
      ),
    );
  }
}

/// 跳转隔离开关。
///
/// 开着的时候，脚本发起的跨站顶层跳转不在当前页打开，而是扔进后台页签
/// （用户点链接、站内跳转照常）。视频站的 popunder 点一次能连跳几个广告站，
/// 不隔离的话当前页会被顶成广告落地页 —— 连滚动位置和播放进度都一起丢，
/// 而且之后嗅探到的 m3u8 会带错误的 Referer，下载必然 403。
///
/// 图标本身看不出用途，所以每次切换都报一句当前状态。
class _RedirectGuardButton extends ConsumerWidget {
  const _RedirectGuardButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TabManager tabs = ref.watch(tabManagerProvider);
    final bool on = tabs.blockAutoRedirect;
    return _BarButton(
      // 稿子激活态用实心盾（shield-fill）
      icon: on ? 'shield-fill' : 'shield',
      tooltip: on ? '脚本跳转在后台页签打开（点击关闭）' : '脚本跳转在当前页打开（点击开启）',
      highlighted: on,
      onTap: () {
        final bool next = !on;
        tabs.setBlockAutoRedirect(next);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(next ? '已开启：脚本跳转改在后台页签打开' : '已关闭：脚本跳转直接在当前页打开'),
              duration: const Duration(seconds: 2),
            ),
          );
      },
    );
  }
}

/// 页签入口。点击打开两栏瀑布流选择器。
class _TabsButton extends ConsumerWidget {
  const _TabsButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final int count = ref.watch(tabManagerProvider).tabCount;
    return _BarButton(
      icon: 'tabs',
      tooltip: '页签（$count 个）',
      onTap: () => showTabSwitcher(context),
    );
  }
}

class _DownloadButton extends ConsumerWidget {
  const _DownloadButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final int active = ref.watch(downloadQueueProvider).activeCount;
    return _BarButton(
      icon: 'download',
      count: active,
      highlighted: active > 0,
      tooltip: active > 0 ? '下载队列（$active 个进行中）' : '下载队列',
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (BuildContext context) => const DownloadPage(),
        ),
      ),
    );
  }
}

/// 设置入口。
class _SettingsButton extends StatelessWidget {
  const _SettingsButton();

  @override
  Widget build(BuildContext context) {
    return _BarButton(
      icon: 'settings',
      tooltip: '设置',
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (BuildContext context) => const SettingsPage(),
        ),
      ),
    );
  }
}

/// 第二层统一的按钮样式，对应稿子 `.tb-btn`：36×36、圆角 12、图标 20。
///
/// 用自绘而不是 IconButton：IconButton 的最小点按区 48px，一排四个会把
/// 第二层撑得比第一层还高，看起来比原来更乱。
class _BarButton extends StatelessWidget {
  const _BarButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.count,
    this.highlighted = false,
  });

  final String icon;
  final String tooltip;
  final VoidCallback onTap;
  final int? count;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    // 稿子高亮色 .hl 是 brand-6；深色下太暗，换主题主色
    final Color foreground = highlighted
        ? (isDark ? scheme.primary : AppColors.brand6)
        : (isDark ? scheme.onSurfaceVariant : AppColors.text2);
    final int? badge = count;

    return Tooltip(
      message: tooltip,
      child: PressableScale(
        // 稿子 .tb-btn:active { transform:scale(.88); background:var(--fill-2) }
        scale: 0.88,
        pressedColor: isDark ? scheme.surfaceContainerHighest : AppColors.fill2,
        borderRadius: BorderRadius.circular(12),
        // 点顶栏任何按钮都不该让地址栏继续占着焦点，否则键盘会一直糊在网页上。
        onTap: () {
          FocusManager.instance.primaryFocus?.unfocus();
          onTap();
        },
        child: SizedBox(
          width: 36,
          height: 36,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              DesignIcon(icon, size: 20, color: foreground),
              // 稿子里没有角标；有进行中任务时才挂一个，平时与稿子一致。
              if (badge != null && badge > 0)
                Positioned(
                  right: 0,
                  top: 3,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    constraints: const BoxConstraints(minWidth: 15),
                    decoration: BoxDecoration(
                      color: scheme.primary,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      badge > 99 ? '99+' : '$badge',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 9,
                        height: 1.5,
                        fontWeight: FontWeight.w600,
                        color: scheme.onPrimary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

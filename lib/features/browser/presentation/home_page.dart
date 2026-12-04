import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/brand_logo.dart';
import '../../../core/theme/pressable.dart';
import '../../resolver/presentation/video_resolver_page.dart';
import '../providers/tab_manager.dart';
import 'bookmark_page.dart';
import 'common_sites_page.dart';
import 'design_icon.dart';
import 'history_page.dart';

/// 自写起始页。不发网络请求，输入后由 TabManager 转给当前页签导航。
///
/// 视觉对照 design/mobile/browser.html 的 `.start` 区块：渐变 Logo +
/// 胶囊搜索框 + 四个快捷入口 + 底部免责声明。顶栏在 browser_header.dart。
class HomePage extends ConsumerWidget {
  const HomePage({super.key, this.logoSize = 72});

  /// 首页保持 72；开屏传更小值，避免启动页 logo 过大。
  final double logoSize;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    // 输入框还聚焦着就把键盘带进下一页了，先收起再跳。
    void openPage(Widget page) {
      FocusManager.instance.primaryFocus?.unfocus();
      // push 前先把 WebView 停绘，转场第一帧之前不闪现已打开的页面。
      final TabManager tabs = ref.read(tabManagerProvider);
      tabs.routeOverlayPending = true;
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (BuildContext context) => page))
          .whenComplete(() => tabs.routeOverlayPending = false);
    }

    return ColoredBox(
      color: scheme.surface,
      // 免责声明固定在底部，SafeArea 避开系统导航条；主体仍居中且可滚动。
      child: SafeArea(
        top: false,
        child: Column(
          children: <Widget>[
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  // 视觉重心校正：纯几何居中会被顶栏压得偏下，底部多留 40px
                  // 让主体上移一点（与设计稿 browser.html 的 .start 同步调整）。
                  padding: const EdgeInsets.fromLTRB(28, 0, 28, 40),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      // 稿子 .start：logo 下直接接搜索框（应用名已从稿子移除）
                      BrandLogo(size: logoSize),
                      const SizedBox(height: 24),
                      _StartSearch(
                        onSubmit: (String value) =>
                            ref.read(tabManagerProvider).navigate(value),
                      ),
                      const SizedBox(height: 24),
                      // 四个快捷入口贴着搜索框：输入框是这一屏的主操作，
                      // 历史 / 收藏 / 常用网址 / 解析是它的四个补充动作。
                      //
                      // 四个小按钮靠收紧间距在 320dp 宽的机器上也放得下，不用 Wrap。
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          _QuickAction(
                            icon: 'browser/history',
                            label: '历史记录',
                            onTap: () => openPage(const HistoryPage()),
                          ),
                          const SizedBox(width: 10),
                          _QuickAction(
                            icon: 'common/star',
                            label: '收藏夹',
                            onTap: () => openPage(const BookmarkPage()),
                          ),
                          const SizedBox(width: 10),
                          _QuickAction(
                            icon: 'browser/quick-links',
                            label: '常用网址',
                            onTap: () => openPage(const CommonSitesPage()),
                          ),
                          const SizedBox(width: 10),
                          _QuickAction(
                            icon: 'media/film',
                            label: '视频解析',
                            onTap: () => openPage(const VideoResolverPage()),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(28, 0, 28, 10),
              child: Text(
                '免责声明：使用本软件产生的一切行为与后果均由使用者自行承担，'
                '与作者无关；请遵守法律法规，勿用于侵权或非法用途。',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 10,
                  height: 1.4,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 起始页搜索框：52px 胶囊，聚焦时描边换品牌色并带外发光，对应 `.start-search`。
class _StartSearch extends StatefulWidget {
  const _StartSearch({required this.onSubmit});

  final ValueChanged<String> onSubmit;

  @override
  State<_StartSearch> createState() => _StartSearchState();
}

class _StartSearchState extends State<_StartSearch> {
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    // 聚焦/失焦都要刷新一次边框与外发光
    _focus.addListener(_refreshBorder);
  }

  void _refreshBorder() => setState(() {});

  @override
  void dispose() {
    _focus.removeListener(_refreshBorder);
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool focused = _focus.hasFocus;
    final Color hint = isDark ? scheme.onSurfaceVariant : AppColors.text3;
    final Color border = focused
        ? AppColors.brand5
        // 稿子 --border-strong；深色下换主题描边，别用浅色 token 糊成一片
        : (isDark ? scheme.outline : AppColors.borderStrong);

    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: isDark
            ? Theme.of(context).colorScheme.surfaceContainerHighest
            : Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: border, width: 1.5),
        boxShadow: focused
            ? const <BoxShadow>[
                // 稿子 focus-within: 0 0 0 4px rgba(117,121,255,.15)
                BoxShadow(
                  color: Color(0x267579FF),
                  blurRadius: 0,
                  spreadRadius: 4,
                ),
              ]
            : null,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        children: <Widget>[
          // 对应稿子 --text-3（text-1 的 40% 不透明度）
          DesignIcon('common/search', size: 20, color: hint),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              focusNode: _focus,
              textInputAction: TextInputAction.go,
              keyboardType: TextInputType.url,
              autocorrect: false,
              style: const TextStyle(fontSize: 14),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                hintText: '输入网址或搜索词',
                hintStyle: TextStyle(fontSize: 14, color: hint),
              ),
              onSubmitted: widget.onSubmit,
            ),
          ),
        ],
      ),
    );
  }
}

/// 首页的次级入口：设计稿图标 + 文字，对应 `.q-item`。
class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  /// 相对 `assets/icons/` 的路径，不带扩展名（DesignIcon 自己拼路径）。
  final String icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    // 稿子图标色是 brand-6；深色下太暗，换主题主色
    final Color tint = isDark ? scheme.primary : AppColors.brand6;

    // 稿子 .q-item:active { transform:scale(.9) }
    return PressableScale(
      scale: 0.9,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          children: <Widget>[
            DesignIcon(icon, size: 22, color: tint),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: isDark ? scheme.onSurfaceVariant : AppColors.text2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

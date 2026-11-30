import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/pressable.dart';
import '../../resolver/presentation/video_resolver_page.dart';
import '../providers/tab_manager.dart';
import 'bookmark_page.dart';
import 'design_icon.dart';
import 'history_page.dart';

/// 自写起始页。不发网络请求，输入后由 TabManager 转给当前页签导航。
///
/// 视觉对照 design/mobile/browser.html 的 `.start` 区块：渐变 Logo +
/// 胶囊搜索框 + 三个快捷入口 + 引擎提示。顶栏在 browser_header.dart。
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final SearchEngine engine = ref.watch(tabManagerProvider).searchEngine;

    return ColoredBox(
      color: scheme.surface,
      child: Center(
        child: SingleChildScrollView(
          // 视觉重心校正：纯几何居中会被顶栏压得偏下，底部多留 40px
          // 让主体上移一点（与设计稿 browser.html 的 .start 同步调整）。
          padding: const EdgeInsets.fromLTRB(36, 0, 36, 40),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const _Logo(),
              const SizedBox(height: 16),
              Text(
                AppConstants.appName,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 1,
                  color: scheme.onSurface,
                ),
              ),
              const SizedBox(height: 24),
              _StartSearch(
                onSubmit: (String value) =>
                    ref.read(tabManagerProvider).navigate(value),
              ),
              const SizedBox(height: 24),
              // 三个快捷入口贴着搜索框：输入框是这一屏的主操作，
              // 历史 / 收藏 / 解析是它的三个补充动作。
              //
              // 三个小按钮在 320dp 宽的机器上也放得下（每个约 60px），不用 Wrap。
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  _QuickAction(
                    icon: 'history',
                    label: '历史记录',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (BuildContext context) => const HistoryPage(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 26),
                  _QuickAction(
                    icon: 'star',
                    label: '收藏夹',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (BuildContext context) => const BookmarkPage(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 26),
                  _QuickAction(
                    icon: 'film',
                    label: '视频解析',
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (BuildContext context) =>
                            const VideoResolverPage(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                '当前搜索引擎：${engine.label} · 可在上方工具栏切换',
                style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 渐变 Logo：72×72 圆角方块 + 白色雷达图标，对应稿子 `.logo`。
class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 72,
      height: 72,
      decoration: const BoxDecoration(
        // 稿子的品牌渐变：自下而上 accent → brand
        gradient: LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: <Color>[AppColors.accent5, AppColors.brand5],
        ),
        borderRadius: BorderRadius.all(Radius.circular(24)),
        // 稿子 --shadow-brand: 0 6px 18px rgba(132,101,255,.38)
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Color(0x618465FF),
            offset: Offset(0, 6),
            blurRadius: 18,
          ),
        ],
      ),
      child: Center(child: DesignIcon('radar', size: 36, color: Colors.white)),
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
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool focused = _focus.hasFocus;
    final Color border = focused
        ? AppColors.brand5
        // 稿子 --border-strong；深色下换主题描边，别用浅色 token 糊成一片
        : (isDark
              ? Theme.of(context).colorScheme.outline
              : AppColors.borderStrong);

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
          DesignIcon(
            'search',
            size: 20,
            color: isDark
                ? Theme.of(context).colorScheme.onSurfaceVariant
                : AppColors.text3,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              focusNode: _focus,
              textInputAction: TextInputAction.go,
              keyboardType: TextInputType.url,
              autocorrect: false,
              style: const TextStyle(fontSize: 14),
              decoration: const InputDecoration(
                isDense: true,
                border: InputBorder.none,
                hintText: '输入网址或搜索词',
                hintStyle: TextStyle(fontSize: 14, color: AppColors.text3),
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

  /// `assets/icons/` 下的文件名，不带扩展名（DesignIcon 自己拼路径）。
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

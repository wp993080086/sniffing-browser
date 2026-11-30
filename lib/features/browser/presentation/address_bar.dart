import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/pressable.dart';
import '../providers/tab_manager.dart';
import 'design_icon.dart';

/// 顶栏第一层：后退 / 前进 / 地址胶囊 / 收藏 / 刷新（加载中变停止）。
///
/// 视觉 1:1 对照 design/mobile/browser.html 的 `.toolbar` 第一行。
/// 搜索引擎和功能入口在第二层（`browser_header.dart`），
/// 这里只留导航与输入，地址栏才能拿到足够宽度。
class AddressBar extends ConsumerStatefulWidget {
  const AddressBar({super.key, required this.onSubmit});

  final ValueChanged<String> onSubmit;

  @override
  ConsumerState<AddressBar> createState() => _AddressBarState();
}

class _AddressBarState extends ConsumerState<AddressBar> {
  late final TextEditingController _textController;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(
      text: ref.read(tabManagerProvider).currentUrl,
    );
    _focusNode = FocusNode();
    // 胶囊的聚焦态（白底 + 品牌描边 + 光环）要跟着焦点刷新
    _focusNode.addListener(_refreshPill);
  }

  void _refreshPill() => setState(() {});

  @override
  void dispose() {
    _focusNode.removeListener(_refreshPill);
    _focusNode.dispose();
    _textController.dispose();
    super.dispose();
  }

  void _submit(String value) {
    _focusNode.unfocus();
    widget.onSubmit(value);
  }

  @override
  Widget build(BuildContext context) {
    final TabManager browser = ref.watch(tabManagerProvider);
    final bool bookmarked = ref
        .watch(bookmarkProvider)
        .contains(browser.currentUrl);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    // 稿子 token；深色下退回主题 scheme
    final Color idle = isDark ? scheme.onSurfaceVariant : AppColors.text2;
    final Color brand = isDark ? scheme.primary : AppColors.brand6;

    // 页面跳转后同步地址栏，但用户正在输入时不打断。
    ref.listen<TabManager>(tabManagerProvider, (
      TabManager? previous,
      TabManager next,
    ) {
      if (!_focusNode.hasFocus && _textController.text != next.currentUrl) {
        _textController.text = next.currentUrl;
      }
    });

    // 稿子 .tb-row：按钮间距 4px
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
      child: Row(
        spacing: 4,
        children: <Widget>[
          _NavButton(
            icon: 'chevron-left',
            tooltip: '后退',
            color: idle,
            onPressed: browser.canGoBack ? () => browser.goBack() : null,
          ),
          _NavButton(
            icon: 'chevron-right',
            tooltip: '前进',
            color: idle,
            onPressed: browser.canGoForward ? () => browser.goForward() : null,
          ),
          Expanded(
            child: _UrlPill(
              controller: _textController,
              focusNode: _focusNode,
              focused: _focusNode.hasFocus,
              isDark: isDark,
              secure: _secure(browser.currentUrl),
              onSubmit: _submit,
            ),
          ),
          _NavButton(
            icon: bookmarked ? 'star-fill' : 'star',
            tooltip: bookmarked ? '取消收藏' : '收藏当前页',
            color: bookmarked ? brand : idle,
            onPressed: browser.currentUrl.isEmpty ? null : () => _toggleStar(),
          ),
          _NavButton(
            icon: browser.isLoading ? 'close' : 'refresh',
            tooltip: browser.isLoading ? '停止' : '刷新',
            color: idle,
            onPressed: browser.isLoading
                ? () => browser.stopLoading()
                : () => browser.reload(),
          ),
        ],
      ),
    );
  }

  /// 收藏 / 取消收藏当前页。标题取页面标题，为空时列表会退回域名。
  void _toggleStar() {
    final TabManager browser = ref.read(tabManagerProvider);
    final bool added = ref
        .read(bookmarkProvider)
        .toggle(url: browser.currentUrl, title: browser.title);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(added ? '已加入收藏' : '已取消收藏'),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  /// 只在 https 上给锁图标。自写首页（空串）用地球。
  bool _secure(String url) => url.startsWith('https://');
}

/// 地址胶囊，对应稿子 `.url-pill`：40px 高、全圆角、fill-2 底；
/// 聚焦换白底 + brand-4 描边 + 3px 光环。
class _UrlPill extends StatelessWidget {
  const _UrlPill({
    required this.controller,
    required this.focusNode,
    required this.focused,
    required this.isDark,
    required this.secure,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool focused;
  final bool isDark;
  final bool secure;
  final ValueChanged<String> onSubmit;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color hint = isDark ? scheme.onSurfaceVariant : AppColors.text3;

    return Container(
      height: 40,
      decoration: BoxDecoration(
        color: isDark
            // 深色没有「换白底」这一说，聚焦只换描边
            ? scheme.surfaceContainerHighest
            : (focused ? Colors.white : AppColors.fill2),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: focused
              ? AppColors.brand4
              : (isDark ? scheme.outline : Colors.transparent),
        ),
        boxShadow: focused
            ? const <BoxShadow>[
                // 稿子 :focus-within: 0 0 0 3px rgba(117,121,255,.14)
                BoxShadow(color: Color(0x247579FF), spreadRadius: 3),
              ]
            : null,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Row(
        children: <Widget>[
          DesignIcon(secure ? 'lock' : 'globe', size: 16, color: hint),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller,
              focusNode: focusNode,
              textInputAction: TextInputAction.go,
              keyboardType: TextInputType.url,
              autocorrect: false,
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                isDense: true,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 9),
                hintText: '输入网址或搜索词',
                hintStyle: TextStyle(fontSize: 13, color: hint),
              ),
              onSubmitted: onSubmit,
            ),
          ),
        ],
      ),
    );
  }
}

/// 第一层的导航按钮，对应稿子 `.tb-btn`：36×36、圆角 12、图标 20。
class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.icon,
    required this.tooltip,
    required this.color,
    this.onPressed,
  });

  final String icon;
  final String tooltip;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    // 稿子 .tb-btn:active { transform:scale(.88); background:var(--fill-2) }
    return Tooltip(
      message: tooltip,
      child: PressableScale(
        scale: 0.88,
        pressedColor: isDark ? scheme.surfaceContainerHighest : AppColors.fill2,
        borderRadius: BorderRadius.circular(12),
        // 导航按钮不抢焦点，但也不能让地址栏继续占着焦点（键盘糊在网页上）。
        onTap: onPressed == null
            ? null
            : () {
                FocusManager.instance.primaryFocus?.unfocus();
                onPressed!();
              },
        child: SizedBox(
          width: 36,
          height: 36,
          child: Center(
            child: DesignIcon(
              icon,
              size: 20,
              color: onPressed == null ? color.withValues(alpha: 0.4) : color,
            ),
          ),
        ),
      ),
    );
  }
}

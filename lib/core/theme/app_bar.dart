import 'package:flutter/material.dart';

import '../../features/browser/presentation/design_icon.dart';
import 'app_theme.dart';
import 'pressable.dart';

/// 稿子 `.appbar`：白底二级页顶栏，1px 底边分隔，标题 18/600 左对齐，
/// 返回钮为 38×38 的 icon-btn（chevron-left，按下 scale .9 + fill-2 底）。
///
/// 全站二级页统一用它，替代 Material 默认 AppBar 的返回箭头样式。
class AppAppBar extends StatelessWidget implements PreferredSizeWidget {
  const AppAppBar({
    super.key,
    this.titleText,
    this.title,
    this.actions,
    this.leading,
    this.showBack = true,
  }) : assert(titleText == null || title == null, 'titleText 与 title 只能二选一');

  /// 纯文本标题，按稿子样式渲染（18px / 600 / text-1）。
  final String? titleText;

  /// 自定义标题（如文件名预览页要截断的长文本），样式由调用方控制。
  final Widget? title;
  final List<Widget>? actions;

  /// 覆盖默认返回钮（如下载库的多选退出态）。
  final Widget? leading;

  /// 无路由可退（如首页）时不显示返回钮。
  final bool showBack;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 1);

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool canPop = ModalRoute.of(context)?.canPop ?? false;

    return AppBar(
      automaticallyImplyLeading: false,
      leading:
          leading ??
          (showBack && canPop
              ? Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: _AppBackButton(
                    color: isDark ? scheme.onSurfaceVariant : AppColors.text2,
                    pressedColor: isDark
                        ? scheme.surfaceContainerHighest
                        : AppColors.fill2,
                  ),
                )
              : null),
      titleSpacing: 8,
      title: titleText != null
          ? Text(
              titleText!,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: isDark ? scheme.onSurface : AppColors.text1,
              ),
            )
          : title,
      actions: actions,
      backgroundColor: isDark ? scheme.surface : Colors.white,
      foregroundColor: isDark ? scheme.onSurface : AppColors.text1,
      elevation: 0,
      scrolledUnderElevation: 0,
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(
          height: 1,
          color: isDark ? scheme.outlineVariant : AppColors.border,
        ),
      ),
    );
  }
}

/// 稿子 `.icon-btn`：38×38 圆角 12，按下 scale(.9) + fill-2 底，无水波纹。
class _AppBackButton extends StatelessWidget {
  const _AppBackButton({required this.color, required this.pressedColor});

  final Color color;
  final Color pressedColor;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      scale: 0.9,
      onTap: () => Navigator.of(context).maybePop(),
      pressedColor: pressedColor,
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 38,
        height: 38,
        child: Center(
          child: DesignIcon('common/chevron-left', size: 20, color: color),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import 'app_theme.dart';

/// 稿子任务卡壳（download-tasks.html `.dl-card`）：白底、圆角 16、1px 描边、
/// 浅色带 shadow-1，深色用 surfaceContainerHighest。
///
/// 传 [badge] 时渲染贴右上角的徽章（top:0 / right:0，不伸出卡片），顶部
/// padding 自动留出 18px 徽章位；不传则为标准 16px 内边距。
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.badge,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final Widget? badge;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Widget body = Container(
      padding: badge == null
          ? padding
          // 顶部 18：给贴右上角的徽章留位，不压首行内容。
          : const EdgeInsets.fromLTRB(16, 18, 16, 16),
      decoration: BoxDecoration(
        color: isDark ? scheme.surfaceContainerHighest : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? scheme.outlineVariant : AppColors.border,
        ),
        boxShadow: isDark
            ? null
            : const <BoxShadow>[
                // 稿子 --shadow-1: 0 1px 4px rgba(31,35,58,.06)
                BoxShadow(
                  color: Color(0x0F1F233A),
                  offset: Offset(0, 1),
                  blurRadius: 4,
                ),
              ],
      ),
      child: child,
    );
    if (badge == null) return body;
    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        body,
        Positioned(top: 0, right: 0, child: badge!),
      ],
    );
  }
}

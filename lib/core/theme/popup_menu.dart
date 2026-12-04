import 'package:flutter/material.dart';

import '../../features/browser/presentation/design_icon.dart';
import 'app_theme.dart';

/// 稿子 `.engine-menu` 的弹出菜单壳：白底描边、圆角 12、阴影 8。
///
/// 浅色白底 + border，深色 surfaceContainerHighest + outline。菜单项用
/// [appMenuItem] 构造，全站菜单字号（13px）与行高（38px）保持一致。
class AppMenuButton<T> extends StatelessWidget {
  const AppMenuButton({
    super.key,
    required this.itemBuilder,
    required this.onSelected,
    this.tooltip,
    this.child,
    this.icon,
    this.constraints,
    this.position = PopupMenuPosition.under,
  });

  final List<PopupMenuEntry<T>> Function(BuildContext context) itemBuilder;
  final ValueChanged<T> onSelected;
  final String? tooltip;

  /// 二选一：child = 整个按钮外观；icon = 只换触发图标（不传用默认三点）。
  final Widget? child;
  final Widget? icon;
  final BoxConstraints? constraints;
  final PopupMenuPosition position;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return PopupMenuButton<T>(
      tooltip: tooltip,
      padding: EdgeInsets.zero,
      position: position,
      elevation: 8,
      color: isDark ? scheme.surfaceContainerHighest : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: isDark ? scheme.outline : AppColors.border),
      ),
      constraints: constraints,
      itemBuilder: itemBuilder,
      onSelected: onSelected,
      icon: child == null ? icon : null,
      child: child,
    );
  }
}

/// 稿子 `.engine-item`：13px 字、38px 行高、8px 圆角。
///
/// [selected] 非 null 时渲染选中态：brand-1 底 + 品牌色加粗字 + 右侧勾。
PopupMenuEntry<T> appMenuItem<T>(T value, String label, {bool? selected}) {
  return PopupMenuItem<T>(
    value: value,
    height: 38,
    child: Builder(
      builder: (BuildContext context) {
        final bool isDark = Theme.of(context).brightness == Brightness.dark;
        final ColorScheme scheme = Theme.of(context).colorScheme;
        final Color brand = isDark ? scheme.primary : AppColors.brand6;
        final bool isSelected = selected == true;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: isSelected
                ? (isDark ? scheme.primaryContainer : AppColors.brand1)
                : null,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                    color: isSelected
                        ? brand
                        : (isDark ? scheme.onSurface : AppColors.text1),
                  ),
                ),
              ),
              if (isSelected) DesignIcon('common/check', size: 15, color: brand),
            ],
          ),
        );
      },
    ),
  );
}

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../browser/presentation/design_icon.dart';

/// 列表为空时的占位。历史和收藏共用，免得两页各写一份还写出不同间距。
///
/// 稿子 `.empty`：52 大图标（brand-4）+ 标题 15/600 + 描述 12 text-3。
class EmptyHint extends StatelessWidget {
  const EmptyHint({
    super.key,
    required this.iconName,
    required this.title,
    required this.hint,
  });

  /// 相对 `assets/icons/` 的路径，不带扩展名。
  final String iconName;
  final String title;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          DesignIcon(
            iconName,
            size: 52,
            color: isDark ? scheme.primary : AppColors.brand4,
          ),
          const SizedBox(height: 16),
          Text(
            title,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: isDark ? scheme.onSurface : AppColors.text1,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            hint,
            style: TextStyle(
              fontSize: 12,
              height: 1.7,
              color: isDark ? scheme.onSurfaceVariant : AppColors.text3,
            ),
          ),
        ],
      ),
    );
  }
}

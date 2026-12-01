import 'package:flutter/material.dart';

import '../../features/browser/presentation/design_icon.dart';
import 'app_theme.dart';

/// 稿子 `.empty`：52px 大图标 + 标题 + 说明（说明可为空）。
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.desc,
  });

  /// DesignIcon 图标名。
  final String icon;
  final String title;
  final String? desc;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final String desc = this.desc ?? '';
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            DesignIcon(
              icon,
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
            if (desc.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                desc,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.7,
                  color: isDark ? scheme.onSurfaceVariant : AppColors.text3,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

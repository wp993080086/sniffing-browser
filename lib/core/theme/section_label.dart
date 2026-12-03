import 'package:flutter/material.dart';

import 'app_theme.dart';

/// 稿子 `.sec-label`：12px 品牌色分组小标题。
///
/// [darkColor] 只在暗色主题下生效（如登录态管理页跟随主题 primary 色），
/// 不传则暗色下沿用品牌色。
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.darkColor});

  final String text;

  /// 暗色下的小标题颜色；不传用 brand6。
  final Color? darkColor;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final bool isDark = theme.brightness == Brightness.dark;
    // brand6 是深紫，深色底上对比度不够；不传 darkColor 时用主题 primary。
    final Color color = isDark
        ? (darkColor ?? theme.colorScheme.primary)
        : AppColors.brand6;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 4, 2, 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
          color: color,
        ),
      ),
    );
  }
}

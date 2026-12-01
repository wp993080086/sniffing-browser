import 'package:flutter/material.dart';

import 'app_theme.dart';

/// 稿子 `.group`：白底圆角卡，行与行之间分隔线。
class GroupCard extends StatelessWidget {
  const GroupCard({super.key, required this.rows});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark
            ? Theme.of(context).colorScheme.surfaceContainerHighest
            : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? Theme.of(context).colorScheme.outlineVariant
              : AppColors.border,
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
      child: Column(
        children: <Widget>[
          for (final (int i, Widget row) in rows.indexed) ...<Widget>[
            if (i > 0) const Divider(height: 1),
            row,
          ],
        ],
      ),
    );
  }
}

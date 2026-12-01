import 'package:flutter/material.dart';

import 'app_theme.dart';

/// 稿子 `.drawer`：fill-1 底（暗色 surfaceContainerLow）、顶部圆角 22 的
/// 底部面板外壳。
///
/// 高度策略（80% 屏高、自适应内容等）由各调用点在 [builder] 里自己包，
/// 外壳只收敛装饰。
Future<T?> showDrawerSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = true,
  bool useSafeArea = true,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    useSafeArea: useSafeArea,
    backgroundColor: Colors.transparent,
    builder: (BuildContext sheetContext) => Container(
      decoration: BoxDecoration(
        color: Theme.of(sheetContext).brightness == Brightness.dark
            ? Theme.of(sheetContext).colorScheme.surfaceContainerLow
            : AppColors.fill1,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: builder(sheetContext),
    ),
  );
}

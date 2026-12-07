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

/// 宽屏桌面端的侧边面板：贴右缘、全高，从右侧滑入。
///
/// 与 [showDrawerSheet] 是一对 —— 窄屏用底部抽屉，宽屏用侧边抽屉。
/// 宽度固定 [width]，不随窗口拉宽而拉伸，内容密度和手机端一致。
/// 底色、圆角与底部抽屉保持同一套 token，只把圆角方向换成左侧。
Future<T?> showSideSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  double width = 420,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (
      BuildContext context,
      Animation<double> animation,
      Animation<double> secondaryAnimation,
    ) {
      final bool isDark = Theme.of(context).brightness == Brightness.dark;
      return Align(
        alignment: Alignment.centerRight,
        child: SizedBox(
          width: width,
          child: Material(
            color: isDark
                ? Theme.of(context).colorScheme.surfaceContainerLow
                : AppColors.fill1,
            clipBehavior: Clip.antiAlias,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.horizontal(
                left: Radius.circular(22),
              ),
            ),
            child: builder(context),
          ),
        ),
      );
    },
    transitionBuilder: (
      BuildContext context,
      Animation<double> animation,
      Animation<double> secondaryAnimation,
      Widget child,
    ) {
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(1, 0),
          end: Offset.zero,
        ).animate(
          CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
        ),
        child: child,
      );
    },
  );
}

import 'package:flutter/material.dart';
import 'package:toastification/toastification.dart';

/// 全局 Navigator key。原生接管返回键后，Dart 侧要主动 pop 二级页，
/// 没有 BuildContext 可用，只能靠它拿到 NavigatorState。
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

/// 中间靠上：Align 居中后，底部多留 2 倍状态栏高度，视觉上正好上移 1 倍。
/// 键盘弹起时插件还会把 viewInsets 加进 margin，提示不会被键盘盖住。
EdgeInsets _toastMarginBuilder(
  BuildContext context,
  AlignmentGeometry alignment,
) {
  final double statusBar = MediaQuery.viewPaddingOf(context).top;
  return EdgeInsets.fromLTRB(24, 0, 24, statusBar * 2);
}

/// 全局 toast 配置。所有提示统一走这里，位置/宽度/动画只改一处。
final ToastificationConfig appToastConfig = ToastificationConfig(
  alignment: Alignment.center,
  itemWidth: 360,
  marginBuilder: _toastMarginBuilder,
  animationDuration: const Duration(milliseconds: 180),
  maxToastLimit: 1,
  blockBackgroundInteraction: false,
);

/// 包在 MaterialApp 外，让没有 BuildContext 的地方（原生返回通道）也能弹 toast。
class AppToastHost extends StatelessWidget {
  const AppToastHost({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ToastificationWrapper(config: appToastConfig, child: child);
  }
}

/// 统一的轻提示：同一时间只保留一条，新提示顶掉旧提示。
///
/// 取代原来的底部 SnackBar 和手写 Overlay toast。[actionLabel] / [onAction]
/// 同时给出时，toast 里会带一个文字按钮；点按钮会先关掉 toast 再执行回调。
void showAppToast(
  String message, {
  Duration duration = const Duration(seconds: 2),
  String? actionLabel,
  VoidCallback? onAction,
}) {
  dismissAppToast();
  toastification.showCustom(
    autoCloseDuration: duration,
    builder: (BuildContext context, ToastificationItem item) {
      return _AppToastCard(
        message: message,
        actionLabel: actionLabel,
        onAction: onAction,
      );
    },
  );
}

/// 立即关闭当前 toast。切后台、切换页签时调用，避免残留。
void dismissAppToast() {
  toastification.dismissAll(delayForAnimation: false);
}

class _AppToastCard extends StatelessWidget {
  const _AppToastCard({required this.message, this.actionLabel, this.onAction});

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool hasAction = actionLabel != null && onAction != null;

    return Center(
      child: Material(
        color: Colors.transparent,
        child: Container(
          key: const Key('appToast'),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: scheme.inverseSurface.withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(10),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.18),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: hasAction ? 236 : 320),
                child: Text(
                  message,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: scheme.onInverseSurface,
                  ),
                ),
              ),
              if (hasAction)
                Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: TextButton(
                    onPressed: () {
                      dismissAppToast();
                      onAction!();
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: scheme.onInverseSurface,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      textStyle: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    child: Text(actionLabel!),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

/// 全局 SnackBar key。挂在 MaterialApp 上，退出确认这类系统级提示不用
/// 依赖当前 BuildContext 去猜 ScaffoldMessenger。
final GlobalKey<ScaffoldMessengerState> appScaffoldMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

/// 统一的页面级提示：先 hideCurrentSnackBar 再 show，避免连续提示排队。
///
/// [duration] 默认 2 秒；带 [action]（按钮）的提示传 4 秒等。
/// 第一参数取 ScaffoldMessengerState 而不是 context：跨 await 的调用点
/// 提前把 messenger 抓在手里即可，不怕 context 失效。
void showAppSnackBar(
  ScaffoldMessengerState messenger,
  String message, {
  Duration duration = const Duration(seconds: 2),
  SnackBarAction? action,
}) {
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        // Flutter 3.44 起 persist 默认值是 action != null：带按钮的提示永远
        // 不自己消失，只能点一下。这里显式关掉，与原有调用点行为一致。
        persist: false,
        duration: duration,
        content: Text(message),
        action: action,
      ),
    );
}

> 记录路径：.agents/logs/changes/20261221/longpress-native-text.md

# 长按菜单修复：轻点误弹 / 重复触发 / 文本回归原生

- 日期：2026-12-21
- 任务：修复长按菜单在轻点后误弹与重复触发；文本长按交还系统原生选择复制。
- 改动（`lib/features/browser/presentation/webview_host.dart`）：
  - 页面补丁：`resolveTarget` 去掉文本分支，纯文本返回 null，不再 `preventDefault`；`fire` 只传 `(kind, url)`。
  - `touchend` 取消长按定时器（原先定时器只进不出，每次轻点 500ms 后都会弹菜单）。
  - `touchcancel` 不取消（华为长按约 280ms 先发 touchcancel）；去掉 touchmove 位移判定，改监听 `scroll` 取消，避免华为坐标跳变误伤长按。
  - `lpFired` 让定时器与 contextmenu 同一次手势只触发一次。
  - Dart：移除文本菜单分支、`_showSelectTextDialog`、`_lastMenuAt/_lastMenuUrl` 去重；改为 `_menuOpen` 保证同时只弹一层；`sb_link_menu` 只收两个参数。
  - `InAppWebView` 增加 `EagerGestureRecognizer`（import `flutter/foundation.dart`、`flutter/gestures.dart`）：页面外层 GestureDetector 会抢长按，原生选字需 WebView 稳赢手势竞争。
  - 移除 `confirm_dialog.dart` 的未用 import。
- 验证：`flutter analyze` 零问题；`flutter test` 372 项全过；真机（CDP dispatchTouchEvent）轻点图片/正文无弹窗、长按图片弹一次菜单、滑动取消长按、关闭后不残留；adb 真实点击链接跳转正常；release 106.7MB 已装机。
- 待办：用户真人手指确认文本长按系统选择菜单。

> 记录路径：.agents/logs/reviews/20261221/longpress-native-text.md

# 长按菜单回归审查

- 日期：2026-12-21
- 范围：`lib/features/browser/presentation/webview_host.dart` 长按相关改动。
- 结论：
  - 文本不再拦截，`disableContextMenu: false` 保留，原生 ActionMode 走插件 `startActionMode` 的 super 分支。
  - `EagerGestureRecognizer` 让 WebView 在 Flutter 手势竞争中胜出，避免外层 GestureDetector 吞长按；网页内点击仍由页面脚本回报收键盘。
  - 轻点误弹的根因（touchend 不取消定时器）已消除；滑动用 scroll 事件取消，不依赖华为不可信的 touchmove 坐标。
  - `_menuOpen` 与 JS `lpFired` 双层防重；无文本菜单残留代码。
  - 遗留：文本原生长按选择无法用 adb/CDP 合成触摸验证，需真人手指确认。

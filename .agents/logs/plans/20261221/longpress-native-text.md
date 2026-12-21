> 记录路径：.agents/logs/plans/20261221/longpress-native-text.md

# 长按修复：轻点误弹、重复触发、文本回归原生选择

- 日期：2026-12-21
- 任务：修复长按菜单在轻点后误弹与重复触发；文本长按交还系统原生选择复制。
- 方案：
  1. 文本不再进自定义菜单：`resolveTarget` 只识别图片 / 视频卡片 / 链接，纯文本返回 null 不拦截；删除「复制全文 / 选择复制」抽屉项与可选中文本弹窗。
  2. 轻点误弹：长按定时器在 `touchend` 取消（华为长按会先发 `touchcancel`，所以 `touchcancel` 不取消）。
  3. 滑动误弹：用 `scroll` 事件取消长按，不用 touchmove 位移（华为坐标跳变不可信）。
  4. 重复触发：JS 用 `lpFired` 保证一次手势只触发一次（定时器与 contextmenu 互斥）；Dart 用 `_menuOpen` 防止菜单叠加。
  5. 给 `InAppWebView` 加 `EagerGestureRecognizer`：外层页面有 GestureDetector（收键盘），不加会让 WebView 在手势竞争里拿不到原生长按。
- 验证：analyze 零问题；372 项测试全过；真机用 CDP 触摸验证轻点不弹、长按图片弹一次、滑动不弹、关闭后不残留。

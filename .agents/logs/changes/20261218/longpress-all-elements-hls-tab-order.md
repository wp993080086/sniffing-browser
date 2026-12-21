> 记录路径：.agents/logs/changes/20261218/longpress-all-elements-hls-tab-order.md

# 长按兼容多元素 + HLS tab 顺序调整

- 日期：2026-12-18
- 任务：真机反馈上一轮长按菜单无反应，改为兼容标题/图片/视频；捕获窗口 HLS tab 移到「全部」之后
- 内容：
  - `resource_panel.dart`：tab 顺序由 全部/图片/视频/音频/HLS 改为 全部/HLS/图片/视频/音频。
  - `webview_host.dart`：
    - 根因：上一轮注入的 JS `contextmenu` 在 Android 真机被 WebView 原生长按菜单抢先、事件常不派发，形同虚设。
    - `disableContextMenu: !PlatformInfo.isWindowsDesktop`：关掉移动端原生菜单，桌面保留右键。
    - 页面补丁：移除旧 `contextmenu` 单 `<a>` 拦截，改为 `<a>/<img>/<video>/<source>` 统一向上遍历取资源直链（`currentSrc` 优先）；移动端用 touchstart/touchmove/touchend 计时 500ms 判定长按（位移 > 12px 视为滚动取消），桌面保留 contextmenu 右键。
    - 长按后 `window.__sbLongPressAt` 标记，click 拦截吞掉补发的 click，避免误开链接。
    - 新增 `sb_link_menu` JS handler + `_showLinkMenu`：底部抽屉三项（新标签打开 / 后台新标签 / 复制链接，复制的是资源直链）。
    - Dart 侧 `_lastMenuAt`/`_lastMenuUrl` 去重，600ms 内同一链接只弹一次，防右键与 touch 双报到。
    - import 补 `flutter/services.dart`（Clipboard）、`drawer_sheet.dart`（抽屉）。
  - 相关 import 与字段均为本次改动引入，无存量代码删除。
- 结果：`flutter analyze` 零问题；`resource_tile/media_preview/tab_manager` 23 项测试全过；待真机 adb 复测长按与 HLS tab 顺序。

## 补充：真机调试后的二次修复（同日）

- 任务：用户真机反馈长按仍无任何效果，插 USB 后由 agent 直接连真机（华为 ADA-AL00）排查。
- 真机定位（探针 + 应用日志）：
  - 注入脚本本身正常（`window.__sbTabPatch` 存在），`contextmenu`/touch 的 capture 探针能看到 target 是 `<a>`。
  - 真正根因：注入脚本的 touch 监听用的是**冒泡阶段**（默认），华为 WebView 长按会插入系统选择覆盖层，拦掉冒泡、且 `e.target` 变成系统 DIV（不在链接 DOM 树里），`resolveUrl` 拿不到 URL → 500ms 定时器不启动。
  - 上一版判断的「contextmenu 被原生菜单抢先」不全面；移动端原生菜单是被关掉了，但 touch 监听阶段错了。
- 修复（webview_host.dart）：
  - touchstart/touchmove/touchend/touchcancel 四个监听全部改 `capture: true`。
  - touchstart 用 `document.elementFromPoint(x, y)` 按手指坐标取最上层真实元素，`resolveUrl(hit) || resolveUrl(e.target)` 兜底。
  - 新增原生长按回调 `onLongPressHitTestResult`（Android `View.setOnLongClickListener`，不受网页覆盖层影响）：`extra` 是 http(s) 就走 `_showLinkMenu`，作为链接/图片最可靠入口；视频无对应命中类型，交给 JS 长按。
- 验证：
  - 直接 `callHandler('sb_link_menu', url)` 成功弹出抽屉 → Dart 侧 handler/抽屉/三动作链路正常。
  - 合成 touchstart（带正确 clientX/clientY）确定性验证：标题链接、图片、视频三种都弹出菜单且显示正确资源直链。
  - adb 的 `input swipe` / `motionevent` 在该 WebView 时序错乱（DOWN 不派发、UP 才派发、坐标偏移），无法可靠模拟真人长按，属 adb 局限。
  - `flutter analyze` 零问题；23 项测试全过。
- 收尾：已停临时服务器、移除 adb 端口转发、清理临时截图与测试页。
- 待办：**真人手指长按**最终确认（agent 无法用 adb 复现真人手势）。

## 补充2：真人长按实测后的定向修复（同日）

- 任务：用户真人长按仍无效——澎湃新闻正文文字复制不了、A站主页长按视频无菜单。连真机加全量日志后定位。
- 真机日志证据（决定性）：
  - 澎湃正文：`TS target=P hit=P url=(空)`——纯文字无 URL，JS 长按不响应；而 `disableContextMenu:true` 把系统「复制/全选」菜单也关了 → 完全无反馈（我引入的回归）。
  - A站：`TS target=P/LI/DIV url=(空)`（标题/卡片非链接，取不到地址）；按封面图 `target=IMG url=<直链>` 拿到了，但 5ms 后 `CANCEL move`——位移阈值 12px 太小，长按手指微动即取消。
  - 全程无原生回调日志：华为 WebView 的 `WebViewDragEnhancement` 吞了 View 级 `setOnLongClickListener`，`onLongPressHitTestResult` 在华为机不可靠。
  - adb `swipe`/`motionevent` 把 down/up 压缩到 1ms 内，与真人手指时序完全不同，之前基于 adb 的"合成事件验证通过"是误导。
- 修复（webview_host.dart）：
  - `disableContextMenu: false`：恢复系统原生长按菜单，纯文字长按可「复制/全选」；取不到 URL 的元素长按走系统菜单兜底（用户拍板：优先文字可复制、无地址元素系统菜单兜底）。
  - 长按判定简化为「按住时长」：touchstart 起 500ms 未 touchend 即长按；不再按位移判断（华为 touchmove 坐标跳变不可信）；touchend/touchcancel 清定时器。
  - `resolveUrl` 的 `<a>` 增加 `data-href`/`data-url` 兜底，兼容无 href 的卡片链接。
  - click 抑制从「600ms 时间窗口」改为标志位 `__sbLongPressFired`（touchstart 重置、fire 置位），覆盖「按住很久才松手」时补发 click 误开链接的问题。
  - 移除全部诊断代码（sb_diag handler、无条件 logInfo、diag 上报）。
  - 保留 `onLongPressHitTestResult` 作其他机型兜底（华为不触发，但去重逻辑覆盖双上报）。
- 验证：analyze 零问题；23 项测试全过；release APK 构建成功并装机。清理了临时服务器/端口转发/截图/测试页。
- 待办：用户真人手指在澎湃文字、A站视频上最终确认。

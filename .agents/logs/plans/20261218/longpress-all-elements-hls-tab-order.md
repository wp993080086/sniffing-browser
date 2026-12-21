> 记录路径：.agents/logs/plans/20261218/longpress-all-elements-hls-tab-order.md

# 长按兼容多元素 + HLS tab 顺序调整

- 日期：2026-12-18
- 任务：真机反馈长按菜单无反应需兼容标题/图片/视频；捕获窗口把 HLS tab 移到「全部」之后、图片之前
- 内容：
  - 调研：flutter_inappwebview 6.1.5；真机长按走 Android WebView 原生 ActionMode，上一轮注入的 JS `contextmenu` 被系统菜单抢先，所以没反应。原生回调 `onLongPressHitTestResult`（基于 setOnLongClickListener）可拿到 `InAppWebViewHitTestResult.type` + `extra`，`extra` 即链接/图片 URL。类型仅含 UNKNOWN / PHONE / GEO / EMAIL / IMAGE / SRC_ANCHOR / SRC_IMAGE_ANCHOR / EDIT_TEXT，无 VIDEO。
  - 步骤 1：resource_panel.dart 的 tab 顺序改为 全部 → HLS → 图片 → 视频 → 音频。
  - 步骤 2：长按由 JS `contextmenu` 改为原生 `onLongPressHitTestResult` 驱动，覆盖链接（标题链接）与图片；视频/纯文字的 URL 来源待用户确认。
  - 验证：flutter analyze + 相关测试；真机 adb 复测长按。
- 决策：用户确认「真机本来就没有菜单」，故不保留系统菜单；链接来源复制资源直链。
- 结果：步骤 1、2 均完成；flutter analyze 零问题、23 项测试全过；release APK 构建成功（106.7MB），待真机复测。

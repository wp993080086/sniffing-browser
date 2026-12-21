> 记录路径：.agents/logs/changes/20261218/longpress-context-menus.md

# 长按三场景菜单（文本 / 图片 / 视频卡片）

- 日期：2026-12-18
- 任务：修复长按文本/图片/视频卡片的菜单缺失与文案不符
- 内容（`lib/features/browser/presentation/webview_host.dart`）：
  - `_pagePatch` 的 `resolveTarget` 改为按命中元素返回 `{kind, url, text}`：
    - `cardTarget` 识别卡片（class 含 card/feed/video/thumb/play 或 `li[resource-id]`）；A 站 feed 卡片用 `resource-id` 拼 `https://m.acfun.cn/v/?ac=<id>`；容器内有 video 或视频页链接则归 video，其余链接归 link。
    - 图片（`currentSrc/src/data-src`）、视频/`source`、普通 `<a>`、块级文本依次兜底。
  - `sb_link_menu` 通道扩展为 `(kind, url, text)` 三参。
  - `_showLinkMenu` 按 kind 出菜单：
    - 文本：复制全文（写剪贴板）/ 选择复制（`SelectableText` 弹窗，绕开被插件 `setOnLongClickListener` 吞掉的系统选择）。
    - 图片：在新窗口打开图片 / 保存图片（`_sniffer.capture(mimeType: 'image/*')` 补入列后走 `enqueueDownload`）。
    - 视频：在新窗口打开视频 / 在后台打开视频（`openInNewTab` / `openInBackground`）。
    - 链接：保留原有三项。
  - 移除 `onLongPressHitTestResult`（华为机不触发，且非必要）及 `sb_diag` 等临时诊断日志。
  - 新增 import：`confirm_dialog.dart`、`media_item.dart`、`download_action.dart`。
- 结果：
  - `dart format`、`flutter analyze` 零问题；`flutter test` 372 项全过。
  - debug 真机验证：文本菜单（复制全文/选择复制弹窗）、图片菜单（保存图片 toast「已加入下载队列：300.jpg」）、A 站卡片命中 kind=video 且 URL 正确。
  - release APK 构建成功（106.7MB）并已装机。

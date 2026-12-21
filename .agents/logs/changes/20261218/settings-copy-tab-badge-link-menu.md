> 记录路径：.agents/logs/changes/20261218/settings-copy-tab-badge-link-menu.md

# 设置文案 + 页签角标 + 长按链接菜单

- 日期：2026-12-18
- 任务：改「下载完成后」文案、页签按钮显示窗口数角标、长按网页链接弹操作菜单

## 改动文件与原因

- `lib/features/settings/data/app_settings.dart`：AfterDownload.toMp4 / toMp3 的 label 改为
  「智能识别转为 MP4 / MP3」。文案不再承诺「所有资源都转」，与实际过滤行为一致。
  未动 TranscodeKind.label（那是转码页对具体任务的标签，语义不同）。
- `lib/features/browser/presentation/browser_header.dart`：`_TabsButton` 给 `_BarButton`
  传 `count: tabCount`。角标复用现有统一样式（右上角，与下载按钮一致）；tabCount
  不含常驻起始页，正是用户看到的窗口数。
- `lib/features/browser/presentation/webview_host.dart`：
  - `_pagePatch` 新增 `contextmenu` 监听，命中 `<a>` 的 http(s) 链接时 preventDefault
    并走 `sb_link_menu` 通道；非链接长按留系统默认菜单。
  - 注册 `sb_link_menu` JS handler，转调 `_showLinkMenu`。
  - 新增 `_showLinkMenu`：底部抽屉给三个动作——新标签页打开 / 后台新标签页打开 /
    复制链接，分别调用 `openInNewTab` / `openInBackground` / `Clipboard.setData`。
  - import `flutter/services.dart`（Clipboard）与 `drawer_sheet.dart`。

## 结果

- `flutter analyze`：No issues found（零问题）。
- `flutter test test/download_finish_action_test.dart test/tab_manager_test.dart`：23 项全过。
- `dart format --output=none`：webview_host.dart / app_settings.dart 已格式化；
  browser_header.dart 另有存量格式问题（第 43-49 行 AnnotatedRegion 缩进），与本次改动无关，已还原不碰。
- 未做真机 adb 复测（本轮为 UI/交互改动，留待构建 release 后真机验证长按弹菜单与角标）。
- 未提交（按规范禁止主动 commit）。

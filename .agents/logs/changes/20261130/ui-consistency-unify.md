# UI 风格统一：弹窗 / 菜单 / 提示

- 日期：2026-11-30
- 任务：按 UI 一致性分析结论，统一确认弹窗、底部面板、菜单弹出位置与提示时长
- 内容：
  - 新增 `core/theme/confirm_dialog.dart`：`showConfirmDialog()`（稿子 `.dlg-mask` 遮罩色 `dlgMaskColor`，取消 TextButton + 确认 FilledButton）
  - 7 处确认弹窗替换为统一组件：history / bookmark / library / site_rules / storage / login_state；settings 的轨道选择弹窗遮罩改用 `dlgMaskColor`；去掉 storage 独家的 `alignment: (0, -0.1)` 上移和 library 手动覆盖的字号
  - `download_action.dart` `_TrackSheet` 套上与 tab_switcher / resource_panel 一致的稿子 `.drawer` 外壳（透明底 + fill-1 + 圆角 22 + grabber）
  - transcode_page / library_page / download_tile 的 PopupMenuButton 补 `PopupMenuPosition.under`
  - SnackBar 时长统一 2s（webview_host / download_tile 带 action 的 4s 保留）
- 结果：`flutter analyze` 无问题；`flutter test` 311 通过 9 跳过

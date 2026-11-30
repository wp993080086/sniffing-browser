# UI 一致性分析

- 日期：2026-11-30
- 任务：审查全站页面布局、组件、弹窗及弹窗位置的实现是否统一风格
- 内容：
  - 已统一：AppAppBar（二级页顶栏）、AppColors/buildAppTheme（色板）、PressableScale（按压反馈）、DesignIcon（图标）、Scaffold 页面骨架
  - 不一致 1：确认弹窗 7 处全部手写 AlertDialog——遮罩色仅 settings_page 按稿 .dlg-mask；按钮 TextButton vs FilledButton 分裂；library_page 手动覆盖字号；storage_page 独家用 alignment 上移弹窗
  - 不一致 2：底部面板 3 处——tab_switcher / resource_panel 按稿 .drawer（fill-1 + 圆角 22 + grabber + 80% 高），download_action _TrackSheet 用 Material 默认样式
  - 不一致 3：PopupMenuButton 弹出位置——browser_header / diagnostics 用 PopupMenuPosition.under，transcode / library / download_tile 用默认 over
  - 不一致 4：SnackBar 时长 1/2/3/4s 各页自定，少数调用未先 hideCurrentSnackBar
- 结果：仅分析未改码；修复建议已反馈用户，待确认后再动

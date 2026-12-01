> 记录路径：.agents/logs/changes/20261201/refactor-ui-common-widgets.md

# 抽取 5 个公共 UI 组件（纯重构，不改观感）

- 日期：2026-12-01
- 任务：把全站重复的 SnackBar/分组标题/分组卡/空态/抽屉外壳抽成 lib/core/theme/ 公共组件
- 内容：
  - 新建 app_snack.dart（showAppSnackBar，第一参 ScaffoldMessengerState，统一 persist:false）、section_label.dart（SectionLabel，darkColor 参数兼容 login_state 暗色 primary）、group_card.dart（GroupCard，rows List<Widget>）、empty_state.dart（EmptyState，icon/title/desc）、drawer_sheet.dart（showDrawerSheet，外壳装饰收敛）
  - SnackBar 替换 18/19 处；webview_host 复杂提示（Row+关闭键）保留原样
  - SectionLabel 替换 settings/storage/login_state 共 8 处并删 3 个私有类
  - GroupCard 替换 settings 4 处 + storage 1 处并删 2 个私有类；library._Group 是分组列表非卡片，不合并
  - EmptyState 替换 transcode 4 处 + resource_panel 1 处并删 2 个私有类；library._Empty（无水平 padding、desc 无行高）与 download._Empty（Material 图标 40 单行文案）差异大，保守不合并
  - showDrawerSheet 替换 resource_panel/tab_switcher/download_action 3 处
- 结果：flutter analyze 零 issue；flutter test 311 通过 0 失败（dash_mpd_test 本次通过）；未 commit

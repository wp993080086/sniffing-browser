> 记录路径：.agents/logs/changes/20261204/ui-badge-engine-splash.md

# 搜索引擎显示条件、HLS 主清单角标、启动页图标修复

- 日期：2026-12-04
- 任务：三项 UI 调整
- 内容：
  - `lib/features/browser/presentation/browser_header.dart`：`_ToolbarRow` 增加 `showEngine` 参数，由 `browser.isHomeActive` 决定；搜索引擎切换只在起始页显示，网页页签隐藏，其余按钮靠 `Spacer` 保持右对齐。
  - `lib/features/sniffer/presentation/resource_tile.dart`：HLS 疑似主清单由类型文字行末尾的 `· 主清单` 改为 `AppCard.badge` 右上角角标；新增 `_MasterBadge`，样式对齐下载任务卡 `_StatusBadge`，深色用 `surfaceContainerHighest` 底 + `darkInfo` 字。
  - `android/app/src/main/res/drawable-nodpi/ic_splash_system_logo.png`（新增）：从 1024 源图缩放到 154px 再居中放进 192px 透明画布，logo 占画布 60%（原 75%），四角落在系统 splash 圆形/圆角遮罩安全区内；洗边后暗色半透明像素为 0。
  - `android/app/src/main/res/values/styles.xml`、`values-night/styles.xml`：`windowSplashScreenAnimatedIcon` 改指向新图；`ic_splash_logo.png` 保留给 `launch_background.xml`，Flutter 开屏阶段的位置对齐不变。
- 结果：`flutter test test/resource_tile_test.dart` 5/5 通过；`flutter analyze` 零 issue；`dart format` 无变化；`flutter build apk --release` 成功（106.4MB，新增资源编译无误）。
- 待办：真机复测三项效果。

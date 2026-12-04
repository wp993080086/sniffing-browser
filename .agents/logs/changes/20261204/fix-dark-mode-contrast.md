> 记录路径：.agents/logs/changes/20261204/fix-dark-mode-contrast.md

# 修复夜间模式三处配色问题

- 日期：2026-12-04
- 任务：修复夜间模式底部白条、进度条轨道融色、页签选中态融色
- 内容：
  - `android/app/src/main/res/values/styles.xml`、`values-night/styles.xml`：LaunchTheme / NormalTheme 补 `android:navigationBarColor`，跟随窗口底色，消除部分 ROM 的白色导航栏。
  - `lib/features/browser/presentation/browser_header.dart`：`AnnotatedRegion` 补 `systemNavigationBarColor: scheme.surface`，Flutter 侧同步导航栏配色。
  - `lib/features/downloader/presentation/download_tile.dart`：深色进度条轨道由 `surfaceContainerHighest` 改为 `onSurface.withValues(alpha: 0.12)`，与卡片底色拉开。
  - `lib/features/transcoder/presentation/transcode_page.dart`：环形进度轨道同样处理。
  - `lib/features/browser/presentation/tab_switcher.dart`：深色选中页签卡片底色由 `primaryContainer` 改为 `surface`，与未选中卡片明度拉开，靠亮紫描边 / 图标 / 光环突出选中态。
- 结果：`dart format` 已跑；`tab_switcher.dart` 原文件存在存量缩进不一致，格式化会触发全文件重排，按「精准改动」原则回退该格式噪音，只保留一行颜色改动。`flutter analyze` 零 issue。待用户真机复测夜间模式三处效果。

> 记录路径：.agents/logs/changes/20261130/theme-and-icons.md

# 主题色定义与 SVG 图标落库

- 日期：2026-11-30
- 任务：按设计稿（design/mobile/base.css、design/standard.html）定义 Flutter 主题色，并把设计稿 sprite 里的 SVG 图标落为资产。
- 内容：
  - 新增 `lib/core/theme/app_theme.dart`：`AppColors` 一一映射 base.css 的品牌/功能/中性色变量；`buildAppTheme` 浅色用 token 拼装 ColorScheme（primary=brand-5 #7579FF、secondary=accent-5 #B224EF），深色沿用品牌色播种（稿子未定义深色规范）。
  - `lib/app/app.dart` 删除旧的 seedColor 0xFF2F6FED 主题，改接 `buildAppTheme`。
  - 用一次性脚本从 standard.html 的 `<symbol>` sprite 提取 50 个 Lucide 风格图标到 `assets/icons/*.svg`（24 viewBox / stroke 1.8，保留 currentColor 以便运行时着色）。
  - `pubspec.yaml` 注册 `assets/icons/`。
- 结果：`flutter analyze` 零 issue；图标文件已就位，尚未在 UI 中使用（后续接 flutter_svg 时再接入）。

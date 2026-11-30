> 记录路径：.agents/logs/changes/20261130/log-menu-style-export-icon-splash.md

# 日志页菜单样式统一 + 导出图标语义修正 + 开屏页

- 日期：2026-11-30
- 任务：1) 运行日志筛选/更多菜单改首页引擎菜单同款 2) 导出图标 upload→download
  3) 开屏启动页（logo，替代白屏）
- 内容：
  - diagnostics_page.dart：新增 _MenuIconButton<T>（白底 12 圆角 + 1px 边、
    elevation 8、项高 38、选中项 brand-1 底 + 右侧勾，与 _EngineButton 菜单一致），
    筛选与更多菜单接入；导出按钮图标 'upload' 改 'download'（存到本机语义）。
  - main.dart：main() 里初始化前先 runApp(_SplashApp)（品牌渐变圆角底 76×76 +
    radar 白图标 + 应用名，深浅色自适应），初始化完成后再 runApp 主界面，
    消除点击后的白屏；_FatalApp 原样保留。
  - 稿子无开屏设计，logo 为渐变底 + radar 占位（项目无独立 logo 资源）。
- 结果：dart format 通过；flutter analyze 零 issue；flutter test 全量通过（退出码 0）。

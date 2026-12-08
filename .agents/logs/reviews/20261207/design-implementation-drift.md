> 记录路径：.agents/logs/reviews/20261207/design-implementation-drift.md

# 设计稿与 v1.1.0 实现偏差检查

- 日期：2026-12-07
- 任务：对照 `design/*.html` 与 `lib/` 当前实现，列出设计稿落后或语义冲突之处，不改代码。

## 内容

- 首页（`design/browser.html` vs `home_page.dart`）：
  - 设计稿顶栏第二行有引擎切换下拉（百度 / Bing）与「当前搜索引擎：百度 · 可在上方工具栏切换」文案；实现已把引擎移到设置页，顶栏第二行只剩盾牌 / 页签 / 下载 / 设置。
  - 设计稿快捷入口 3 个（历史 / 收藏 / 视频解析）；实现 4 个，新增「常用网址」。
  - 实现底部有免责声明，设计稿没有。
  - 设计稿盾牌标注「隐私保护（已开启）」；实现语义是脚本跳转隔离，tooltip 也完全不同。
- 设置页（`design/settings.html` vs `settings_page.dart`）：设计稿只有网络 / 下载 / 存储 / 代理 / 排查五组；实现新增「浏览器 → 搜索引擎」「下载 → 过滤小资源」「关于」卡片（仓库 / 版本 / 作者）。问号 Tooltip 两边都有，不算偏差。
- 嗅探面板（`design/sniff.html` vs `resource_panel.dart`）：设计稿选中 chip 带对勾图标，实现按需求已去掉对勾。
- 桌面端（`design/index.html` vs `desktop_window.dart` / `resource_panel.dart`）：导航页仍写「桌面端设计稿 · 待产出」；实现已有宽屏右侧抽屉、关窗确认、系统托盘、深色模式适配，设计稿无对应页面。
- 截图（`design/screenshot/*.jpg`）：15 张全部为 2026-11-26，早于 v1.1.0 改动；「首页和左上角引擎切换.jpg」等文件名与内容已过时。
- 深色模式：`design/standard.html` 只有浅色 token 与「深色文本」色板，没有深色页面稿；实现已有完整深色主题。

## 结果

- 结论：设计稿停留在 v1.0.0 前后，v1.1.0 的常用网址、引擎迁移、关于卡片、阈值、去对勾、桌面端与深色模式均未同步；README 仍声称「界面 1:1 还原自设计稿」。
- 待办：等用户确认是否同步设计稿（新增常用网址页 / 桌面端页、删引擎下拉与对勾、补设置新条目与深色态、重截 15 张图、修正 README 表述）。本次只做检查，未改代码与设计稿。

## 后续：用户选①同步设计稿（18:50）

- 已同步：`design/browser.html`（删引擎下拉与 engine-note、快捷入口加常用网址、补免责声明、盾牌改跳转隔离）；`design/sniff.html`（去 chip 对勾、末项改 HLS 流）；`design/settings.html`（两个状态都补搜索引擎 / 过滤小资源 / 关于卡片）；新增 `design/common-sites.html`、`design/desktop.html`、`design/dark.html`；`design/index.html` 导航补入口并去掉“待产出”；`design/base.css` 加 `[data-theme="dark"]` 语义变量；`design/standard.html` 补深色色板。`README.md` 改为“v1.1.0 界面以 design/ 为准”，并标注截图为 v1.0.0 历史留档。
- 验证：Edge headless 渲染 browser / common-sites / desktop / settings / dark / sniff / index 均正常；settings 页需 `--virtual-time-budget=2000` 等 rise 动画完成再看。desktop.html 侧栏打开时 FAB 的 z-index 已调低，避免浮在侧栏上。
- 未完成：15 张截图仍是 2026-11-26 真实截屏，环境无 adb 设备、无浏览器自动化库，不能直接真机重截；已向用户确认截图处理方式。

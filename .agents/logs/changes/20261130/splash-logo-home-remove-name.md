# 开屏居中 logo + 首页移除应用名

- 日期：2026-11-30
- 任务：开屏改为简洁的居中 logo 启动页；首页删「嗅探浏览器」文字并调整布局；设计稿同步
- 内容：
  - 新增 `core/theme/brand_logo.dart`：BrandLogo 从 home_page 私有 _Logo 提取，起始页与开屏共用
  - `main.dart`：开屏从「渲染真实首页」改回自绘——全屏居中 BrandLogo（与 Android 12+ 系统 splash 的居中 launcher 图标衔接），背景浅白 / 深 #131318 与原生 colors.xml 逐位一致；不再渲染 BrowserHeader/HomePage/SniffFab
  - `home_page.dart`：删「嗅探浏览器」Text 与 AppConstants 导入，logo→搜索框间距 16+24 合并为 24（对应原 h1 的 margin-bottom）
  - `design/mobile/browser.html`：删 `.start h1` 样式与 `<h1>` 标签，`.logo` margin-bottom 16→24
- 结果：flutter analyze 无问题；全量 test 首跑 1 例失败（download_queue_network 403 重试，时序抖动，与本次改动无关），单独重跑通过

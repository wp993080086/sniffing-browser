# 开屏首帧白屏修复（logo 异步加载）

- 日期：2026-11-30
- 任务：修复 Android 真机上「开屏还是白屏」
- 内容：
  - 根因：BrandLogo 内的雷达图标走 flutter_svg（SvgPicture.asset），asset 从磁盘异步加载解析；Flutter 第一帧时 SVG 未就绪，logo 空白 → 首帧纯白，而系统 splash 恰在 Flutter 首帧后退出，白屏暴露给用户（debug 模式引擎慢，白屏被放大）
  - 修复 1：`brand_logo.dart` 雷达图标改为 CustomPainter 自绘矢量（按稿子 #i-radar 精确复刻：双层 3/4 圆弧 + 中心圆点，stroke 1.8 圆角线帽），无 asset IO，首帧即完整；首页与开屏共用，外观不变
  - 修复 2：`drawable-v21` 与 `drawable-night` 的 launch_background 加居中 ic_launcher bitmap，Android 12- 的窗口阶段也有 logo（12+ 由系统 splash 显示 launcher 图标）
- 结果：flutter analyze 无问题；gradlew processDebugResources 通过；全量 test 中 dash_mpd 一例临时目录清理竞态失败（与改动无关），单独重跑通过

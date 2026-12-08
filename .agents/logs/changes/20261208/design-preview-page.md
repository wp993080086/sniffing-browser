> 记录路径：.agents/logs/changes/20261208/design-preview-page.md

# 设计稿总览页 preview.html

- 日期：2026-12-08
- 任务：design/ 加 preview.html，一排 4 个缩放总览全部移动端稿件，不含深色稿
- 内容：
  1. 新建 design/preview.html：iframe 实时渲染 390×844 原稿，transform scale(.55)（CSS 变量 --s 可调），4 列 grid 响应式降为 3/2 列，每格下方名称链接进原稿；14 页（排除 dark.html 与 standard.html），iframe loading="lazy"，pointer-events:none 防误触
  2. index.html：hero 下加「总览」分区 + i-grid 图标符号（中途误重复添加一次，已清理为 1 个）
  3. 顺带修复上轮遗漏：index.html 仍有 desktop.html 断链磁贴（「桌面端」分区），连同废弃的 i-desktop symbol 一并删除
- 结果：index/preview 全部 href/src 逐一 Test-Path 通过；i-grid 符号唯一；i-desktop 无引用

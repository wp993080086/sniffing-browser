> 记录路径：.agents/logs/changes/20261130/tabs-drawer-design.md

# 页签抽屉按设计稿复刻

- 日期：2026-11-30
- 任务：按 design/mobile/tabs.html 1:1 复刻多页签抽屉，高度取页面总高度的 80%。
- 内容：
  - `tab_switcher.dart` 重写：fill-1 底 + 圆角 22 + 自绘 grabber；头部「页签 + 计数 + 新建」（plus 图标 16 + 13px brand-6）；两栏等高卡片网格（间距 12）：圆角 16、1.5px 描边、白底、激活态 brand-1 底 + brand-5 描边 + 3px 光环；卡片 = 域名 10px + 名称 13px w600 单行 + 底部 56px 渐变预览块（film 图标）；起始页固定卡片居中显示 home 图标 + 「主页」，无关闭键；关闭键 32×32 圆形 close 图标。
  - 删除旧的瀑布流逻辑（两行标题 + TextPainter 测高）：稿子卡片统一高度，不再需要。
  - 卡片高度 160（内容 136 + 字体行高余量），文本样式显式 height 1.4 防溢出。
  - 测试同步：起始页卡片断言改「主页」（稿子文案）。
- 结果：flutter analyze 零 issue；flutter test 全部通过（+311 ~9）。

> 记录路径：.agents/logs/reviews/20261221/tab-menu-favicon-polish.md

# 操作面板样式 / 页签全部关闭 / 页签卡片图标 review

- 日期：2026-12-21
- 任务：自查本轮三处 UI 改动的边界与一致性。
- 结论：
  - 操作面板：头部外层 Column 需 `crossAxisAlignment.stretch`，否则标题/地址收缩居中（真机截图发现，已修）。
  - 全部关闭：`closeAllTabs` 只删非 pinned 页签，`activateTab(homeTabId)` 重新绑定进度并通知；空列表直接返回；页签抽屉在 tabCount=0 时隐藏入口。
  - 站点图标：仅接受 http/https 地址，JS 无声明时退回 `/favicon.ico`；页面加载失败或图标请求失败均由 `errorBuilder` 回退 `media/film`；跨站换页清旧图标，同站保留。
  - 卡片高度：标题固定两行高度随 textScaler 缩放，色块用 Expanded 吸收字体放大，不溢出。
- 结果：无遗留问题；待用户真机确认视频卡片长按面板（构造视频卡片页未单独验证，逻辑与图片/链接共用同一面板与图标映射）。

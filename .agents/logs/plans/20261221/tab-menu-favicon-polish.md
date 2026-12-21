> 记录路径：.agents/logs/plans/20261221/tab-menu-favicon-polish.md

# 操作面板样式 / 页签全部关闭 / 页签卡片图标

- 日期：2026-12-21
- 任务：重做长按操作面板样式；页签抽屉「新建」改「全部关闭」；页签卡片标题占两行、色块缩小并显示站点图标。
- 方案：
  1. 操作面板沿用稿子抽屉外壳，内容改为 `.group` 白卡 + `.row`：36×36 彩色图标块 + 14px 标题，头部标题 + 地址，grabber 与页签/资源面板统一。
  2. TabManager 增加 `closeAllTabs()`，页签抽屉头部去掉新建按钮，改为按 `tabCount > 0` 显示的「全部关闭」，点击后关全部网页页签并收起抽屉回起始页。
  3. 卡片标题固定两行高度（随字号缩放），卡片高从 160 收到 148，色块随之缩小；BrowserController 记录 `faviconUrl`，WebView 加载完成后从 `link[rel*=icon]`（无则 `/favicon.ico`）读取并写入，卡片图标优先 `Image.network`，失败/加载中回退 `media/film` 22px。
- 验证：analyze 零问题；单测 + 真机截图核对图片/链接面板、页签卡片图标与全部关闭。

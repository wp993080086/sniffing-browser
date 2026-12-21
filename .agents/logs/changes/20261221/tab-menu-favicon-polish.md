> 记录路径：.agents/logs/changes/20261221/tab-menu-favicon-polish.md

# 操作面板样式 / 页签全部关闭 / 页签卡片图标

- 日期：2026-12-21
- 任务：长按操作面板按设计稿重做；页签抽屉「新建」换「全部关闭」；页签卡片标题两行、色块缩小并显示站点图标。
- 内容：
  - `lib/features/browser/presentation/webview_host.dart`：
    - 新增 `_LinkActionSheet` / `_LinkActionRow` / `_LinkAction` / `_ActionTone`，替换原 ListTile 菜单；grabber + 标题/地址头部 + 白卡动作行（36 彩色图标块 + 14px 标题），玻璃/深色走主题 token。
    - 新增 `_faviconProbe` 与 `_refreshFavicon`，`onLoadStop` 时读取站点图标并调用 `TabManager.handleFavicon`。
  - `lib/features/browser/providers/browser_provider.dart`：新增 `faviconUrl`、`setFavicon`，`handleLoadStart` 跨站换页清旧图标。
  - `lib/features/browser/providers/tab_manager.dart`：新增 `closeAllTabs()` 与 `handleFavicon`。
  - `lib/features/browser/presentation/tab_switcher.dart`：新建按钮改为「全部关闭」（无网页页签时隐藏）；卡片高度 160→148，标题固定两行高度，色块缩小；新增 `_TabFavicon`，站点图标与 `media/film` 同 22px 尺寸，加载/失败回退默认图标。
  - 测试：`tab_switcher_test.dart`「新建」用例换「全部关闭」并补空态隐藏用例；`tab_manager_test.dart` 补全部关闭用例；`browser_provider_test.dart` 补站点图标记录/跨站清理用例。
- 结果：`flutter analyze` 零问题；`flutter test` 375 项全过；真机验证图片/链接操作面板、页签卡片（两行标题 + 站点图标）、全部关闭落回起始页；release 106.7MB 已装机。

> 记录路径：.agents/logs/changes/20261202/nav-history-and-flash-snapshot.md

# 修复：SPA 站点前进后退失效 / zoom 转场快照致 WebView 闪现

- 日期：2026-12-02
- 任务：处理用户反馈的两个问题（打开页签后首页按钮仍闪现已打开页面；哔哩哔哩进详情页后顶部返回无效且未高亮）

## #1 首页按钮闪现已打开页面（转场快照层面）

- 根因：Android M3 默认 zoom 转场会对被盖住的路由做 SnapshotWidget 光栅化，WebView 平台视图无法被快照，其原生视图在这一瞬间脱离 Flutter 场景浮在最上层——前两轮修的 Offstage/isCurrent 时序都管不到这一层
- 修复：app_theme.dart `PageTransitionsTheme` 显式用 `ZoomPageTransitionsBuilder(allowSnapshotting: false)`（android/windows），转场期间路由子树按普通方式逐帧绘制；WebView 本身已被 Offstage 停绘，转场中只见起始页

## #2 前进后退无效且未高亮

- 根因：哔哩哔哩是 SPA，点视频走 history.pushState，不触发 onLoadStart/onLoadStop；`_canGoBack` 快照只在这两个回调里刷新，永远是进入站点时的 false → 按钮一直禁用（未高亮、点击无效）
- 修复：WebViewHost 接 `onUpdateVisitedHistory`（pushState 也触发）→ TabManager.handleVisitedHistory → BrowserController.handleVisitedHistory 刷新 canGoBack/canGoForward/currentUrl（有变化才 notify）；地址栏同步顺带修复（SPA 换页地址也会更新）
- goBack()/goForward() 本身直接问原生 canGoBack，按钮恢复可用后行为即正常

## 验证

- flutter analyze 零 issue；flutter test 全量 312 通过（+9 skipped）
- 待真机验证：哔哩哔哩点视频 → 返回高亮且可后退；已开页签时点首页按钮转场不再闪现

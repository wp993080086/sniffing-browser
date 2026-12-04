# 系统返回手势改造（2026-12-04 晚）

## 问题
- 原 `TabManager.handleBack()` 只做 `activeTab.page.goBackIfPossible()`，返回 false 时 `BrowserPage` 调 `SystemNavigator.pop()`。
- 起始页（pinned，无 WebView）按返回直接退出应用；网页页签没有历史时同样直接退出。

## 改动
- `lib/features/browser/providers/tab_manager.dart`
  - `handleBack()` 改为：
    1. 起始页：直接返回 true 拦截，不退出；
    2. 网页页签：`goBackIfPossible()` 成功就返回 true；
    3. 退不动：`closeTab(tab.id, preferPrevious: true)` 关掉当前页签并回到它**前面**那个（前面没有就是常驻起始页），返回 true。
  - `closeTab(String id, {bool preferPrevious = false})` 新增可选参数：系统返回关页签时落回前一个；点关闭按钮仍保持原来的「优先右边，否则左边」行为，互不影响。
- `lib/features/browser/presentation/browser_page.dart`：更新注释说明返回手势新语义。
- `test/tab_manager_test.dart`：原「退不动交给系统」测试改为三条——起始页拦截、多页签关当前回前一个、第一个网页页签关掉回起始页。

## 追加：首页双击退出（2026-12-04 晚）
- 用户确认要「再按一次退出」：`TabManager` 加 `_exitConfirmWindow = 2s` 和 `_lastHomeBack`。
  - `handleBack()` 在起始页第一次返回 true（界面提示），2 秒内第二次返回 false 交还系统退出；网页页签走到时清空计数。
  - `activateTab()` 切页签时清空计数，避免切走再回来沿用旧的一次返回。
- `BrowserPage` 的 `PopScope`：
  - 键盘聚焦时先 `unfocus()`，不算一次退出确认；
  - 记录调用前的 `isHomeActive`，handled 且 wasHome 时用 `showAppSnackBar` 弹「再按一次退出应用」；
  - handled=false 才 `SystemNavigator.pop()`。
- 测试补两条：首页连按两次、切走再回首页重新计数。

## 注意
- `browser_page.dart` 未跑全量 dart format：它会顺手把一处既有换行合并，产生无关 diff。
- 当前环境 `adb devices` 无设备，未能真机验证。

## 验证
- `flutter analyze --no-pub`：No issues found。
- `flutter test test/tab_manager_test.dart`：16/16 通过。
- `flutter build apk --release`：成功（106.4MB）。

## 待办
- 真机验证：首页第一次返回弹提示且不退出、第二次退出；键盘开着时返回先收键盘；B 有历史时返回上一页；B 无历史时关 B 回到 A；只有一个网页页签时关掉回首页；从设置页返回仍正常 pop 回浏览器。

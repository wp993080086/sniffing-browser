# 返回键改造：Android 原生接管（2026-12-07）

## 问题
用户反复反馈两件事：
1. 首页第一次返回提示、第二次退出「没效果」；
2. 首页 / 多页签子页，物理返回和手势返回「都无效」。

## 根因（两个独立 bug）
1. **键盘判定误伤**：原 `BrowserPage._handleSystemBack` 用 `primaryFocus.hasFocus` 判断键盘是否打开。但 `primaryFocus` 平时总是某个 FocusScopeNode 且 `hasFocus=true`，导致**所有返回都被当成「收键盘」吞掉**——这就是「没效果」的直接原因。
2. **PopScope 收不到 / 自锁**：Android 13+ 预测式返回 + `flutter_inappwebview` PlatformView 会抢走返回事件，Flutter 层 PopScope 收不到回调；且首页二次返回调 `SystemNavigator.pop()` 又被自己 `canPop:false` 的 PopScope 拦一次，形成自锁，永远退不出去。

## 方案
Android 原生层接管返回键，通过 MethodChannel 问 Dart 该怎么处理；Dart 回 `true` 才 `finish()`，其余情况一律不退出。桌面端保留 PopScope 兜底，走同一套 Dart 决策。

### Dart 侧（新建 `lib/core/platform/back_navigation.dart`）
- `BackNavigation.register(ref)`：注册 `sniffingbrowser/back_navigation` 通道的 `backPressed` 处理。
- `handleBack(ref)` → `Future<bool>`（true=允许退出），优先级：
  1. **EditableText 聚焦** → unfocus，返回 false（关键修正：不能用 primaryFocus.hasFocus）；
  2. `appNavigatorKey.currentState.canPop()` → pop 二级页，返回 false；
  3. 首页 → 2 秒窗口双击计数，首次弹 SnackBar，二次返回 true；
  4. 网页页签 → `tabs.handleBack()`（网页后退 / 退不动关页签回前一个），返回 false。
- 去掉了 350ms duplicateGuard：原生层已用 `handling` 标志去重，Dart 再设会把用户快速双击误吞。
- `resetConfirm()` 切页签时重置计数（BrowserPage initState 里 `ref.listen` activeId）。

### 基础设施
- `app_snack.dart` 新增全局 `appNavigatorKey`；`MaterialApp` 挂上。
- `browser_page.dart`：删掉自持的双击计数和 `_handleSystemBack`，PopScope 改为调 `BackNavigation.handleBack`，返回 true 时 `SystemNavigator.pop()`。

### Android 侧
- 新建 `BackNavigationHandler.kt`：
  - API 33+ 用 `OnBackInvokedCallback` + `PRIORITY_OVERLAY`（高于 Flutter engine 的 PRIORITY_DEFAULT）拦截；
  - 低版本 override `onBackPressed()` 兜底；
  - 两条路径都 `channel.invokeMethod("backPressed")` 问 Dart，`handling` 标志防重复回调，Dart 回 true 才 `activity.finish()`。
- `MainActivity.kt` 注册通道与回调。
- `AndroidManifest.xml` 的 `<application>` 加 `android:enableOnBackInvokedCallback="true"`。

## 验证
- `flutter analyze`：No issues found。
- `flutter test test/back_navigation_test.dart`：4/4（首次提示+二次退出、重置计数、二级页 pop、键盘优先）。
- 全量 `flutter test`：344 passed / 9 skipped，`dash_mpd_test` 一次偶发失败，单独重跑 7/7 通过（并发资源竞争，与本次无关）。
- `flutter build apk --release`：成功，106.4MB；解包确认 `sniffingbrowser/back_navigation`、`backPressed` 进 dex，Manifest 含 `enableOnBackInvokedCallback`。
- 测试坑：`BackNavigation` 打日志会起 AppLog 400ms flush timer，flutter_test 在 widget dispose 时检查 pending timer；每个测试末尾 `pump(500ms)` 让定时器自然触发。

## 待真机验证
- 首页按一次返回 → 弹「再按一次退出应用」；2 秒内再按 → 退出。
- 网页页签按返回 → 网页后退；退不动 → 关当前页签回前一个。
- 二级页（设置/历史等）按返回 → 退回一层。
- 键盘打开时按返回 → 先收键盘。
- 导出运行日志看 `Back` 标签：`返回键到达原生层` → `Dart 返回 exit=...`。

## 注意
- 改动未提交，APK 已重新打包待真机复测。

## 后续调整（同日 11:33）
- 用户确认首页二次返回不要 `finish()`，改为最小化到后台：`BackNavigationHandler.kt` 里 `activity.finish()` → `activity.moveTaskToBack(true)`，保留页签 / WebView / 下载队列。
- Dart 侧提示文案同步从「再按一次退出应用」改为「再按一次返回桌面」，日志 `exit=` 改为 `leave=`，测试断言同步。
- 桌面端 PopScope 仍用 `SystemNavigator.pop()`，不受影响。
- 重新验证：analyze 零问题；返回测试 4/4；全量 345 passed / 9 skipped；release APK 构建成功（106.4MB）。仍未提交推送，待真机复测。

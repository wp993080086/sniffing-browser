# 返回双击 / 盾牌位置 / 启动图清晰度（2026-12-04 晚）

## 1. 首页双击退出「没生效」的返工
- 用户反馈上一版（双击逻辑放在 `TabManager.handleBack()`）在真机上没生效。
- 改为把双击计数和提示全部放到界面层：
  - `BrowserPage` 从 `ConsumerWidget` 改 `ConsumerStatefulWidget`，`_BrowserPageState` 持有 `_lastHomeBack` 与 `_exitConfirmWindow=2s`。
  - 首页第一次返回：弹 SnackBar「再按一次退出应用」，不退出；2 秒内第二次：`SystemNavigator.pop()`。
  - `TabManager.handleBack()` 恢复为「起始页只返回 true 拦住」，不再知道双击逻辑。
  - 键盘聚焦时先 `unfocus()`，不算一次确认。
  - 加 `logInfo('Back', ...)` 打点：回调、首次提示、二次退出。
  - 加 350ms `_duplicateGuard`：预测式返回手势可能一次手势连来两次回调，这段时间的重复回调不算第二次确认（防止首次就退出）。
- `test/tab_manager_test.dart` 回到「起始页 handleBack 恒为 true」的断言；双击逻辑属于 UI 层，状态层不测。
- 若真机仍首次就退出：让用户导出设置→运行日志，看是否有两条 `首页系统返回回调`，确认是否还有重复回调/其它入口。

## 2. 盾牌挪到左侧
- `browser_header.dart` 的 `_ToolbarRow` 顺序由 `Spacer, 盾牌, 页签, 下载, 设置` 改为 `盾牌, Spacer, 页签, 下载, 设置`。只挪盾牌，其余三个仍在右侧。

## 3. 启动页 logo 模糊
- 根因：`ic_splash_logo.png` / `ic_splash_system_logo.png` 只有 192×192，Android 12+ 系统 splash 按 108dp 放大，高密度屏上被拉伸。
- 用 `design/logo/app_logo.png`（1024×1024，bbox 132..892）重生成两张 512×512 PNG：
  - `ic_splash_logo.png`：内容 395px（占比 0.77，与旧的 148/192 一致，launch_background 的 72dp 视觉尺寸不变）。
  - `ic_splash_system_logo.png`：内容 256px（占比 50%，防圆形遮罩裁角）。
  - 两张都居中、四周透明、LANCZOS 缩放；仍在 `drawable-nodpi`，无需改 styles.xml。
- APK 解包确认含两张 512×512 PNG（bbox 分别为 58..453 与 128..384），新资源已进包。

## 验证
- `flutter analyze --no-pub`：No issues found。
- `flutter test test/tab_manager_test.dart`：15/15 通过。
- `flutter build apk --release`：成功，106.4MB，SHA-256 前 16 位 `a7a0feb080e7461f`。
- `browser_page.dart` 未跑全量 dart format：它会顺手合并一处既有换行，产生无关 diff。
- 真机尚未验证（当前 adb 无设备）。

# 选中态高亮与返回回调诊断（2026-12-04 晚）

## 1. 搜索引擎弹窗「当前已选」没有高亮
- 根因：`_DialogItem` 里 `DesignIcon('check')` 指向 `assets/icons/check.svg`，但图标分目录后实际文件是 `assets/icons/common/check.svg`，导致勾图标渲染为空。
- 修复：改为 `DesignIcon('common/check')`；同时给选中项的文字加品牌色 + w600 字重，高亮更明显（该组件被搜索引擎和下载完成后动作两个弹窗共用，一起生效）。
- 注意：用户手动把关于卡片第一行标签从「仓库地址」改成了「仓库」，本次保留未动。

## 2. 首页双击退出「还是没生效」——加诊断
- 上一版代码确认已进 APK（在 `libapp.so` 里以 UTF-16LE 存有「再按一次退出应用」「首页系统返回回调」）。
- 补强：
  - `PopScope.onPopInvokedWithResult` 入口新增 `logInfo('Back', '系统返回回调 didPop=$didPop home=...')`，确认系统返回是否到达回调、didPop 值。
  - 提示改用全局 `appScaffoldMessengerKey`（`MaterialApp.scaffoldMessengerKey` 挂上），不再用 `ScaffoldMessenger.of(context)`；取不到时打 `logWarn('Back', 'ScaffoldMessenger 未就绪...')`。
  - 保留 350ms 重复回调保护与 2s 双击窗口。
- 待用户真机按一次返回后，从「设置 → 排查 → 运行日志」导出，看 `Back` 标签：
  - 没有任何回调 → 系统返回没到 PopScope，需换拦截方案；
  - 有回调但没提示 → 看是否 `ScaffoldMessenger 未就绪`；
  - 有「首页二次返回，退出应用」 → 计数被前一次触发，看时间戳间距。

## 验证
- `flutter analyze --no-pub`：No issues found。
- `flutter test test/tab_manager_test.dart`：15/15 通过。
- `flutter build apk --release`：成功，106.4MB，SHA-256 前 16 位 `950d58ecb7585dfd`。

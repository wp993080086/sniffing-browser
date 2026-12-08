> 记录路径：.agents/logs/changes/20261208/fix-startup-whitescreen-ref-listen.md

# 启动一直白屏（debug）：BrowserPage 在 initState 里调 ref.listen

- 日期：2026-12-08
- 任务：定位并修复 Android debug 运行启动白屏（一直白进不去）
- 内容：
  - 复现：后台 flutter run -d 26QUT24221014568 --debug，设备上白屏；控制台异常 `ref.listen can only be used within the build method of a ConsumerWidget`（riverpod consumer.dart:600 debugDoingBuild 断言），堆栈指向 _BrowserPageState.initState (browser_page.dart:29)
  - 根因：499b6d7 引入的「切走页签重置双击退出确认」把 ref.listen 写进了 initState。Riverpod 规定 WidgetRef.listen 只能在 build 内调用；release 剥掉 assert 所以安装包一直正常，只有 debug run 暴露
  - 修复：browser_page.dart 删 initState，listen 移到 build 开头（Riverpod 惯用法，订阅随 build 自动管理）
  - 引入提交 499b6d7 feat(back)：原生接管返回并统一全局 toast
- 结果：analyze 零 issue；tab_manager/browser_provider/back_navigation/nav_guard 38 测试通过；修复后 debug 重新运行待设备确认

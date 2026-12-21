> 记录路径：.agents/logs/changes/20261218/fix-longpress-touchcancel.md

# 长按菜单：绕开华为 touchcancel + 修正卡片链接解析

- 日期：2026-12-18
- 任务：修复真机长按三情景——按住不动不弹、挪动/滑动误弹、A 站视频卡片打开成图片

- 内容（`lib/features/browser/presentation/webview_host.dart`）：
  - `_pagePatch` 移动端长按判定重写：touchstart 时启动 500ms 独立定时器，
    touchend/touchcancel 不再能取消它；只有手指位移 >12px 才 cancel。
    彻底不依赖华为会掐断的 touchend/held 时序。
  - `resolveUrl` 处理 IMG/VIDEO/SOURCE 时，遇到无有效 href 的 `<a>` 不再 break，
    继续向外遍历找链接；只有全找不到才退回 currentSrc 图片直链。
  - `flutter analyze` 零问题；release APK 构建成功，已装机、清日志、拉起应用。

- 结果：待真人真机验证（adb 合成事件不走华为 touchcancel 路径，不能代替）。
  验证通过后需清理 sb_diag 诊断通道与相关日志。

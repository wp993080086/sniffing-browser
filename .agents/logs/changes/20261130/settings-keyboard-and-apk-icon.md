# 设置页键盘滚动重做 + APK 图标排查

- 日期：2026-11-30
- 任务：设置页底部 padding 过大且代理输入框被键盘遮挡、「450ms 延迟滚动」难用；排查 APK 显示 Flutter 图标
- 内容：
  - APK 图标排查：res 五个密度的 ic_launcher.png 全部为品牌 logo（逐一读取确认），APK 打包内容无误；release 资源文件名被 aapt2 混淆无法按名比对，但源已验证。用户看到的 Flutter 图标大概率是桌面/文件管理器缓存或未装 adaptive icon 导致的解析问题，建议卸载重装验证
  - settings_page：Scaffold 改 resizeToAvoidBottomInset: false；ListView 底部 padding 从固定 240 改为 40 + viewInsets.bottom（动态补键盘高度）
  - _ProxyCard：去掉「450ms 延迟 + 250ms 滚动」，改为键盘 inset 每帧瞬时对齐（postFrame + ensureVisible duration zero），键盘升到哪卡片露到哪，动画结束即稳定；inset 不再变化时 build 停止，无循环
- 结果：flutter analyze 无问题；APK 已重新打包

# 嗅探抽屉胶囊截断 / 下载提示 / 新页签白屏 / 中文选择菜单

- 日期：2026-12-01
- 任务：修复四项体验问题
- 内容：
  1. 胶囊文字截断：_DrawerChip 文字可用高 14px < 12px 字默认行高 16.8，TextStyle 加 height: 1.0
  2. 下载提示：排查所有下载入口（enqueueDownload / downloadWithChoice / 解析页 / tile 操作）均已有 SnackBar；仅 probe 提示偏短（1s），改 2s
  3. 新页签白屏根因：新页签首地址走程序化 loadUrl（hasGesture=false），被自家导航守卫判为脚本跳转 isolate+CANCEL → 白屏；BrowserController 增加「下一次导航可信」一次性标记，地址栏提交 / 新页签 / 刷新 / 前进后退 / 休眠恢复均先标记，webview_host._handleNavigation 放行
  4. WebView 文字选择菜单英文：engine 把 MaterialApp 解析 locale（默认 en_US）同步给 Android，WebView 菜单跟随；引入 flutter_localizations，MaterialApp 声明 supportedLocales [zh, en]
- 结果：flutter analyze 零 issue；tab_manager/tab_switcher 测试通过；APK 已重新打包待真机验证

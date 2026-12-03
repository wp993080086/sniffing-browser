# 启动页 LOGO 黑角修复

## 问题
两台手机启动页白底 + LOGO，一台正常、一台 LOGO 四角发黑。

## 根因（已实证）
- `drawable-nodpi/ic_splash_logo.png`（192×192，从 `mipmap-xxxhdpi/ic_launcher.png` 复制）四角像素 `(0,0,0,0)` —— alpha 0 但 RGB 纯黑；圆角边缘 40 个半透明像素 RGB 也偏黑（如 `(9,9,20,2)`）。
- 1024 源图 `design/logo/app_logo.png` 的 1451 个半透明像素中 0 个暗色 —— 黑边是缩到 192 时引入的。
- `launch_background.xml` 用 `<bitmap android:gravity="fill">` 拉伸到 72dp；不同 ROM / Skia 对「黑 RGB + 低 alpha」的预乘处理不一致，黑边被渲染成可见黑角。
- Android 12+ 系统 SplashScreen 只设了 background、没设 animatedIcon，会用默认 launcher 图标（adaptive），OEM 可能加深色底。

## 用户确认的方案
「不确定 / 两个都要修」+「不确定系统版本，按通用方案」→ 两处都修，不依赖版本判断。

## 执行计划
1. 洗 PNG：把 `ic_splash_logo.png` 全透明像素的 RGB 设为背景友好值（白），半透明像素的 RGB 用邻近不透明像素颜色填充（边缘去色），alpha 保持。用 Pillow 处理，源图对比验证。
   - 同时处理 `mipmap-*/ic_launcher.png` 与 `drawable-*/ic_launcher_{foreground,background}.png`，避免系统 SplashScreen / 桌面图标走同一张黑边图。
2. Android 12+ SplashScreen 适配：`values/styles.xml` 与 `values-night/styles.xml` 的 LaunchTheme 补 `windowSplashScreenAnimatedIcon=@drawable/ic_splash_logo` 与 `windowSplashScreenIconBackgroundColor`（浅白 / 深 #131318），让系统 splash 用我们洗干净的图而不是默认 adaptive icon。
3. 验证：像素扫描确认无「半透明暗色」；`flutter analyze`；构建 release APK（可选）；写日志。

## 结果
已按通用方案两处都修：16 张图标从 1024 干净源图重生成并洗掉黑边（残留暗像素全部为 0）；两处 LaunchTheme 补 Android 12+ splash 图标与图标底色。`flutter build apk --release` 成功。详见 `.agents/logs/changes/20261203/splash-logo-black-corners.md`。待真机 adb 复测。

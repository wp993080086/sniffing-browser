# 启动页 LOGO 黑角修复（改动记录）

## 根因
- `ic_splash_logo.png`（192px，从 xxxhdpi 的 ic_launcher.png 复制）四角 `(0,0,0,0)` 全透明但 RGB 纯黑，圆角边缘另有 212 个「暗 RGB + 低 alpha」像素；缩放拉伸后部分 ROM / Skia 把这些半透明黑像素合成成可见黑角。
- 从 1024 源图 `design/logo/app_logo.png`（1451 个半透明像素中 0 暗色）缩放生成时引入。
- Android 12+ 系统 SplashScreen 只设了背景色，`windowSplashScreenAnimatedIcon` 缺失 → 回退到默认 adaptive launcher 图标，OEM 可能加深色底，透明圆角露黑。

## 改动
- **重生成 16 张图标**：从 `design/logo/app_logo.png` 用 LANCZOS 按各密度重生成 `drawable-nodpi/ic_splash_logo.png`、5 档 `mipmap-*/ic_launcher.png`、5 档 `drawable-*/ic_launcher_{foreground,background}.png`，并用多源 BFS 把残留暗边像素的 RGB 换成最近有色邻居（alpha 保持）。
  - 生成脚本：`.agents/tmp/regen_launcher_icons.py`（一次性工具，未纳入版本控制）。
  - 原图备份：`.agents/backup/splash-icons-20261203/`（因同名覆盖只留 4 个；git 保留全部原始版本可回滚）。
- **Android 12+ SplashScreen 适配**：`values/styles.xml` 与 `values-night/styles.xml` 的 `LaunchTheme` 补 `windowSplashScreenAnimatedIcon=@drawable/ic_splash_logo` 与 `windowSplashScreenIconBackgroundColor`（浅 = launch_surface_light，深 = launch_surface_dark）。低版本自动忽略。

## 验证
- 像素扫描：16 张图标「半透明暗色像素」全部为 0。
- 视觉抽查：`ic_splash_logo.png` 四角干净、LOGO 正常。
- 主题 XML 解析通过。
- `flutter build apk --release` 成功（106.4MB），资源编译无错。
- 未跑单测：本次仅改原生资源与主题，无 Dart 逻辑变更。

## 未做
- 未提交。按用户习惯需 adb 真机复测：两台手机启动页四角均无黑边、系统 splash 阶段也正常。

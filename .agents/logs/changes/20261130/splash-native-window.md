# 原生启动窗口对齐：白屏与顶部黑条修复

- 日期：2026-11-30
- 任务：修复启动时「白屏半天」与「顶部一节黑色状态栏」
- 内容：
  - 根因在 Flutter 首帧之前的原生窗口：`Theme.Light` 状态栏默认黑色（黑条来源）；深色窗口背景是纯黑，与 Flutter `fromSeed` 深色 surface（#131318）不一致（跳变来源）
  - 新增 `res/values/colors.xml`：launch_surface_light #FFFFFF / launch_surface_dark #FF131318
  - `values/styles.xml` / `values-night/styles.xml`：LaunchTheme 补 `windowSplashScreenBackground`（Android 12+）、`statusBarColor`、`windowLightStatusBar`；NormalTheme 的 windowBackground 从 `?android:colorBackground` 改为 surface 同色
  - `drawable-v21/launch_background.xml` 改显式浅色；新增 `drawable-night/launch_background.xml` 深色变体
  - 深色 surface 值由临时探针测试实测 `ColorScheme.fromSeed(0xFF7579FF, dark).surface` 得出，测后已删
- 结果：`gradlew :app:processDebugResources` 通过（JDK 用 D:\Android Studio\jbr）；真机需回归启动全程观感

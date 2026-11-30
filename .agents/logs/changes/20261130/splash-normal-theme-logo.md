# NormalTheme 窗口背景补 logo（白屏几秒段）

- 日期：2026-11-30
- 任务：修复「白屏几秒 → 有 logo 白屏 → 首页」中间那段无 logo 白屏
- 内容：
  - 用户实测时序定位：Flutter 在 Activity onCreate 时立刻切到 NormalTheme，其 windowBackground 此前是纯色 → 引擎初始化（debug 几秒）显示纯白；Flutter 开屏（logo 自绘）已正常
  - values / values-night 的 NormalTheme windowBackground 改为 @drawable/launch_background（带居中 logo），深色变体由 drawable-night 自动选用
  - launch_background（v21 / night）logo item 定尺寸 72dp，与 Flutter 开屏 BrandLogo 同尺寸同位置
  - 跳变链收敛为：系统 splash（launcher 图标居中）→ NormalTheme（72dp logo 居中）→ Flutter 开屏（72dp logo 居中）→ 首页
- 结果：gradlew processDebugResources 通过；待真机回归

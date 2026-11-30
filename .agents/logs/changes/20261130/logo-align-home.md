# 启动 logo 与首页 logo 位置精准对齐

- 日期：2026-11-30
- 任务：让启动页 logo 与首页 logo 位置一致（用户要求「精准」）
- 内容：
  - Flutter 开屏（main.dart）：恢复渲染首页真实结构（BrowserHeader + HomePage + SniffFab，IgnorePointer + ProviderScope）——logo 与首页共用同一份布局代码，像素级同位；首页以后改布局自动跟随
  - 原生窗口（launch_background v21/night）：logo 从物理中心对齐到首页几何位置——首页 logo 中心 = 屏高/2 + 状态栏高度/2 − 66dp（顶栏 95dp + 内容块约 299dp 居中 + 底部留 40px + logo 半高 36dp 推得）；状态栏按 28dp 估，android:top="-104dp" 负 inset 把 gravity=center 的区域中心上移 52dp；机型状态栏差异 ±4dp 属不可辨级
  - 剩余无法消除的差异：Android 12+ 系统 splash 的图标位置由系统固定在物理中心，不可定制到首页几何
- 结果：flutter analyze 无问题；gradlew processDebugResources 通过；待真机回归

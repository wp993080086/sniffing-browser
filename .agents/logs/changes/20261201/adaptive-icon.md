# 补 Android adaptive icon 解决桌面图标小一圈

- 日期：2026-12-01
- 任务：桌面图标比其他应用小一圈且边缘透明（缺 adaptive icon）
- 内容：
  - 根因：只有 legacy PNG，Android 8.0+ 桌面把它当 adaptive 前景缩进圆形 mask，内容显小、PNG 透明边露出
  - pubspec.yaml flutter_launcher_icons 加 adaptive_icon_background/foreground（同用 app_logo.png，背景兜底前景四角透明区，颜色无缝）
  - 工具生成的 ic_launcher.xml 默认给前景套 16% inset（内容偏小 + 两图层缩放不一致产生渐变错位），手动去掉；该版本无 inset 配置项，重跑图标生成后需重新去掉（pubspec 已注释说明）
- 结果：flutter build apk 通过（105.7MB）；待真机验证桌面图标观感

> 记录路径：.agents/logs/changes/20261204/tune-common-sites-and-splash.md

# 常用网址锚点/标题间距与启动页 logo 缩小

- 日期：2026-12-04
- 任务：
  1. 右侧锚点间距加大但整体不超过一屏；
  2. 分组标题字体/图标加大、上下边距加大；
  3. 启动页 logo 再缩小，避免重复之前的过大/裁角坑。
- 内容：
  - `common_sites_page.dart`：锚点 `Column` 加 `spacing: 6`，单项 `SizedBox` 仍保持 34 高（触摸区不缩水），11 项总高 11×34 + 10×6 = 434dp，仍在常见机型一屏内；图标间距视觉上从 16px 增到 22px。
  - `_GroupHeader`：图标 16→20，字号 13→15，字重 w600→w700，行间距 6→8，padding 从 `left:4` 改为 `symmetric(vertical: 8, horizontal: 4)`。
  - 启动页 logo 三层统一缩小：
    - Android 12+ 系统 splash：`ic_splash_system_logo.png` 从 60% 画布占比改为 50%（192px 画布，logo 96px，四周 48px 透明留白），仍远小于 72dp 遮罩圆，不会再被裁角。
    - 原生启动背景：`ic_splash_logo.png` 72dp 位图保持不动（其可见 logo 约 55dp），只更新三份 `launch_background.xml` 的注释，说明它对齐的是开屏 56dp logo，而非首页 72dp。
    - Flutter 开屏：`BrandLogo` 新增 `size` 参数（默认 72），雷达图案按 `size/2` 等比缩放；`HomePage` 新增 `logoSize` 参数（默认 72）；`main.dart` 开屏调用改为 `HomePage(logoSize: 56)`。首页仍保持 72，不受影响。
- 结果：
  - `flutter analyze` 零 issue；`flutter build apk --release` 成功（106.4MB）；三份 launch_background.xml 均可解析。
  - `home_page.dart` 的 `dart format` 会额外重排一处既有链式调用，按精准改动原则未格式化，避免无关 diff。
- 后续（用户手动调整后）：用户把锚点 `spacing: 6` 和分组标题的图标/字号/字重/行距改动都手动回退了（当前又回到 16px 图标、13px 字、w600、行距 6、padding left 4）。本次只按最新要求把分组标题内边距改为 `EdgeInsets.fromLTRB(4, 20, 4, 16)`，不擅自恢复其它已回退项。
- 最终微调：按用户最新指令，分组标题 padding 定为 `EdgeInsets.fromLTRB(4, 20, 4, 8)`（上 20 / 下 8），并恢复右侧锚点 `Column(spacing: 6)`；分组标题维持用户回退后的 16px 图标、13px 字号、w600、行距 6，不再改动。
- 校验：format 零改动，analyze 零 issue；启动页 logo 仍是 50% 占比、Flutter 开屏仍是 56，未被回退。
- 待办：真机复测右侧锚点间距、分组标题观感、三种启动路径 logo 大小与裁角；确认后提交推送。

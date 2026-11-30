> 记录路径：.agents/logs/changes/20261130/fix-proxy-keyboard-home-unfocus.md

# 代理输入框键盘遮挡二次修复 / 首页跳页先收键盘 / APK 图标配置

- 日期：2026-11-30
- 任务：1) 代理输入框聚焦后键盘仍遮挡，按用户建议加大底部 padding
  2) 首页输入框聚焦时点历史/收藏/解析先 unfocus 再跳页 3) APK 图标换成应用 logo
- 内容：
  - settings_page.dart：ListView 底部 padding 40→240；聚焦滚动延时
    300→450ms（键盘 inset 动画未结束时滚完会被继续升起的键盘顶掉，
    这是上次修复无效的原因）。
  - home_page.dart：新增 openPage 帮助函数，三个快捷入口跳页前 unfocus。
  - APK 图标：原 mipmap 各密度 ic_launcher.png 为 Flutter 默认图标（读图确认）。
    新增 dev 依赖 flutter_launcher_icons ^0.14.4；用一次性测试把开屏同款
    logo（渐变圆角底 + radar）渲染为 design/logo/app_logo.png（1024×1024
    透明底，光栅化需包 tester.runAsync）；dart run flutter_launcher_icons
    替换全部密度图标；临时测试文件已删除。
- 结果：dart format 通过；flutter analyze 零 issue；flutter test +311 ~9 全过；
  已读图确认 mipmap-xxxhdpi/ic_launcher.png 为新 logo。

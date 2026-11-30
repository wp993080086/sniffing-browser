# 代理输入框键盘遮挡 / 气泡黄线 / 首页入口点击区

> 记录路径：.agents/logs/changes/20261130/fix-proxy-focus-help-underline-quickaction-hit.md

- 日期：2026-11-30
- 任务：修复 1) 代理输入框聚焦后键盘遮挡 2) 设置页"？"气泡文字黄色双下划线
  3) 首页历史/收藏/解析入口点击不灵敏
- 内容：
  - settings_page.dart `_ProxyCard`：Focus 加 onFocusChange，等 300ms 键盘
    inset 生效后 Scrollable.ensureVisible(alignment .5) 滚到视口中部。
  - settings_page.dart `_QHelp`：气泡挂在根 Overlay，无 Material 的
    DefaultTextStyle，Text 样式补 decoration: TextDecoration.none 去掉框架
    兜底的黄色双下划线。
  - pressable.dart：GestureDetector 加 behavior: HitTestBehavior.opaque，
    按压区含 Padding 空白（默认 deferToChild 只有非空子级响应）。
- 结果：dart format 无变化；flutter analyze 零 issue；flutter test 全量通过。

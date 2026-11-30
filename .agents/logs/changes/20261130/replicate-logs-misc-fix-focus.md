> 记录路径：.agents/logs/changes/20261130/replicate-logs-misc-fix-focus.md

# 复刻 logs.html / misc.html + 站点规则编辑页失焦修复

- 日期：2026-11-30
- 任务：1) 站点规则编辑页输入框无法失焦修复 2) 按 logs.html 复刻运行日志页
  3) 按 misc.html 复刻历史记录页与收藏夹页
- 内容：
  - site_rules_page.dart `_EditPage`：4 个 TextField 加 onTapOutside unfocus
    （同设置页代理输入框修法）。
  - diagnostics_page.dart 对齐 logs.html：顶栏筛选/导出/更多改为稿子 icon-btn
    （38×38 PressableScale，菜单仍走 PopupMenu，tooltip 由外层提供避免重复）；
    搜索框改稿子 .field 样式（44 高、search 图标、focus 光晕、非空清除钮）；
    通道卡改 .channel-card 样式（条数品牌色、mono 路径、chev-down 展开旋转）；
    日志行改 .log-line 等宽 11px（级别列品牌色/功能色、tag 列 info 用 brand-8、
    正文恒 text-1）。测试选择器 byIcon(filter) 改 byTooltip。
  - empty_hint.dart 改稿子 .empty 样式（52 大图标 brand-4 + 标题 15/600 +
    描述 12），icon 参数改为 DesignIcon 文件名；history/bookmark 两处调用同步。
  - history_page.dart 对齐 misc.html：列表改 .entry 行样式（34×34 globe 图标块、
    13/500 标题、10px 元信息、分隔线缩进 46px、:active scale .985）；
    稿子无删除入口，单条删除改长按；日期小标题改 11px text-3。
  - bookmark_page.dart 对齐 misc.html：行尾 close 按钮改稿子 .e-star 实心星标
    （34×34，按压 scale .85，点击取消收藏）。
- 结果：dart format 通过；flutter analyze 零 issue；flutter test +311 ~9 全过。

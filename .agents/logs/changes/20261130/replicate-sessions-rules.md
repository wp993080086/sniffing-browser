> 记录路径：.agents/logs/changes/20261130/replicate-sessions-rules.md

# 复刻 sessions.html 与 rules.html

- 日期：2026-11-30
- 任务：按 design/mobile/sessions.html、rules.html 复刻登录态管理页与站点规则页
- 内容：
  - login_state_page.dart：整页重排对齐稿子——AppAppBar 顶栏、.info-card 说明卡、
    .sec-label 分组标题、.view-row（44 高搜索输入框含 focus 光晕 + 渐变主按钮），
    「清除全部 Cookie」改为 .btn-outline 描边钮（:active scale .96 + brand-1 底）。
    查看结果列表稿子未画，沿用 token 做白底卡；平台不支持时按钮压暗禁用。
  - site_rules_page.dart：列表态重排对齐稿子——保存改为顶栏 check icon-btn
    （38×38 PressableScale）、intro 说明行、.rule-card 规则卡（mono 域名 +
    匹配说明 + 11px mono 键值对，:active scale .98）、空态居中提示、
    .fab 毛玻璃圆钮（56×56 BackdropFilter + 右 20 下 28 定位）。
    稿子没画删除入口，改为长按卡片弹确认删除；_EditPage 保持不动。
- 结果：dart format 通过；flutter analyze 零 issue；flutter test 全量 +310 ~9，
  唯一失败为 download_store_test 写盘用例（Temp 文件 errno 5 偶发），单跑复过。

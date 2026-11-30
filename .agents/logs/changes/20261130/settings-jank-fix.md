# 设置页键盘跟随掉帧修复

- 日期：2026-11-30
- 任务：修复键盘跟随方案的掉帧
- 内容：
  - 根因：MediaQuery.viewInsetsOf 被用在 SettingsPage.build 的 ListView padding 里，键盘 inset 每帧变化触发整页（几十个设置行）逐帧 rebuild，叠加每帧瞬时滚动导致掉帧
  - 修复：视口压缩交回 Scaffold 默认（resizeToAvoidBottomInset 默认 true，body 的 widget 配置不变时只 layout 不 rebuild）；ListView 底部 padding 固定 40；inset 订阅只保留在 _ProxyCard 的局部 Builder 里（小卡片每帧重建成本可忽略），键盘跟随逻辑不变
- 结果：flutter analyze 无问题；待真机验证流畅度

> 记录路径：.agents/logs/changes/20261202/download-card-transcode-decouple.md

# 修复：下载卡不再显示转换状态 / Offstage 塌陷致首页文字竖排闪现

- 日期：2026-12-02
- 任务：处理用户反馈的两个问题（下载卡片被转换任务改变样式；首页按钮点击闪现竖排「当前搜索引擎…」文字）

## #1 下载卡片与转换解耦

- 用户诉求：下载页就是下载页，转换进度应该在转换页；点「转换为 MP3」后已完成卡片不应变样式
- 修复：download_tile.dart 删除 `_TranscodeStatus` 行与整个组件（进度/结果只在转换页展示）；「转换为 MP3」菜单入口保留
- 附带收益：下载卡片不再 watch 转码队列，转码进度刷新不再重建下载卡片

## #2 Offstage 塌陷 → 首页文字竖排闪现

- 根因（查证 Flutter SDK proxy_box.dart RenderOffstage）：offstage 时 `sizedByParent=true`、尺寸 = constraints.smallest = 0；BrowserPage 的 Stack 里 WebView 栈是唯一非定位子级，隐藏时整个 Stack 塌成 0×0，`Positioned.fill` 的首页被压成零宽，提示文字逐字竖排——二级页打开期间一直如此，转场滑入滑出时暴露出来
- 修复：browser_page.dart 给 Offstage(IndexedStack) 套 `Positioned.fill`，Stack 恒为满尺寸，首页与嗅探按钮布局不受隐藏状态影响

## 验证

- flutter analyze 零 issue；flutter test 全量 312 通过（+9 skipped）

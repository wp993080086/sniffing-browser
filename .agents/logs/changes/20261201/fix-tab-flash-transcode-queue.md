> 记录路径：.agents/logs/changes/20261201/fix-tab-flash-transcode-queue.md

# 修复：转码致下载列表全空 / 首页闪现已打开页面 / 多页签卡片溢出 / 收藏历史卡片化

- 日期：2026-12-01
- 任务：修复用户报告的 4 个问题（其中 #3 为严重 bug，用 adb 拉设备日志与记录文件定位根因）

## #3 下载页/下载库全空（根因修复）

- 证据链：设备 `download_tasks.json` 完好（4 条 completed + 文件在盘）→ 数据未删；日志 18:35:21 MP3 转换完成时列表变空 → 转码队列首次 notifyListeners 触发
- 根因：[providers.dart](../../../app/providers.dart) `downloadQueueProvider` 内 `ref.watch(transcodeQueueProvider)`，Riverpod ChangeNotifierProvider 每次 notify 都会让依赖方重建，下载队列被替换成全新空实例（settings 处早有同类修复注释，transcoder 漏了）
- 修复：`ref.watch` → `ref.read`
- 回归测试：test/providers_wiring_test.dart（红绿验证：watch 失败复现 bug、read 通过）

## #4 首页按钮闪现已打开页面

- 根因：BrowserPage 用 `ModalRoute.isCurrent` 隐藏 WebView，但该标记要等转场第一帧重建才翻 false，push 后第一帧 WebView 仍被绘制
- 修复：TabManager 新增 `routeOverlayPending`（打开点在 push 前置位、pop 后复位）；BrowserPage 隐藏条件加上该标记；home_page 三个入口与 browser_header 的下载/设置入口统一走 `openCoveringPage`

## #1 多页签卡片溢出（1.6px）

- 修复：tab_switcher 预览块 56px 固定高改 `Flexible`，系统字体放大时预览块收缩让位不溢出
- 加固：AppCard 的 minHeight 居中方式由 Align（会按剩余空间裁剪内容，字体放大即溢出）改 IntrinsicHeight（卡片随内容长高）

## #2 收藏夹/历史记录卡片化

- bookmark_page / history_page 条目改任务卡样式：AppCard + FileIcon 44×44 图标块（globe/purple）+ 标题/meta + 36×36 操作钮；列表 padding 6/16、卡距 12，对齐下载页；整卡按压 scale .98；历史页保留按天分组与长按删除，收藏页星标钮取消收藏

## 验证

- flutter analyze 零 issue；flutter test 全量 312 通过（+9 skipped）
- 用户侧数据未损坏：装新版重启后 4 条记录会从 download_tasks.json 恢复

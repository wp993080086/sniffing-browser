# 下载页 / 下载库卡片化 UI 改造

> 记录路径：.agents/logs/changes/20261201/download-card-ui.md

- 日期：2026-12-01
- 任务：下载列表卡片化 UI 改造——下载页任务改为卡片式（图标块 + 名称/进度 + 三点菜单），下载库共享同款图标组件，设计稿补齐「下载页」屏
- 内容：
  1. 设计稿 `design/mobile/downloads.html`：新增「下载页 · 任务卡片」屏（进行中进度条+速度 / 完成缩略图 / 等待网络 / 失败四种状态）；新增 `.dl-card` 等样式与 `.f-thumb` 缩略图占位，卡片 token 取自转换稿 `.job-card`（radius-lg 16 / 1px border / shadow-1 / padding 16 / margin-top 12），图标块复用 `.f-icon`；补 `i-alert` symbol，更新 title / page-title
  2. 新建 `lib/features/downloader/presentation/file_icon.dart`：公开 `FileIcon`（44×44 彩底 + DesignIcon + 可选 `thumbnailPath` 渲染 Image.file 缩略图，errorBuilder 回退类型图标）与 `fileIconStyleFor(MediaType)`（从 library_page 的 `_iconStyleFor` 迁出，参数由 LibraryGroup 改为 MediaType，避免循环依赖，分组口径与 `groupFor` 一致）
  3. `library_page.dart`：删除私有 `_FileIcon` / `_FileIconStyle` / `_iconStyleFor`，改用共享 `FileIcon`；图片任务传 `savedPath` 缩略图；`_LibraryTile` 随之删去不再使用的 `group` 参数；行式布局保持（稿子下载库本身即分隔线式）
  4. `download_tile.dart`：重排为卡片布局（容器 token 同稿子 `.dl-card`），标题字号 13→14 对齐稿子，进度条 3px→6px（稿子 `.bar`）；more 按钮由 Material `Icons.more_vert` 统一为下载库同款 36×36 `DesignIcon('more')` + PressableScale，并补 `tooltip: '更多操作'`
  5. `download_page.dart`：`ListView.separated`（分隔线）改为卡片列表，padding 对齐转换页 `.job-list` 模式（16,6,16,24 + item top:12）
  6. `test/download_tile_test.dart`：菜单按钮定位由 `find.byIcon(Icons.more_vert)` 改为 `find.byTooltip('更多操作')`（适配按钮外观统一）
- 结果：flutter analyze 零 issue（dart format 已过）；flutter test 全量 311 通过 / 9 跳过 / 0 失败（dash_mpd_test 既有竞态抖动本轮未复现）；未 commit

## 追加：下载页稿拆分与 meta 行溢出修复（同日第二轮）

- 内容：
  1. 用户反馈稿子下载中卡片的 meta 行（徽章+大小+速度）溢出 → 更优方案：速度挪到进度条同一行右对齐（稿子 `.dl-bar-row`），meta 行只留徽章+大小
  2. 用户要求下载页稿与下载库分开 → 拆为独立稿 `design/mobile/download-tasks.html`（浅色一屏、四种状态卡、修正后的布局）；`downloads.html` 还原为纯下载库稿（删除 dl-card 系列样式与下载页屏，title/page-title 更新）
  3. Flutter 实现同步稿子：`download_tile.dart` 速度从状态行移到进度条行（Row spacing 10，Expanded 进度条 + 右侧速度）
- 结果：flutter analyze 零 issue；download_tile_test 9/9 通过；稿子应用结构不变（用户确认只改设计稿）

## 追加：状态徽章角标化（同日第四轮，最终方案）

- 内容：用户拍板——状态徽章贴卡片左上角骑边框（稿子 .dl-tag absolute / Flutter Stack+Positioned top:-8），meta 行省出空间恢复单行「速度 · 大小」拼接
  - 稿子 download-tasks.html：四卡改角标 + meta 单行（速度/大小或原因说明）
  - download_tile.dart：新增 _StatusBadge（语义色 run=info / ok=success / wait=warning / err=error；等待网络徽章改「等待重试」避开 403 文案断言）；meta 单行化（_metaRow），_statusText 废弃删除，拆为 _completedText + _sizeText 强化（流任务无字节统计也显示分片进度）
  - test/download_tile_test.dart：两处文案期望同步（分片进度改版）
- 结果：flutter analyze 零 issue；download_tile_test 9/9 通过；等待网络倒计时 / 403 原因文案行为不变

## 追加：徽章改右上角贴边（同日第五轮，最终稿）

- 内容：用户要求徽章放右上角（top:0 / right:0 不伸出卡片）——稿子 .dl-tag 改右上角：右上圆角对齐卡片 16、左下收胶囊、只画左/下描边；Flutter _StatusBadge 同步（Border 单边 + BorderRadius.only），Positioned(top:0, right:0)
- 结果：flutter analyze 零 issue；download_tile_test 9/9 通过

## 追加：卡片高度还原（同日第六轮，定稿）

- 内容：用户要求保持卡片原高度——徽章压扁（10px 字 height:1 + 上下 padding 2 = 14px 高），贴 top:0/right:0 正好放进卡片原有 16px 顶部留白，padding-top 38 还原为 16，稿子同步（删 padding-top:38，徽章 line-height:1 / padding:2px 10px）
- 结果：flutter analyze 零 issue；download_tile_test 9/9 通过

## 追加：下载库卡片化（同日第七轮）

- 内容：用户要求下载库任务列表也按 download-tasks.html 任务卡样式来
  1. 新建 `lib/core/theme/app_card.dart`：AppCard 共享卡片壳（白底 / radius 16 / border / shadow-1，深色 surfaceContainerHighest），`badge` 参数自动渲染贴右上角徽章并把顶部 padding 让到 18
  2. `download_tile.dart`：改用 AppCard（badge: _StatusBadge），删除原有手写 Stack/Container 装饰
  3. `library_page.dart`：_LibraryTile 改 AppCard + 右上角「已入库」徽章（_LibraryBadge，几何对齐 _StatusBadge、success 语义色）；meta 行加时间 `FormatUtil.clock(task.createdAt)`（大小 · 格式 · 时间）；卡片自带间距后删除 _Group 里的行式分隔线
  4. `design/mobile/downloads.html` 有值列表屏卡片化：file-item 行式 → file-card（与 .dl-card 同款 token）+ 右上角 tag ok「已入库」徽章 + f-top 三段布局，f-meta 只留大小 · 时间
- 结果：dart format 通过；flutter analyze 零 issue；download_tile_test + library_page_test 12/12 通过；未 commit

## 追加：下载库去掉「已入库」徽章（同日第八轮）

- 内容：用户反馈下载库不需要顶部 tag——删 _LibraryBadge 与 AppCard badge 传参（恢复标准 16px padding），meta 注释同步；downloads.html 删五处「已入库」徽章与 .f-tag CSS
- 结果：dart format 通过；flutter analyze 零 issue；library_page_test + download_tile_test 12/12 通过；未 commit

## 追加：下载库卡片收缩 + 嗅探抽屉卡片化（同日第九轮）

- 内容：
  1. 用户反馈下载库卡没有进度条，整体高度应收缩——稿子 downloads.html .file-card 删 min-height:96px（内容自然高度）；Flutter 端 AppCard 本就是内容自适应，无需改
  2. 用户要求嗅探抽屉资源列表也改任务卡样式——resource_tile.dart ResourceTile 包 AppCard（行式 vertical:14 padding 删除，间距由列表 separator 提供）；resource_panel.dart 分隔线改 SizedBox(height:12)
  3. 稿子 sniff.html：.drawer max-height 78%→80%（有值/空态两屏共用 .drawer 类）；.res-item → .res-card（dl-card token）+ .r-top 三段布局，res-kind margin-top 3→10，五张资源卡结构同步
- 结果：dart format 通过；flutter analyze 零 issue；library_page_test + download_tile_test 12/12 + resource_tile_test 3/3 通过；未 commit

## 追加：sniff.html 空态抽屉高度修复（同日第十轮）

- 内容：用户反馈空态抽屉还是矮——.drawer 用的 max-height:80% 只是上限，空态内容少按内容收缩；改为固定 height:80%，有值/空态两屏统一（.phone 844px 固定高，百分比生效）
- 结果：设计稿目测验证通过；未 commit

## 追加：按更新稿还原 Flutter 样式（同日第十一轮）

- 内容：用户确认设计稿更新（sniff/downloads/download-tasks），逐项对比还原，三处有意偏离经用户确认保留（下载库分组标题 / meta 含容器格式 / 失败原因红色）
  1. `resource_tile.dart`：名称与类型行间距 3→10（稿子 .res-kind margin-top）
  2. `library_page.dart`：名称与 meta 间距 3→10（.f-meta margin-top）；卡片按压缩放 0.985→0.98（.file-card:active）；列表顶部补 padding 6（.file-list）
  3. `download_tile.dart`：名称与进度条间距 8→10（.dl-bar margin-top），Column 改 spacing:10；⋮ 菜单移出名称行、与图标/信息列构成稿子 dl-top 三段布局（整卡垂直居中）；meta 行速度数字改 text-2 亮色（.dl-meta .speed，font-num 跨平台无意义未引字体）；完成态不再画满值进度条（稿子完成卡无 bar，失败/等待仍冻结断点保功能）
  4. `app_card.dart`：新增 `minHeight` 参数（constraints + centerLeft 对齐，稿子 .dl-card min-height:96 内容垂直居中），DownloadTile 传 96
  5. `download_page.dart`：ListView.builder → separated，去掉首卡叠加的 top:12（稿子首卡顶距 6）
- 结果：flutter analyze 零 issue；download_tile_test 9/9 通过

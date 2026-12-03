> 记录路径：.agents/logs/changes/20261203/download-page-meta-and-menu.md

# 下载页 meta 行精简与页头批量菜单

- 日期：2026-12-03
- 任务：去掉流媒体任务卡片的「分片」描述；页头「清空已完成」换成三点菜单（全部开始 / 全部暂停 / 清空内容）
- 内容：
  - `lib/features/downloader/presentation/download_tile.dart`：`_sizeText` 流媒体分支删除「X/Y 分片」，只保留「已下载 X / 约 Y」；无字节统计时 meta 行不渲染。普通文件、下载库、转换页检查后未改（文本更短，不涉及同类截断）。
  - `lib/features/downloader/data/download_queue.dart`：新增 `startAll()`（暂停的恢复 + 失败/已取消按 retry 语义重排，运行中/等网络/等待中/已完成不动，与单条 retry 共用 `_retryTask`）；新增 `clearAll()`（取消进行中请求、未结束的置 canceled，防止删除期间重新调度，再复用 `deleteFiles` 删记录与私有目录文件）。
  - `lib/features/downloader/presentation/download_page.dart`：页头按钮换成与卡片一致的 `DesignIcon('more')` + `AppMenuButton` 三项菜单；「清空内容」先走 `showConfirmDialog`，完成后提示清空项数与删除文件数。
  - `test/download_tile_test.dart`：更新流媒体 meta 断言，并校验进度条仍按分片推进。
  - 新增 `test/download_queue_bulk_actions_test.dart`、`test/download_page_menu_test.dart`。
- 结果：`dart format` 完成；`flutter analyze` 零 issue；相关测试 17 项全通过；全量测试 314 通过 / 1 项既有失败（`app_version_test.dart`：pubspec 为 1.0.0+1、`AppConstants.version` 为 0.1.0+1，与本次改动无关，未修改）。

## 补充（10:58 需求）

- 任务：菜单增加「清空完成项」「清空失败项」，原「清空内容」文案改为「清空全部」；菜单文案保持左对齐、不溢出。
- 确认的语义：完成项 = `completed`；失败项 = `failed + canceled`；三项删除力度一致（记录 + 私有目录文件，均弹全站确认框）。
- 内容：
  - `download_queue.dart`：把 `clearAll()` 抽成 `clearWhere(match)`，`clearAll()` 保留为全量包装；按状态清空时其他任务照常下载。
  - `download_page.dart`：菜单扩为五项（全部开始 / 全部暂停 / 清空完成项 / 清空失败项 / 清空全部）；三种清空共用 `_clearTasks()` 做计数、确认、删除与提示；复用 `appMenuItem` 的左对齐 `Expanded + Text`，未加图标或右对齐元素。
  - `test/download_page_menu_test.dart`：校验五项文案顺序、`textAlign` 为 null/start、`overflow` 为 null。
  - `test/download_queue_bulk_actions_test.dart`：新增按状态清空的记录与文件删除断言。
- 结果：`flutter analyze` 零 issue；相关测试 13 项通过；全量测试 316 通过 / 1 项既有失败（同上 `app_version_test.dart`，未修改）。


> 记录路径：.agents/logs/plans/20261203/download-page-meta-and-menu.md

# 下载页 meta 行精简与页头批量菜单

- 日期：2026-12-03
- 任务：去掉流媒体任务卡片的「分片」描述；页头「清空已完成」换成三点菜单（全部开始 / 全部暂停 / 清空内容）
- 内容：
  1. `download_tile.dart`：`_sizeText` 流媒体分支只保留「已下载 X / 约 Y」，分片进度由进度条表达，避免单行省略；普通文件分支和其他页面（下载库、转换页）只做检查不改。
  2. `download_queue.dart`：新增 `startAll()`（暂停的恢复 + 失败/已取消的按 retry 语义重排）、`clearAll()`（取消进行中任务、移除全部记录并删除私有目录文件）；
  3. `download_page.dart`：页头三点图标 + `AppMenuButton`，清空前走全站确认弹窗，清空后提示删除文件数。
  4. 更新 `download_tile_test.dart` 相关断言，补队列方法测试；跑 format / analyze / 相关测试。
- 结果：已按计划落地；`flutter analyze` 零 issue，相关测试 17 项通过；全量测试仅 `app_version_test.dart` 一项既有版本不一致失败（与本次无关）。详见 `.agents/logs/changes/20261203/download-page-meta-and-menu.md`

## 补充计划（10:58 需求）

- 追加「清空完成项」「清空失败项」，「清空内容」改名「清空全部」；菜单文案沿用左对齐样式，确保不溢出。
- 确认：完成=仅 completed；失败=failed+canceled；三项均删记录与私有目录文件并弹确认框。
- 结果：按计划完成，`clearAll()` 抽为 `clearWhere(match)`；`flutter analyze` 零 issue，相关测试 13 项通过，全量 316 通过 / 1 项既有失败。

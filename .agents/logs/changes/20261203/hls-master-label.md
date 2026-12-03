> 记录路径：.agents/logs/changes/20261203/hls-master-label.md

# 嗅探列表：按文件名给 HLS 主清单加标签

- 日期：2026-12-03
- 任务：嗅探列表多条 HLS 条目里标出疑似 master 主清单，方便识别点哪条能拿到完整视频

- 内容：
  - `lib/features/sniffer/domain/media_classifier.dart`：新增 `isLikelyMasterPlaylist(url)`，仅按 URL 文件名猜——path 末段含 master / main / 以 index. 开头即算，带 1080p / 1920x1080 / 4m / 2500k 等分辨率或码率字样则排除；不发请求、不读 m3u8 内容
  - `lib/features/sniffer/presentation/resource_tile.dart`：副标题对 HLS 且命中猜定的条目插入「主清单」标签，其他类型与已有 `item.label` 不受影响
  - `test/media_test.dart`：主清单/变体/异常 URL 的纯函数用例
  - `test/resource_tile_test.dart`：卡片显示/不显示「主清单」标签的渲染用例
  - 注：`dart format` 顺带重排了 `resource_tile_test.dart` 末尾无关的 `_designIcon` 函数，已手工还原，避免周边格式改动

- 结果：`flutter analyze` 零 issue；相关测试 23 项全过；全量 319 通过 / 9 跳过 / 1 既有失败（`app_version_test.dart`，与本次无关）。待真机复测：列表中疑似主清单的 HLS 条目副标题显示「主清单」标签，点击下载行为不变。

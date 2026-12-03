# HLS 主清单置顶 + 探测异常加固

## 背景
用户两个问题：
1. HEAD 失败是否影响显示 —— 已确认当前行为是放行（返回 null 即入列）。但探测代码本身抛出非网络异常时，本轮入列会被跳过。用户要求加固：任何异常都当失败放行。
2. 嗅探列表里多条 HLS 分不清哪条是完整入口。上一轮已加「主清单」弱标签；本轮要求把疑似主清单的 HLS 稳定置顶。

## 方案
- **加固**：`SnifferService._probeThenInsert` 用 try/catch/finally 包住 `sizeProbe.probe()`。异常记 debug 日志后按 size=null 放行；`_probing.remove` 放进 finally 保证无论成功失败都清理。不影响下载链路（下载不读探测结果）。
- **置顶**：`SnifferService.items` getter 做稳定分区 —— `type == hls && MediaClassifier.isLikelyMasterPlaylist(url)` 的条目进前组，其余保持原「新→旧」顺序。只改数据层出口，不影响去重/计数/下载配对（都按 URL 匹配，与顺序无关）。

## 用户确认的边界
- 加固：加上（推荐项）。
- 置顶范围：只置顶疑似主清单的 HLS，其余条目顺序完全不变。

## 验证计划
- `media_test.dart`：新增 SnifferService 主清单置顶顺序用例。
- `resource_size_probe_test.dart`：新增探测抛异常时放行用例。
- `dart format` + `flutter analyze` + 相关测试 + 全量测试。

## 结果
已按用户确认落地。`flutter analyze` 零 issue；相关测试 33 项通过；全量 331 通过 / 9 跳过 / 1 既有 `app_version_test.dart` 失败（与本次无关）。详见 `.agents/logs/changes/20261203/hls-master-top-and-probe-guard.md`。待真机复测。

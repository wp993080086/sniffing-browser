# HLS 主清单置顶 + 探测异常加固（改动记录）

## 改动
- `lib/features/sniffer/data/sniffer_service.dart`
  - `items` getter：疑似主清单的 HLS（type==hls && `MediaClassifier.isLikelyMasterPlaylist`）稳定置顶，组内与新→旧其余条目保持原序。只改读出口，不动 `_items` 插入顺序，去重/计数/下载配对不受影响。
  - `_probeThenInsert`：`sizeProbe.probe()` 包 try/catch/finally。异常按「拿不到大小」放行，`_probing.remove` 进 finally 保证清理；日志降为 debug（辅助路径不该在用户日志页高亮）。
- `test/media_test.dart`：新增主清单置顶顺序用例（master 第一，其余新→旧不变）；导入 `media_item.dart`。
- `test/resource_size_probe_test.dart`：新增「探测本身抛异常时放行」用例（fetcher 抛 StateError，条目照常入列）。

## 验证
- `dart format` 完成；`flutter analyze` 零 issue。
- 相关测试 33 项全通过（media / resource_size_probe / resource_tile）。
- 全量测试 331 通过 / 9 跳过 / 1 失败：`app_version_test.dart` 版本号不一致（pubspec 1.0.0+1 vs AppConstants.version 0.1.0+1），既有失败，与本次无关，未修改。

## 未做
- 未提交。按用户习惯，提交前需构建 release APK 并 adb 真机复测：主清单置顶显示、探测异常不影响列表。

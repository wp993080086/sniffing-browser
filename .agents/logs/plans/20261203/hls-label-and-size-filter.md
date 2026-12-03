# 计划：HLS 主清单标签补 playlist + 嗅探列表大小过滤

日期：2026-12-03

## 背景
上一轮加了按文件名猜主清单的标签，用户指出 `playlist.m3u8` 也应算；同时希望按大小过滤嗅探列表里的几 KB 小资源。

## 已确认的需求
1. 主清单判断加 `playlist`，仍不加 `video`（太泛，变体也常用）。
2. 不做文件名去重：同名但 URL 不同通常是不同资源，维持按 URL 去重。
3. 大小过滤只对图片 / 视频 / 音频生效；HLS / DASH 豁免（m3u8 的 Content-Length 是清单文本大小，不代表视频）。
4. 数据来源：捕获后异步 HEAD 读 Content-Length，并发限制在 3。
5. 无感：HEAD 出结果前不入列表；拿到大小且小于阈值则丢弃；失败 / 405 / 无 Content-Length 则直接入列表。
6. 阈值：设置页手动输入数字 + 单位（KB / MB），默认 1 MB，0 表示关闭过滤。
7. 代理：沿用缩略图做法（裸 HttpClient，不接代理），过滤是辅助功能，失败不影响下载。

## 改动范围
- `media_classifier.dart`：`isLikelyMasterPlaylist` 加 playlist 关键词 + 测试
- `app_settings.dart`：新增 `minResourceSizeBytes` + KB/MB 单位持久化 + load/save/setter
- `settings_page.dart`：下载分组加「过滤小资源」输入行（数字 + 单位切换）
- 新增 `lib/features/sniffer/data/resource_size_probe.dart`：HEAD 探测，SerialGate 并发（3 个 gate，实际用 3 路），8 秒超时，带浏览器头，失败返回 null
- `sniffer_service.dart`：`capture()` 改为 async，非 HLS/DASH 先探测再决定是否入列表；用 pending Set 防止同 URL 并发重复探测
- 测试：`media_test.dart`、`app_settings_test.dart`、`resource_size_probe_test.dart`、`media_test.dart` 里的 SnifferService 用例适配 async

## 验证
- `dart format` + `flutter analyze` 零 issue
- 相关测试 + 全量测试，与基线对比
- 真机 adb 复测留给用户

## 结果
已按计划落地；`flutter analyze` 零 issue，全量 329 通过 / 9 跳过 / 1 项既有版本不一致失败。详见 `.agents/logs/changes/20261203/hls-label-and-size-filter.md`。真机 adb 复测待用户执行。

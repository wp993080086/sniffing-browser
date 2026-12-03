# 改动：HLS 主清单标签补 playlist + 嗅探列表小资源过滤

日期：2026-12-03

## 需求
1. `playlist.m3u8` 也应标「主清单」；`video.m3u8` 仍不认（变体也常这么叫）。
2. 重名不按文件名去重（同名不同 URL 常是不同资源）。
3. 设置页加「过滤小资源」：图片 / 视频 / 音频按大小过滤，HLS / DASH 豁免。
4. HEAD 探测限并发 3；先探测后入列表，避免闪一下；单位支持 KB / MB。

## 实现
- `media_classifier.dart`：`isLikelyMasterPlaylist` 增加 `playlist.` 前缀命中。
- 新增 `lib/features/sniffer/data/resource_size_probe.dart`：
  - HEAD 请求读 `Content-Length`，8 秒超时，带原站 Referer / Cookie / 浏览器头。
  - 3 条 `SerialGate` 轮转实现并发上限 3；失败 / 405 / 无长度返回 null（放行）。
  - 只探测 image / video / audio，HLS / DASH 豁免。
  - 提供 `_fetcher` 注入点供单测替换真实网络。
- `sniffer_service.dart`：
  - 构造注入 `sizeProbe` + `minSizeBytes` getter；未注入时走原同步路径。
  - `capture()` 对可探测类型先发 HEAD，拿到大小且 < 阈值才丢弃；否则入列。
  - `_probing` Set 防同 URL 在 HEAD 往返期间重复请求 / 重复入列。
  - `_generation` 在 clear / clearAll / dispose 时递增，在途探测结果不会落到新页签。
- `app_settings.dart`：新增 `minResourceSizeBytes`（默认 1 MB，0 关闭，上限 1 GB），load / save / setter。
- `settings_page.dart`：下载分组加「过滤小资源」行，数字框 + KB/MB 切换，切换保持字节数不变。
- 注入链路：`app/providers.dart` 用 `read` 从 `appSettingsProvider` 取 getter 传给 `TabManager` → `BrowserTab` → `SnifferService`，设置改动对后续捕获立即生效，不重建页签。
- 代理：按确认的推荐方案沿用缩略图做法（裸 `HttpClient`，不接 `proxyRule`），过滤失败不影响下载。

## 验证
- `flutter analyze`：零 issue。
- 相关测试：`resource_size_probe_test.dart` 8 项、`app_settings_test.dart` 5 项、`media_test.dart` 22 项、`settings_page_test.dart` 2 项、`tab_manager_test.dart` 13 项全部通过。
- 全量测试：329 通过 / 9 跳过 / 1 失败（`app_version_test.dart` 既有版本号不一致，与本次无关）。
- 真机 adb 复测待用户执行。

> 记录路径：.agents/logs/changes/20261221/release-v1.2.0.md

# v1.2.0 收尾：文件名标题限制、更新日志与设计稿同步

- 日期：2026-12-21
- 任务：下载文件名中的网页标题最多 20 字符；补 v1.2.0 更新日志并升版本；设计稿同步；提交推送。
- 内容：
  - `lib/features/downloader/data/download_queue.dart`：`fileNameWithPageTitle` 新增 `_maxTitleChars = 20` 与 `_takeChars`（按 runes 截断，emoji 不截半）；HLS/DASH 标题后缀与视频/音频前缀都从截断后的标题取，避免长网页标题撑爆文件名。
  - `test/hls_file_name_test.dart`：超长标题断言改为最多 20 字；新增 emoji 截断、DASH 超长标题用例。
  - `pubspec.yaml` / `lib/core/constants/app_constants.dart`：版本升到 `1.2.0+1`（展示 v1.2.0）。
  - `CHANGELOG.md`：新增 v1.2.0（2026-12-21）段，覆盖长按操作面板、原生文本复制、页签站点图标 / 全部关闭 / 数量角标、设置文案、HLS 筛选顺序、文件名标题截断及长按相关修复；补 `[v1.2.0]` 链接。
  - `design/tabs.html`：头部「新建」改「全部关闭」；卡片高 148、标题固定两行截断、色块 flex 填充；示例卡补站点图标与默认图标两种。
  - `design/browser.html`：第二层页签按钮补数量角标 `.tb-badge`。
  - `design/sniff.html`：chips 顺序改为 全部 / HLS 流 / 图片 / 视频 / 音频。
  - `design/settings.html`：「下载完成后」弹窗文案改为「智能识别转为 MP4 / MP3」；关于版本号 v1.2.0。
  - `design/link-menu.html`（新增）：长按图片 / 视频 / 链接三种底部操作面板稿；`design/index.html` 与 `design/preview.html` 登记（共 15 页）。
  - `README.md`：设计稿基准版本说明更新为 v1.2.0。
- 结果：
  - `dart format` 完成；`flutter analyze` 零问题。
  - `flutter test`：376 passed / 9 skipped（`dash_mpd_test` 合并用例在并行全量跑时偶发失败，单跑与再次全量均通过，与本次改动无关）。
  - Edge 无头渲染 tabs / link-menu / browser / settings / sniff 截图核对正常。
  - `flutter build apk --release` 成功：`build/app/outputs/flutter-apk/app-release.apk`（106.7MB，版本 1.2.0）。

> 记录路径：.agents/logs/plans/20261221/release-v1.2.0.md

# v1.2.0：文件名标题截断 + 更新日志 + 设计稿同步

- 日期：2026-12-21
- 任务：下载文件名中的网页标题限制 20 字符；补 v1.2.0 更新日志并升版本号；design/ 设计稿同步到当前实现；提交推送。
- 方案：
  1. `DownloadQueue.fileNameWithPageTitle` 增加 `_maxTitleChars = 20`，按 runes 截断标题（流媒体清单后缀与视频/音频 6 字前缀都基于截断后的标题），补充超长标题 / emoji / DASH 用例。
  2. `pubspec.yaml` 与 `AppConstants.version` 同步升到 `1.2.0+1`；`CHANGELOG.md` 写 v1.2.0 段（新增 / 变更 / 修复）并补 release 链接。
  3. `design/`：tabs 改「全部关闭」+ 两行标题 + 站点图标；browser 顶栏加页签数角标；sniff 调整 HLS chip 顺序；settings 改转码文案与关于版本号；新增 `link-menu.html` 长按操作面板三场景；index / preview 登记新页；README 版本说明同步。
- 验证：format / analyze / test；Edge 无头渲染设计稿逐页截图核对；release APK 构建。

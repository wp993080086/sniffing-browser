> 记录路径：.agents/logs/changes/20261204/move-search-engine-to-settings.md

# 搜索引擎切换从首页顶栏移到设置页

- 日期：2026-12-04
- 任务：把首页顶栏的搜索引擎切换挪到设置页，选项改为百度/搜狗/360/必应，并移除首页显示逻辑。
- 内容：
  - `SearchEngine` 枚举补 `sogou('搜狗', 'https://www.sogou.com/web?query=')`、`so360('360', 'https://www.so.com/s?q=')`，`bing` 的显示名从 `Bing` 改为 `必应`；百度保持 `https://www.baidu.com/s?wd=`。
  - `browser_header.dart`：删掉 `_ToolbarRow` 的 `showEngine` 参数与 `_EngineButton` 整块，`_ToolbarRow()` 不再按 `browser.isHomeActive` 条件渲染；同时移除不再使用的 `popup_menu.dart` 导入并更新两处注释。`isHomeActive` 在 tab manager / browser page 里的其它用途保持不变。
  - `settings_page.dart`：新增顶层「浏览器」分区，放一行「搜索引擎」，描述为当前引擎名，点开单选弹窗；新增 `_pickSearchEngine()` 与 `_SearchEngineDialog`，选中后调用 `tabManager.setSearchEngine()`。把 `_DialogItem` 从写死 `AfterDownload` 改为接收 `label / selected / onTap`，供两个弹窗复用。
- 结果：
  - 顶栏第二行只剩盾牌 / 页签 / 下载 / 设置，首页与网页页签行为一致。
  - 格式检查零改动（手动对齐了 formatter 要求的链式换行）；`flutter analyze` 零 issue。
  - `flutter test test/browser_provider_test.dart test/tab_manager_test.dart` 20/20 通过；`flutter build apk --release` 成功（106.4MB）。
- 待办：真机确认设置页「搜索引擎」弹窗四种选项、切换后首页输入走对应引擎；确认后提交推送。

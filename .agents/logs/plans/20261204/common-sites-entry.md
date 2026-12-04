> 记录路径：.agents/logs/plans/20261204/common-sites-entry.md

# 首页新增常用网址入口

- 日期：2026-12-04
- 任务：首页快捷入口区新增「常用网址」，点开是写死的网址列表，点击条目新开页签打开。
- 内容：
  - 位置：收藏夹与视频解析中间，沿用 `_QuickAction` + `openPage`。
  - 图标：`assets/icons/quick-links.svg`，Lucide 风格折角文档 + 列表线，走 `DesignIcon`。
  - 页面：新增 `common_sites_page.dart`，`AppAppBar` + 分组标题 + `AppCard` 条目；8 个分组按用户清单，17 个无网址条目按推断补全，末尾空「工具类」分组去掉。
  - 交互：条目点击先 `Navigator.pop()` 再 `tabManager.createTab(url:)`，新标签打开；深色主题跟随 `scheme`。
  - 数据写死，不提供增删入口。
- 结果：已执行。`flutter analyze` 零 issue；`flutter test` 1 个失败为改动前既有的版本不一致；release 构建通过。

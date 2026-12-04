> 记录路径：.agents/logs/changes/20261204/common-sites-entry.md

# 首页新增常用网址入口

- 日期：2026-12-04
- 任务：首页加「常用网址」入口，点开是写死的网址列表，点条目新开页签打开。
- 内容：
  - 新增 `assets/icons/quick-links.svg`：Lucide 风格折角文档 + 列表线，24×24 viewBox、currentColor，走 `DesignIcon` 渲染。
  - 新增 `lib/features/browser/presentation/common_sites_page.dart`：8 个分组共 61 个站点，`AppAppBar` + 分组标题 + `AppCard`（44 图标块 + 名称 + host + 右箭头）。17 个无网址条目按用户确认的推断补全；末尾空「工具类」分组去掉；条目点击先 pop 再 `tabManager.createTab(url:)` 新开标签；深色跟随 `scheme`。
  - 修改 `lib/features/browser/presentation/home_page.dart`：收藏夹与视频解析中间插入入口；四个按钮间距 26→10、外层 padding 36→28，保证 320dp 宽不溢出；`dart format` 带来的 `Navigator.push` 换行已回退。
- 结果：`flutter analyze` 零 issue；`flutter test` 337 通过 / 9 跳过 / 1 失败（`app_version_test` 的 pubspec `1.0.0+1` 与 `AppConstants.version` `0.1.0+1` 不一致，改动前既有，与本次无关）；`flutter build apk --release` 成功（106.4MB）。待真机复测。

## 同日二次调整：卡片收窄 + 右侧分组锚点

- 卡片去掉网址行与 44px 图标块，改成小 globe 图标 + 站名单行，`AppCard` padding 收到 14/10，条目间距 8。
- 页面改 `ConsumerStatefulWidget`：右侧通讯录式锚点（各组 emoji），点击用 `Scrollable.ensureVisible(alignment: 0)` 定位到该组标题/第一行。
- 列表由 `ListView.separated` 改 `SingleChildScrollView + Column` 全量铺开，保证每组 key 始终在树里可定位；右侧 padding 44 给锚点留位。
- 验证：`flutter analyze` 零 issue；`flutter build apk --release` 成功。待真机复测。

## 同日三次调整：分组 emoji 换成彩色 SVG

- 用户提供 9 个 iconfont 导出的多色 SVG（1024 viewBox、硬编码 fill），放在 `assets/新建文件夹/`；重命名为 `anchor-{search,knowledge,news,mail,shopping,dev,cloud,video,misc}.svg` 后复制到 `assets/icons/`（原文件夹未动）。
- 去掉导出文件带的 `<?xml?>` / `<!DOCTYPE>`，保留 `<svg>` 根，避免 flutter_svg 解析 DTD 出问题。
- `common_sites_page.dart`：`_Group` 加 `iconName`、标题去掉 emoji 前缀；锚点（18px）与分组标题（16px）都改用 `SvgPicture.asset` 直接渲染原色，不走 `DesignIcon` 的 currentColor 着色；条目卡仍用单色 `DesignIcon`。
- `anchor-misc.svg`（原「杂物.svg」）暂未接入，8 个分组已有对应图标；按用户要求保留备用。
- 原 `assets/新建文件夹/` 已删除（9 个图标确认复制无误后）。
- 验证：临时 widget test 确认 8 个 SVG 均可被 `flutter_svg` 解析（测试文件已删）；`flutter analyze` 零 issue；release 构建成功。

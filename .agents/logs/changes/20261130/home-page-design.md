> 记录路径：.agents/logs/changes/20261130/home-page-design.md

# 首页按设计稿重做

- 日期：2026-11-30
- 任务：按 design/mobile/browser.html 的起始页区块重写 HomePage。
- 内容：
  - `home_page.dart`：渐变 Logo（72×72 / radius 24 / accent→brand / shadow-brand）、22px 标题、52px 胶囊搜索框（1.5px 描边，聚焦换 brand-5 + 外发光）、三个快捷入口换设计稿 SVG 图标（history/star/film，22px）、引擎提示 11px。交互行为不变（navigate / 三个页面跳转）。
  - `pubspec.yaml` 引入 flutter_svg ^2.0.0 渲染 assets/icons/。
  - 深色模式：稿子只有浅色规范，深色下描边/图标色退回主题 scheme，避免浅色 token 糊成一片。
  - 顶栏未动：browser_header 结构已与稿子一致，视觉细调另行任务。
- 结果：flutter analyze 零 issue；flutter test 全部通过（+311 ~9）。

追加（同日）：用户要求 browser.html 整页 1:1 复刻，补齐顶栏两行：

- 新增 `design_icon.dart`：DesignIcon 统一渲染入口，用 `SvgTheme.currentColor` 着色（shield-fill 双色图标不能走 colorFilter.srcIn，白勾会被染掉）。
- `address_bar.dart`：chevron-left/right 图标、40px url-pill（fill-2 底、聚焦白底 + brand-4 描边 + 3px 光环）、收藏态 star-fill、https 锁图标。
- `browser_header.dart`：engine chip（描边胶囊 + 150px 下拉，选中 brand-1 底 + check 勾）、盾牌 shield-fill 高亮态、页签/下载/设置改 36×36 图标按钮（图标 20px）；去掉「下载」文字与页签数字（稿子无）。
- `home_page.dart` 统一走 DesignIcon。
- 测试 `browser_header_test.dart` 两处断言从「下载」文字改为 tooltip 定位，测试意图（两层布局、320 窄屏不溢出）不变。
- 结果：flutter analyze 零 issue；flutter test 全部通过（+311 ~9）。

追加：修复首页快捷入口图标不显示——_QuickAction 传了完整路径，DesignIcon 再拼一次前缀导致路径重复（拼成 assets/icons/assets/icons/xxx.svg.svg）；改为只传图标名并统一字段命名 `icon`。

追加：起始页主体视觉上移 40px（几何居中被顶栏压得偏下）——home_page.dart 滚动区底部 padding 加 40，design/mobile/browser.html 的 .start 同步加 padding-bottom: 40px。

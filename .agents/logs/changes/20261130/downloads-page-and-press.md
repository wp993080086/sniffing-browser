> 记录路径：.agents/logs/changes/20261130/downloads-page-and-press.md

# 下载库复刻 + 全局按压交互效果

- 日期：2026-11-30
- 任务：复刻 design/mobile/downloads.html（下载库）；补上此前遗漏的 `:active` 按压交互效果。
- 内容：
  - 新增 `lib/core/theme/pressable.dart`：PressableScale 通用按压组件（缩放 + 按压底色，无水波纹，对应稿子 `:active`）。
  - `library_page.dart` 按 downloads.html 重做视觉：.field 搜索框（46px/1.5px 描边/聚焦品牌色）、.file-item 列表行（44px 彩色图标块 purple/violet/green/blue、14px 名称、11px 元信息、36px more 按钮、分隔线 indent 52）、空态（folder 52px brand-4 + 15px 标题）。分组标题与多选/批量转码功能保留（稿子无分组，系功能必要）。
  - 按压效果覆盖：首页快捷入口(.9)、顶栏导航按钮(.88+fill-2)、引擎 chip(.95+brand-1)、下载库列表(.985)与 more(.85+fill-2)、资源抽屉 chips(.94)/清空(.94+brand-1)/列表项(.985)/下载按钮(.85+brand-1)、页签卡片(.97)/新建(.95+brand-1)/关闭(.85+fill-2)。
  - LibraryGroup.icon（Material IconData）因视觉改版不再被引用，随本次改动删除。
- 结果：flutter analyze 零 issue；flutter test 全部通过（+311 ~9）。

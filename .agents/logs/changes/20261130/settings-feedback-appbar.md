> 记录路径：.agents/logs/changes/20261130/settings-feedback-appbar.md

# 设置页反馈修正 + 全站顶栏统一

- 日期：2026-11-30
- 任务：按用户五条反馈修正设置页并全站统一顶栏
- 内容：
  1. 设置页「排查」区移到最底部（代理之后）。追加：首次只补回括号没真正换序，已修正为 网络 → 下载 → 存储 → 代理 → 排查；settings_page_test 相应补 ensureVisible（scrollUntilVisible 会因缓存命中提前停，行留在视口外导致 tap 落空）
  2. 分组行分隔线去掉 64px 缩进，改整条（settings_page `_Group`）
  3. 代理输入框加 `onTapOutside` 显式失焦（默认行为在移动端不可靠）；顺手修同类：解析页粘贴框、下载库搜索框
  4. 设计稿同步：design/mobile/base.css `.row + .row::before` 缩进 64px → 0；design/mobile/settings.html 排查区移到代理后
  5. 全站顶栏：新增 lib/core/theme/app_bar.dart `AppAppBar`（稿子 `.appbar`：1px 底边、标题 18/600 左对齐、返回钮 38×38 chevron-left icon-btn 按下 scale .9 + fill-2 底），替换 15 处 Material AppBar：transcode / library / download / media_preview / history / bookmark / diagnostics / log_view / log_exports / storage / site_rules×2 / settings / resolver
- 结果：dart format 通过；flutter analyze 零 issue；flutter test +311 ~9 全部通过；待用户确认后提交推送

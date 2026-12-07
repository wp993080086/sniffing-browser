> 记录路径：.agents/logs/changes/20261207/design-dir-flatten.md

# design 目录整理：删 desktop 空目录，mobile 平铺

- 日期：2026-12-07
- 任务：desktop 设计稿从未做过，删除相关空目录；mobile 稿件平铺到 design/ 根
- 内容：
  1. 删除 design/desktop/（空）、design/mobile/（内容移走后删）
  2. git mv design/mobile/*（base.css + 13 个 html）到 design/，保留历史
  3. 保留：design/logo/（app_logo.png）、design/screenshot/（15 张真机参考截图）、index.html、standard.html（设计规范）
  4. 引用更新（design/mobile/ → design/）：README.md 两处、rules/01 两处、rules/04 两处、tech-design.md 一处、resource_tile.dart 与 resource_panel.dart 注释各一处；.agents/logs 历史记录不改
- 结果：docs grep 无残留；flutter analyze 零 issue

## 追加：复核发现 3 处遗漏并修复

- design/index.html：13 个导航链接 href="mobile/xxx.html" 全断 + 「共享 mobile/base.css」文字
- design/standard.html：页脚「移动端 / 桌面端设计稿见 mobile/ 与 desktop/」
- lib 注释 5 处漏改：tab_switcher / home_page / browser_header / address_bar / app_theme
- 终验：全仓 grep（除 .agents/logs）无残留；index.html 13 个链接逐一 Test-Path 存在；13 个 html 的 base.css 均为同目录引用；analyze 零 issue

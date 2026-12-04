> 记录路径：.agents/logs/changes/20261204/replace-group-icons.md

# 替换社区平台/壁纸摄影分组图标

- 日期：2026-12-04
- 任务：用户手动新增两个 SVG，要求重命名并替换「社区平台」「壁纸 & 摄影」的分组图标。
- 内容：
  - `assets/icons/sites/社区.svg` → `anchor-community.svg`，`assets/icons/sites/壁纸.svg` → `anchor-wallpaper.svg`。
  - 两个新 SVG 都带 `<?xml?>` 和 `<!DOCTYPE svg ...>`（iconfont 导出格式），按既有经验剥离后再写入，否则 flutter_svg 会加载失败。
  - `common_sites_page.dart` 分组图标：`社区平台` 从 `anchor-knowledge.svg` 改为 `anchor-community.svg`；`壁纸 & 摄影` 从 `anchor-misc.svg` 改为 `anchor-wallpaper.svg`。
  - 用户手动改动（如 Pixieset 的 `https://pixieset.com/example/`）全部原样保留；本次只改图标路径与文件名。
  - `pubspec.yaml` 已声明 `assets/icons/sites/`，新图标在同目录，无需改 pubspec。
- 结果：
  - 11 个分组图标全部能解析为合法 SVG；112 站点、无重复 URL；`dart format` 零改动，`flutter analyze` 零 issue。
- 待办：真机确认右侧锚点新图标显示；用户确认 Pixieset 链接；确认无误后提交推送。

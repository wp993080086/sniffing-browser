> 记录路径：.agents/logs/plans/20261204/regroup-icons.md

# 图标按目录归类

- 日期：2026-12-04
- 任务：`assets/icons/` 下 61 个 SVG 平铺，按页面/功能/通用分目录，并改代码引用路径。
- 内容：
  - 先验证 `pubspec.yaml` 声明 `assets/icons/` 时子目录资源可加载（临时 widget test 通过）。
  - 分五类：`common`（跨页面通用导航/操作）、`browser`（浏览器功能）、`media`（媒体与文件类型）、`settings`（设置/诊断）、`sites`（常用网址彩色图标）。
  - 物理移动 61 个文件；代码里所有图标名改成带目录路径（如 `common/back`、`sites/anchor-search.svg`）。
  - 同步更新 `DesignIcon` 等处关于「文件名」的过时注释。
- 结果：已执行，详见 `.agents/logs/changes/20261204/regroup-icons.md`。

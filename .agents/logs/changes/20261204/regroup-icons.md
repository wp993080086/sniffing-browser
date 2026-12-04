> 记录路径：.agents/logs/changes/20261204/regroup-icons.md

# 图标按目录归类

- 日期：2026-12-04
- 任务：`assets/icons/` 61 个平铺 SVG 分五类目录，代码引用路径同步改。
- 内容：
  - 新增目录 `common/`（27）、`browser/`（6）、`media/`（10）、`settings/`（9）、`sites/`（9），61 个图标全部移入，顶层无残留。
  - 18 个 dart 文件的图标名改为带目录路径：`DesignIcon('common/search')`、`icon: 'media/download'`、`_RI(..., 'settings/rule')`、`sites/anchor-*.svg` 等；三元表达式里的两个图标名也一并改。
  - 更新 `design_icon.dart` / `home_page.dart` / `empty_hint.dart` / `common_sites_page.dart` 里「文件名」注释为「相对路径」。
  - 路径保持 `assets/icons/$name.svg` 拼接逻辑不变，`name` 自带子目录。
- 结果：
  - 自写校验脚本：57 处带目录引用全部存在，裸名残留 0；临时 widget test 确认 61 个图标均可从新路径加载（临时文件已删）。
  - `flutter analyze` 零 issue；`flutter build apk --release` 成功（106.4MB）。
  - 全量 `flutter test` 337 通过 / 9 跳过 / 2 失败：`app_version_test` 为改动前既有的版本不一致；`diagnostics_page_test` 导出预览用例在全量跑时偶发失败，单独跑 7/7 通过，与本次改动无关。

> 记录路径：.agents/logs/changes/20261204/fix-icons-asset-paths.md

# 修复图标全部不显示

- 日期：2026-12-04
- 任务：图标分目录重构后真机所有图标不显示，定位并修复资源声明
- 内容：
  - 根因：`pubspec.yaml` 声明 `assets/icons/`，Flutter 打包不递归子目录；图标已全部移入 `common/browser/media/settings/sites` 五个子目录，导致 APK 里一个 SVG 都没打进去。之前 `flutter test` 从源码读资源、`flutter analyze` 不检查资源打包，两道验证都没暴露问题。
  - 改动：`pubspec.yaml` 的 assets 从单个 `assets/icons/` 改为显式列出五个子目录，并加注释说明不递归。
  - 验证：重新 `flutter build apk --release` 成功（106.5MB）；解压 APK 确认 61 个 SVG 全部打入 `assets/flutter_assets/assets/icons/<子目录>/`，`AssetManifest.bin` 中 61 个路径全部注册；`flutter analyze` 零 issue。
- 结果：已修复，待真机 adb 安装新 APK 复测图标显示。此前构建的所有 APK 都不含图标，需用本次新构建的验证。

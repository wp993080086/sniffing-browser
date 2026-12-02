> 记录路径：.agents/logs/changes/20261202/fix-ci-gradle-distribution-url.md

# 修复 CI 构建时 Gradle Wrapper 读取本地 Windows 路径失败

- 日期：2026-12-02
- 任务：修复 tag 触发的 GitHub Actions Android 构建报 `FileNotFoundException: /C:/androidGradle/gradle-9.1.0-all.zip`
- 内容：
  - 根因：`android/gradle/wrapper/gradle-wrapper.properties` 第 6 行的 `distributionUrl` 指向本机 Windows 路径 `file:///C:/androidGradle/gradle-9.1.0-all.zip`（本地加速用），CI runner 为 `ubuntu-latest`，无此文件；官方 HTTPS 地址在第 5 行被注释，无回退
  - 方案（用户确认「只改 CI」）：不动本地配置，在 `.github/workflows/release.yml` 的 `build-android` job 中、`flutter build apk --release` 之前新增一步，先删除原有 `distributionUrl` 行，再追加官方 HTTPS 地址
  - 改动文件：`.github/workflows/release.yml`（Android job 新增「使用官方 Gradle 发行版地址」步骤）
  - 本地验证：在临时副本上执行同样的 sed + echo 命令，确认输出为 `distributionUrl=https\://services.gradle.org/distributions/gradle-9.1.0-all.zip`，注释行保持不变
- 结果：CI 配置已修正；未在本机执行完整 `flutter build apk --release`，需提交后重新打 tag 触发 CI 验证
- 待办：commit 并重新打 tag 推送（未主动 commit）；若 CI 仍失败需再看 Gradle 下载日志

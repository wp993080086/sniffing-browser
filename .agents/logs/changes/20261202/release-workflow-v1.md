> 记录路径：.agents/logs/changes/20261202/release-workflow-v1.md

# v1.0.0 发布：GitHub Actions 自动构建 Release

- 日期：2026-12-02
- 任务：打 tag v1.0.0 推送远端，触发 GitHub Releases 自动生成 APK 与 Windows EXE 包
- 内容：
  1. 新建 .github/workflows/release.yml：on push tags v*；三个 job——
     android（ubuntu + JDK17 + flutter 3.44.9 → apk 重命名 upload）/
     windows（nuget.exe 前置 + 下载 gyan.dev ffmpeg essentials 到 windows/ffmpeg/bin 打绿包 → build → zip）/
     release（download-artifact 合并 → softprops/action-gh-release 自动建 Release + release notes）
  2. pubspec.yaml version 0.1.0+1 → 1.0.0+1（与 tag 一致，APK versionName 联动）
  3. 顺序：先提交 workflow 推 main，再打 tag 指向该 commit（tag 上的 workflow 才生效）
- 结果：待推送后到 GitHub Actions 页确认构建；产物 sniffing-browser-v1.0.0-android.apk / -windows-x64.zip

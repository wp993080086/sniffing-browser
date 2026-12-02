> 记录路径：.agents/logs/changes/20261202/fix-windows-stl1011.md

# 修复 Windows CI 构建报 STL1011（VS2026 弃用 experimental/coroutine）

- 日期：2026-12-02
- 任务：修复 tag 触发的 GitHub Actions Windows 构建在 `flutter build windows --release` 阶段大量报 `error C2338: STL1011`
- 内容：
  - 根因：CI `windows-latest` 预装 Visual Studio 2026（MSVC 14.52.37025），新 STL 把 `<experimental/coroutine>` 弃用从警告提升为 `static_assert` 错误；`flutter_inappwebview_windows 0.6.0` 的 C++ 代码仍引用旧头文件，触发编译失败。报错本身给出官方临时解法：定义 `_SILENCE_EXPERIMENTAL_COROUTINE_DEPRECATION_WARNINGS`
  - 方案（用户确认「改 CMakeLists」）：在 `windows/CMakeLists.txt` 顶层 `add_definitions` 处追加该宏，作用域覆盖 runner 与全部插件 target；旧版 MSVC（本地 VS2022）无此 static_assert，定义宏无副作用
  - 改动文件：`windows/CMakeLists.txt`（+4 行，2 行注释 + 1 行宏 + 1 空行）
  - 未选方案：只改 CI patch（用户未选）、升级 `flutter_inappwebview_windows`（改动更大且需确认上游兼容）
- 结果：改动已落盘并核对宏名与报错完全一致；本机未装 VS，无法本地复现编译，需推送后由 CI 验证
- 待办：commit 后重新打 v1.0.0 tag 推送触发 CI；若 CI 仍失败再看新日志

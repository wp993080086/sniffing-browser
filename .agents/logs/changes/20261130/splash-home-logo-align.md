# 开屏页与首页 logo 无感对齐

- 日期：2026-11-30
- 任务：让开屏页 logo 位置与首页一致，实现无感启动
- 内容：
  - 旧开屏是自绘的 76px logo 居中，与首页（顶栏下方整体居中再上移、72px logo）位置和样式都不同
  - 方案：开屏不再自绘，直接渲染首页真实组件——`main.dart` `_SplashApp` 改为 MaterialApp(同主应用主题) + IgnorePointer 包裹的 `BrowserHeader + Expanded(Stack[HomePage, SniffFab])`，结构与 browser_page 一致
  - `runApp` 改为 `ProviderScope(child: _SplashApp())`；删除自绘 logo 与 `design_icon` 导入
  - 前提核查：相关 provider 构造均为纯内存（TabManager/Dio/Store），AddressBar 无 autofocus，SniffFab 无副作用，开屏期可安全渲染
- 结果：`flutter analyze` 无问题；`flutter test` 311 通过 9 跳过；真机需确认冷启动首帧前的原生窗口背景（Flutter 之外，未处理）

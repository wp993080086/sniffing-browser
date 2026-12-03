> 记录路径：.agents/logs/changes/20261203/resolver-hidden-webview.md

# 视频解析页：隐藏 WebView + 全屏解析动画

- 日期：2026-12-03
- 任务：解析中不再在底部展示占满空间的抖音网页，改为屏幕外 WebView 跑 hook + 前台解析动画

- 内容：
  - `lib/features/resolver/presentation/video_resolver_page.dart`
    - `_loadingView()`：去掉顶部状态条 + 占满底部的 WebView；WebView 用 `Positioned(left: -12000, width: 400, height: 800)` 留在 widget 树里继续跑注入脚本，界面上看不见
    - `mediaPlaybackRequiresUserGesture` 由 false 改 true，避免隐藏后页面自动出声；hook 靠 fetch/XHR/SSR，不依赖播放
    - 新增 `_ParsingIndicator`：居中的进度环 + link 图标 + 呼吸光晕（AnimationController repeat，随组件销毁），文案「正在解析…／正在读取视频信息，请稍候」
    - content 区包 `AnimatedSwitcher`（淡入淡出 + 98%→100% 缩放，280ms），按 `_Stage` 加 key 保证 idle/failed 这类同类型 widget 也能触发过渡
    - 更新类注释，说明 WebView 不可见的原因与取舍
  - 尝试加解析页 widget 测试，但测试环境无 `InAppWebViewPlatform` 实现，页面一进 loading 就断言失败；解析页历史无 widget 测试，未引入 platform mock，已移除该测试

- 结果：`dart format` 完成；`flutter analyze` 零 issue；`flutter test` 全量 316 通过 / 9 跳过 / 1 失败（`app_version_test.dart` 既有版本不一致，与本次无关）。待真机验证：解析中只看到动画、无网页露出、完成后卡片平滑出现，且抖音链接仍能命中（含需登录/验证的分享页 SSR 兜底）。

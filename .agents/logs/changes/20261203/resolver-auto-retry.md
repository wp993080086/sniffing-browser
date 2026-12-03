> 记录路径：.agents/logs/changes/20261203/resolver-auto-retry.md

# 视频解析页：失败自动重试一次

- 日期：2026-12-03
- 任务：首次解析失败后自动重试一次，仍失败才落到失败页；手动「重新解析」保留

- 内容：
  - `lib/features/resolver/presentation/video_resolver_page.dart`
    - 新增 `_maxRetries = 1` / `_retryCount` / `_attempt`；`_start()` 清零计数并递增 attempt
    - `_fail()`：还有额度时不切 failed，清空批次、`_web = null`、重置 `_shareTried`、递增 `_attempt` 重建 WebView 并重新挂 timers；额度用尽才走失败页
    - `InAppWebView` 加 `key: ValueKey(_attempt)`，重试时强制重建以重新加载页面 + 重新注入脚本（reload 不保证 userScript 重跑）
    - 失败页「重新解析」按钮（`_start`）与 AppBar 按钮（`_reset`）保持原样
    - `_ParsingIndicator` 加可选 `retryLabel`，重试期间显示「重试中 1/1」小字，`AnimatedSwitcher` 淡入
    - stage 在重试期间保持 loading，外层过渡动画不重播，避免闪烁
    - 输入类错误（没找到链接）在 `_start()` 里直接失败，不占重试额度

- 结果：`dart format` 完成；`flutter analyze` 零 issue；全量测试 316 通过 / 9 跳过 / 1 既有失败（`app_version_test.dart`，与本次无关）。未加 widget 测试：重试判定逻辑简单，且解析页在测试环境缺 `InAppWebViewPlatform` 实现、进不了 loading 阶段，强行测需引入 platform mock，超出本次范围。待真机 adb 复测：首轮失败后自动重载页面并显示「重试中 1/1」，第二轮命中出卡片、再失败才显示失败页。

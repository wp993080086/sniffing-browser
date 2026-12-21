> 记录路径：.agents/logs/reviews/20261218/longpress-context-menus.md

# 评审：长按三场景菜单

- 日期：2026-12-18
- 任务：review 长按文本/图片/视频卡片菜单修复
- 内容：
  - 根因成立：flutter_inappwebview 的 `InAppWebView` 构造函数无条件 `setOnLongClickListener`，原生文本选择/上下文菜单不可靠；纯文本必须由应用侧补菜单。
  - 分类逻辑：文本仅在非卡片/非链接场景命中，避免误伤文章正文；图片优先图片直链；视频卡片兼容有 `<a>`、有 `<video>`、以及 A 站 `li[resource-id]` 三种结构。
  - 菜单动作：图片保存复用下载队列与现有 toast 约定；视频后台打开复用 `openInBackground`；文本选择弹窗用 `SelectableText`，复制全文只取命中块级元素文本，范围明确。
  - 清理：临时 `sb_diag`/CHAIN/HTML 诊断与 `onLongPressHitTestResult` 已移除，无残留调试代码。
  - 已知边界：`<video controls>` 的原生控件层在真机上可能不向页面派发 touchstart（需长按卡片封面/标题，符合「视频卡片」场景）；桌面右键文本也走同一文本菜单，属行为统一。
- 结果：通过；release APK 已装机待真人复测 A 站视频卡片菜单与复制全文。

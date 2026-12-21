> 记录路径：.agents/logs/plans/20261218/settings-copy-tab-badge-link-menu.md

# 设置文案 + 页签角标 + 长按链接菜单

- 日期：2026-12-18
- 任务：改「下载完成后」文案、页签按钮显示窗口数角标、长按网页链接弹出操作菜单

## 执行计划

1. 改文案：`AfterDownload.label` 的 toMp4 / toMp3 改为「智能识别转为 MP4 / MP3」
   - 验证：搜索确认只改设置项文案，不动 TranscodeKind.label（转码页标签）
2. 页签角标：`_TabsButton` 给 `_BarButton` 传 `count: tabCount`
   - 验证：tabCount 不含常驻起始页；复用现有角标样式（右上角，与下载按钮一致）
3. 长按菜单：
   - `_pagePatch` 加 `contextmenu` 监听，命中 `<a>` 绝对 http(s) 链接时阻止默认并回传 URL
   - Dart 注册 `sb_context_link` handler，弹出底部抽屉：新标签页打开 / 后台新标签页打开 / 复制链接
   - 验证：三个动作分别调用 `openInNewTab` / `openInBackground` / `Clipboard.setData`
4. 逐项执行后写 changes / reviews 日志，`flutter analyze` 静态检查

## 假设

- 用户已被告知现有角标在右上角，仍选择加角标 → 复用统一样式，不新增位置参数
- 长按只处理 `<a>` 链接（与现有 click 拦截保持一致），不扩展到 `<video>` 元素
- 第 4 条（网页视频全屏播放器）本轮只做评估，不实现

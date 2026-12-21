> 记录路径：.agents/logs/reviews/20261218/settings-copy-tab-badge-link-menu.md

# Review：设置文案 + 页签角标 + 长按链接菜单

- 日期：2026-12-18
- 任务：审查本轮三处改动的正确性与边界

## Review 结论

1. **文案**：只改 UI label，不改 enum 值 / 序列化名（`toMp4`、`toMp3` 持久化 key 不变），
   老用户 settings.json 不受影响。测试里的「转为 MP4」只是测试名，断言的是枚举行为，不受影响。
2. **角标**：传 `count` 给通用 `_BarButton`，零新增样式代码；`tabCount` 排除 pinned 起始页，
   语义正确。count 为 0 时不显示角标（`_BarButton` 内 `badge > 0` 判断），符合预期。
3. **长按菜单**：
   - contextmenu 与现有 click 拦截是独立事件，不会误伤普通 `<a>` 点击导航。
   - 只拦 `<a>`、只认 http(s)，图片 / 文字长按仍走系统菜单，边界收敛。
   - handler 回调用 `unawaited`，不阻塞 JS 桥；`_showLinkMenu` 返回后校验 `mounted`，
     避免抽屉关闭期间页面被销毁后使用 context。
   - 三个动作都复用现成 `TabManager` / `Clipboard` 能力，无新依赖。
   - 边界提示：只识别 `<a>` 链接。若某站视频是 `<video>` + JS 点击、外层无 `<a>` 包裹，
     长按不会命中（与现有 click 拦截「点击开新页签」的实现限制一致）。此点已如实告知用户。

## 待办

- 真机 adb 验证长按弹菜单、角标显示。
- 第 4 条（网页视频全屏 + 接管操控器）本轮仅评估，未实现。

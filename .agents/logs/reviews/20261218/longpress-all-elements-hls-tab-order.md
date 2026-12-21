> 记录路径：.agents/logs/reviews/20261218/longpress-all-elements-hls-tab-order.md

# 评审：长按兼容多元素 + HLS tab 顺序

- 日期：2026-12-18
- 任务：review 本轮长按实现与 tab 顺序改动
- 内容：
  - 根因判断正确：真机长按走 WebView 原生 ActionMode，JS contextmenu 不派发；改 touch 计时 + 关原生菜单是对症解。
  - 覆盖元素：`<a>` 标题链接、`img`、`video`、`source`（含 data-src / currentSrc），向上遍历命中祖先元素；符合用户「标题/图片/视频」诉求，复制的是资源直链（用户确认）。
  - 误触防护：位移阈值 12px 取消长按；长按后 600ms 内的补发 click 被吞；Dart 侧同链接 600ms 去重，避免双菜单。
  - 差异检查：`dart format` 对 `webview_host.dart` 无改动；`resource_panel.dart` 头部原有格式差异已还原，只保留 tab 顺序一行调整。
  - 静态分析零 issue；相关测试 23 项全过。
  - 残留边界（未改，说明理由）：
    - 纯文字（不在 a/img/video 内）长按无可用 URL，不弹菜单——符合预期，无链接可开/复制。
    - `disableContextMenu` 关掉移动端点选/复制文本的系统菜单，是用户确认可接受的取舍。
    - 视频直链取 `currentSrc`，若站点用 blob/mse 且 src 非 http(s) 则不会命中；与现有嗅探链路限制一致。
- 结果：通过；待真机验证长按三元素菜单、HLS tab 新顺序、以及长按后不会误开链接。

## 补评：真机调试后二次修复

- 推翻上一版根因判断：脚本注入正常（patch 标记存在）、capture 探针能拿到 `<a>`；真正问题是 touch 监听在冒泡阶段被华为 WebView 的系统选择覆盖层拦掉，`e.target` 变为覆盖 DIV，导致取不到 URL、定时器不启动。
- 修复得当：四个 touch 监听改 capture；touchstart 用 `elementFromPoint(坐标)` 取真实元素并 `resolveUrl(hit) || resolveUrl(e.target)` 兜底；新增原生 `onLongPressHitTestResult` 回调拿 `extra` 作链接/图片最可靠入口，视频仍走 JS。三重保障互为补充。
- 去重链完整：JS 侧 `__sbLongPressAt` 吞补发 click、Dart 侧同 URL 600ms 去重，避免原生回调 + JS touch 双报到弹两层菜单。
- 验证充分：handler→抽屉链路用直接调用验证通过；三元素用合成 touchstart 确定性验证均弹菜单且拿到直链。adb 手势时序错乱是工具局限，非代码问题。
- 已知限制（未改，说明理由）：
  - 真人手指长按无法由 agent 用 adb 复现，需用户最终确认。
  - 原生回调拿不到视频类型，视频长按完全依赖 JS 路径；若站点用 blob/mse 则取不到直链，与嗅探链路限制一致。
- 结果：通过；仅差用户真人手指长按确认。

## 复评：真人长按实测后的定向修复

- 前几轮的失败根因在真机日志下才暴露：adb 手势时序（down/up 压缩到 1ms）与真人完全不同，导致"合成事件验证通过"是假象；华为 WebView 的长按增强吞掉了 View 级原生回调。
- 修复对症且简洁：
  - 恢复系统原生长按菜单解决纯文字复制（回归修复）+ 无地址元素兜底——这是用户明确取舍（优先文字可复制、接受链接处可能双菜单）。
  - 长按判定从「位移+时长」简化为「纯时长」，避开华为 touchmove 坐标跳变；代码更短更稳。
  - click 抑制改用标志位而非时间窗，修掉"按住很久松手后误开链接"的隐藏 bug。
  - `data-href`/`data-url` 兜底属低风险增强。
  - 诊断代码已全部移除，无残留。
- 已知限制（未改，说明理由）：
  - 慢速滚动超 500ms 会误判为长按弹菜单——纯时长判定的固有取舍，用户已接受方向。
  - 链接/图片长按可能系统菜单+自定义菜单同时弹——用户明确接受。
  - 非 `<a>`、无 `data-href`、非 img/video 的卡片（A站标题/列表项）取不到 URL，走系统菜单兜底。
- 结果：通过；待用户在澎湃文字、A站视频真人确认。

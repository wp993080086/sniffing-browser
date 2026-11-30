> 记录路径：.agents/logs/changes/20261130/replicate-parse-page.md

# 视频解析页按设计稿复刻（parse.html）

- 日期：2026-11-30
- 任务：按 design/mobile/parse.html 复刻视频解析页
- 内容：
  - lib/features/resolver/presentation/video_resolver_page.dart
    - 输入区改为稿子 `.parse-row` 布局：72px 粘贴框（聚焦品牌描边 + 柔光）在上、全宽品牌渐变解析按钮（zap 图标，按压 scale .96）在下
    - 新增 `_PasteBox`：有内容时右下角浮 28×28 清空钮（`.clear-fab`，按压 scale .85 + fill-2 底）
    - 空态改为稿子 `.empty`：film 图标 52 + 标题 + 两行说明
    - 解析中状态条改为 `.parsing-tip`：brand-1 底 / brand-2 边 / brand-8 文字 / brand-5 spinner；WebView 保持在下方可见（原有约定不变）
    - 结果改为 `.result-card`：108×64 缩略块（有封面用封面、无封面渐变 + film 图标、时长角标 `.dur`）+ 标题 + `.tag.brand` 无水印标签 + 大小 + 整行描边下载按钮（按压 scale .96 + brand-1 底）
    - 多选结果复用 result-card（前置勾选框、卡片可点切换），底部主按钮改设计稿样式
    - 失败态用 alert 图标 + 描边按钮，对齐稿子视觉词汇
    - 新增 `_DesignButton`（primary/outline）、`_ResultCard`、`_Thumb`、`_Tag` 组件；深色模式沿用 scheme 退回
  - 顺手恢复 site_rules_page.dart（dart format 误格式化，与本任务无关）
- 结果：dart format 通过；flutter analyze 零 issue；flutter test +311 ~9 全部通过；等用户确认后提交推送

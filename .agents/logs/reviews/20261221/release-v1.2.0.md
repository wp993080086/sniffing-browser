> 记录路径：.agents/logs/reviews/20261221/release-v1.2.0.md

# v1.2.0 收尾改动 review

- 日期：2026-12-21
- 任务：自查文件名截断、版本号与设计稿同步的一致性。
- 结论：
  - 文件名截断：普通视频/音频前缀仍为 6 字（在 20 字上限内，维持既有行为）；HLS/DASH 后缀标题截到 20 字；按 runes 截断避免 emoji 被切成半个代理对；非法字符清洗与 120 字总长上限保持不变。
  - 版本号：pubspec 与 AppConstants 同为 `1.2.0+1`，`app_version_test` 把关通过；设计稿关于页同步 v1.2.0。
  - 设计稿：tabs 卡片高度 148、标题两行上限与实现一致；新增长按面板的图标配色（purple/violet/green/blue）与实现 `_ActionTone` 对应；index / preview 页数与实际稿件数一致（15 页）。
  - CHANGELOG 覆盖 v1.1.0 之后两笔提交与本次文件名改动，分类准确。
- 结果：无遗留问题；未推送 v1.2.0 tag（推送 tag 会触发 CI 发布，待用户确认）。

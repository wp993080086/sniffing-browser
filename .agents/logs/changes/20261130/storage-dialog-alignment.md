> 记录路径：.agents/logs/changes/20261130/storage-dialog-alignment.md

# 存储管理清理弹窗整体上移

- 日期：2026-11-30
- 任务：用户反馈存储管理两个清理弹窗观感偏下，选择整体上移一点的方案
- 内容：storage_page.dart `_confirm` 的 AlertDialog 加
  `alignment: Alignment(0, -0.1)`（showDialog 默认整屏居中，弹窗底部
  按钮区使视觉重心偏低，微调上移抵消）。仅改此一处，其他页未动。
- 结果：dart format 无变化；flutter analyze 零 issue。

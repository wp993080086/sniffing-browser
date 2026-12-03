> 记录路径：.agents/logs/plans/20261203/hls-master-label.md

# 嗅探列表：按文件名给 HLS 主清单加标签

- 日期：2026-12-03
- 任务：嗅探列表多条 HLS 条目里，标记出疑似 master 主清单，方便识别点哪条能拿到完整视频
- 确认的方案：
  - 「完整」= master 主清单（含所有清晰度，下载时自动选最高变体）
  - 只按 URL 文件名猜，不发网络请求；猜错可接受
  - 只加标签，保留全部条目，不改排序、不合并
- 内容：
  - MediaClassifier 加 `isLikelyMasterPlaylist(url)`：文件名为 master/main/index 且不含分辨率/码率特征
  - ResourceTile 副标题对 HLS 命中项插入「主清单」标签
  - 补纯函数单测 + 卡片渲染测试
- 结果：已按计划落地；`flutter analyze` 零 issue，相关测试 23 项通过，全量仅 `app_version_test.dart` 一项既有失败。详见 `.agents/logs/changes/20261203/hls-master-label.md`

> 记录路径：.agents/logs/changes/20261202/tab-card-and-filename-prefix.md

# 调整：页签卡关闭键贴角 + 标题两行；视频/音频文件名加标题前缀

- 日期：2026-12-02
- 任务：按用户反馈调整多页签卡片布局与下载文件命名

## #1 页签卡片布局

- 根因：关闭键套在卡片 16px 内边距里，视觉上缩在圆角和文字之间（稿子 .close-btn 是 top:2px right:2px 的卡片级绝对定位，不受 padding 影响）
- 修复：tab_switcher.dart 把 padding 从 Container 移到内容层 Positioned.fill 内的 Padding，关闭键改按卡片坐标 top:2 right:2（图标中心距角 18px）；标题 maxLines 1→2 超宽省略

## 追加：预览块缩成图标大小、与标题间距大

- 根因 1：预览块 Container 无宽度，Column crossAxisAlignment.start 下缩到图标 22px 宽（CSS 块级默认撑满，Flutter 不是）
- 根因 2：Spacer 与 Flexible 均为 flex:1，剩余空间对半分——一半成标题下的大空隙，一半把预览块压到 ~30px 高
- 修复：去 Spacer，预览块改 Expanded + width: double.infinity，吃满剩余空间贴到卡底（稿子 56px 定高的偏离已在注释说明）

## #2 视频/音频文件名加来源页标题前缀

- download_queue.dart `fileNameWithPageTitle`：普通视频/音频改为 `${标题前6字}_${原文件名}`（如 `哔哩哔哩_dsdsdsfsaga.mp4`）；HLS/DASH 维持原后缀规则；图片等不加
- 测试：hls_file_name_test.dart 拆分断言（视频/音频前缀 + 前 6 字截断 + 空标题不动 + 图片等不加），6/6 通过

## 验证

- flutter analyze 零 issue；flutter test 全量 313 通过（+9 skipped）

## 追加：下载卡片补按压动效（动效统一）

- 分析：转换页任务卡用 PressableScale(0.98) 有按压反馈；下载页 DownloadTile 只包了 AppCard 没包动效，是列表卡里唯一没有 :active 反馈的
- 修复：DownloadTile 外层包 PressableScale(scale: 0.98)（无 onTap，纯按压反馈，稿子 .dl-card:active scale(.98)）；至此四种列表卡（下载 / 下载库 / 资源 / 转换）动效统一为 0.98
- download_tile_test 12/12 通过

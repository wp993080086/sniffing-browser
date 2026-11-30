> 记录路径：.agents/logs/changes/20261130/replicate-transcode-page.md

# 转换页按设计稿复刻（transcode.html）

- 日期：2026-11-30
- 任务：按 design/mobile/transcode.html 复刻转换任务页
- 内容：
  - lib/features/transcoder/presentation/transcode_page.dart 重写展示层（业务逻辑保留：TranscodeQueue 调度、菜单操作、打开产物）
    - 空态改稿子 `.empty`：swap 图标 52 + 标题 + 说明
    - 新增 `.chips` 过滤行：进行中 / 排队中 / 已完成（计数实时），选中品牌渐变 + 按压阴影，`:active` scale .94
    - `.job-card`：白底圆角 16 + shadow-1，按压 scale .98；完成的任务点卡片直接打开产物
    - 卡片左侧：进行中为渐变环形进度（`.ring`，CustomPaint，track fill-2 + 品牌渐变弧 + 中央百分比），排队 clock(warning)、完成 check-circle(success)、失败 alert(error)、取消 clock(灰)
    - meta 行：`.tag.brand`（转 MP4 / 转 MP3 / 合并）+ 状态 tag（转码中 run / 排队中 wait / 已完成 ok / 失败 err / 已取消 plain）+ 进行中的补充说明
    - `.job-detail`：虚线分隔行（CustomPaint 虚线），进行中显示「输出 扩展名 / 方式 无损转封装|重编码」，完成显示落点文字 + 产物实际大小（读文件），失败显示错误信息；排队/取消无明细行
    - `_Menu` 的更多按钮改稿子 `.more-btn`：32×32 + DesignIcon more + 按压 scale .85
  - 数据限制：稿子的「已用 / 剩余 / 耗时」领域模型没有跟踪字段，未展示（不造假数据）
- 结果：dart format 通过；flutter analyze 零 issue；flutter test +311 ~9 全部通过；待用户确认后提交推送

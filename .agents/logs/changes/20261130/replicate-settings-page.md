> 记录路径：.agents/logs/changes/20261130/replicate-settings-page.md

# 设置页按设计稿复刻（settings.html）

- 日期：2026-11-30
- 任务：按 design/mobile/settings.html 复刻设置页（含「下载完成后」弹窗与问号 Tooltip）
- 内容：
  - lib/features/settings/presentation/settings_page.dart 重写展示层（保留全部业务逻辑：导航、并发/续传/代理落盘、AfterDownload 选择）
    - 分组改稿子 `.group`：白底圆角 16 卡 + 行间 64px 缩进分隔线；`.sec-label` 品牌色小标题
    - `.row`：36×36 彩色图标块（purple/blue/violet/green/orange 五色，边框图标色 22%）+ 标题 14 + 描述 11 + chevron；按压只垫 fill-1 不缩放
    - 问号 Tooltip（`.q-wrap/.tip`）：点击浮出深色气泡（Overlay + LayerLink 定位、带小箭头），点气泡外收起；文案取稿子原文
    - 分片并发：Slider 改稿子 `.stepper`（28×28 − / ＋ 按钮，按下 scale .88 + brand-1 底，品牌色数字），点按即落盘
    - 续传开关改稿子 `.switch`：44×26 轨道 + 20 圆钮，选中品牌渐变，AnimatedAlign 弹性位移
    - 代理输入改稿子 `.proxy-card`：1.5px 描边多行卡，聚焦品牌描边 + 柔光，「保存」钮悬浮右下角（按下 scale .95 + brand-1 底）；placeholder 换稿子文案，环境变量提示保留
    - 「下载完成后」弹窗改稿子 `.dialog`：圆角 20、fill-1 底、居中标题、选项行 fill-2 按压态、选中行尾 check 图标、整行描边「关闭」钮、遮罩 rgba(23,24,43,.5)
  - assets/icons/help.svg 新增（稿子 i-help 符号），目录级资产声明无需改 pubspec
- 结果：dart format 通过；flutter analyze 零 issue；flutter test +311 ~9 全部通过；待用户确认后提交推送

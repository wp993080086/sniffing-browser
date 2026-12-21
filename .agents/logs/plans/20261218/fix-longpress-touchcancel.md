> 记录路径：.agents/logs/plans/20261218/fix-longpress-touchcancel.md

# 长按菜单：绕开华为 WebView touchcancel 并修正卡片链接解析

- 日期：2026-12-18
- 任务：修复真机长按三情景——按住不动不弹、挪动/滑动误弹、A 站视频卡片打开成图片

- 内容：
  - 根因（真机日志证实）：华为 WebView 长按约 280ms 派发 `touchcancel` 接管手势，
    后续 touch 事件不可靠；旧代码在 touchend 回看 held，且把 moves>0 当长按条件，
    于是「按住不动」到不了阈值、「挪一下/滑动」反而触发。
  - 计划步骤：
    1. 长按改为 touchstart 启动独立定时器（500ms），位移超阈值才取消；
       touchend 只在 held<200ms（轻点）时取消。定时器不依赖后续 touch 事件。
    2. resolveUrl：IMG 往上找 `<a>` 时，遇到无有效 href 的 `<a>` 不再 break，
       继续往外找，避免退回封面图直链。
    3. 构建 release APK、adb 装机，核对长按链路与 A 站卡片解析。
    4. 验证通过后清理诊断日志。

- 结果：待验证

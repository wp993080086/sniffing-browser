> 记录路径：.agents/logs/plans/20261203/resolver-hidden-webview.md

# 视频解析页：隐藏 WebView + 全屏解析动画

- 日期：2026-12-03
- 任务：解析中不再在底部展示占满空间的抖音网页，改为屏幕外 WebView 跑 hook + 前台解析动画
- 内容：
  - WebView 用负坐标移出可见区，但保留在 widget 树中且有真实尺寸，注入脚本照常执行
  - 前台 Expanded 区域居中显示品牌色呼吸进度环 + 文案，替换原顶部提示条
  - AnimatedSwitcher 做 loading→done/failed 淡入淡出 + 轻微缩放过渡，避免"突然消失"
  - WebView 改为需手势才播放，避免隐藏后后台页面自动播放出声
  - 更新类注释说明取舍；补 widget 测试
- 结果：已按计划落地；`flutter analyze` 零 issue，全量测试仅 `app_version_test.dart` 一项既有失败。详见 `.agents/logs/changes/20261203/resolver-hidden-webview.md`

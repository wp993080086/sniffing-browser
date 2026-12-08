> 记录路径：.agents/logs/changes/20261207/sync-design-to-v1.1.0.md

# 设计稿同步到 v1.1.0

- 日期：2026-12-07
- 任务：把 design/ 下停留在 v1.0.0 的设计稿同步到当前实现。

## 改动文件与原因

- `design/browser.html`：删除引擎下拉与 engine-note（实现已移到设置页）；快捷入口 3→4 加「常用网址」；补底部免责声明；盾牌 aria-label 改脚本跳转隔离。
- `design/sniff.html`：选中 chip 去掉对勾，末项「其他」改「HLS 流」，与实现一致。
- `design/settings.html`：两个手机状态都补「浏览器 → 搜索引擎」「下载 → 过滤小资源（含 MB/KB 输入）」「关于（仓库/版本/作者）」。
- `design/common-sites.html`（新增）：分组清单 + 右侧锚点 + 海外标记，图标直接引用 assets/icons/sites/ 下的真实 SVG。
- `design/desktop.html`（新增）：宽屏右侧 420dp 抽屉、点 X 关窗确认弹窗、托盘恢复说明。
- `design/dark.html`（新增）：深色首页；`design/base.css` 加 `[data-theme="dark"]` 语义变量覆盖；`design/standard.html` 补深色色板。
- `design/index.html`：补常用网址 / 深色首页入口，桌面端去掉「待产出」。
- `README.md`：文档表指向 design/ 并标注 v1.1.0 以 HTML 稿为准；截图改为历史留档说明。

## 结果

- Edge headless 渲染各页正常；设置页需等待 rise 动画完成。
- 截图重制受环境限制（无 adb 设备 / 无浏览器自动化库），已向用户确认是渲染图替代、标注历史还是用户自行重截。

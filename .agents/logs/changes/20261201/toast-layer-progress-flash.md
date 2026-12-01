# 下载提示层级 / 暂停后进度动画 / 二级页转场闪烁

- 日期：2026-12-01
- 任务：修复三项交互问题
- 内容：
  1. 抽屉里点 HLS 下载无提示：SnackBar 渲染在 Scaffold 层，被根路由的模态抽屉整个盖住；download_action 新增 _overlayToast（根 Overlay 深色胶囊），下载入队与探测提示改用它
  2. 暂停/取消后进度条仍跑动画：value 三元里未覆盖的状态传 null = 不确定动画；改为一律传 task.progress.value（确定值，冻结在当前进度）
  3. 多页签时打开二级页内容闪现：平台视图在转场动画期间从转场层底下闪出；BrowserPage 的 IndexedStack 包 Offstage(offstage: !routeIsCurrent)，转场中挂起绘制，返回恢复，state 不丢
- 结果：flutter analyze 零 issue；APK 已重新打包待真机验证

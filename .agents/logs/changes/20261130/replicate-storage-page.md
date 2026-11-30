> 记录路径：.agents/logs/changes/20261130/replicate-storage-page.md

# 存储管理页按设计稿复刻（storage.html）

- 日期：2026-11-30
- 任务：按 design/mobile/storage.html 复刻存储管理页
- 内容：
  - lib/features/settings/presentation/storage_page.dart 重写展示层（扫描/清理/确认逻辑保留）
    - `.usage-card`：品牌渐变浅底（两层 8%）+ brand-2 边框圆角 16，26px 品牌色总占用 + 11px 说明 + 四行 `.usage-row` 明细（下载/转换产物、断点缓存 .part、无主文件、临时分片），行间淡品牌色分隔线（rgba(117,121,255,.14)），右侧数值 13/600 品牌色 + 10px 小注
    - `.group` 清理卡：两行 `.row`（purple broom 清理临时分片 / red trash 清理无主文件），按压垫 fill-1；无可清理项或清理中整行压暗禁用
    - 顶栏右侧刷新改稿子 icon-btn：38×38 refresh 图标，按下 scale .9 + fill-2 底
    - 底部说明改稿子 `.bottom-note`：私有目录路径加粗（text-2），两行提示 11px/1.8 行高
    - 「清理期间如果有新下载开始…」运营性警告保留（稿子没有，是真实风险提示）
- 结果：dart format 通过；flutter analyze 零 issue；flutter test +311 ~9 全部通过（log_view_page_test 首次因 Windows 临时文件占用抖动失败，重跑通过，与改动无关）；待用户确认后提交推送

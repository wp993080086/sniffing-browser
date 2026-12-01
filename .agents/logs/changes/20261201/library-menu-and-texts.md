# 下载页菜单样式 / 字号文案可读性 / 转换页空态换行

- 日期：2026-12-01
- 任务：修复下载页与转换页三项视觉问题
- 内容：
  1. 更多菜单：library_page 与 download_tile 两处 PopupMenuButton 统一为稿子 .engine-menu 样式（白底/深色 surface 描边、圆角 12、13px 字、38px 行高，公共 _menuAction）
  2. 「已下载 X MB」文案：颜色从 scheme.outline 改为 onSurfaceVariant（outline 与卡片底对比度不足）
  3. 转换页空态描述：手动断行「⋮\n选择『转为 MP3 / 转为 MP4』」两行排版
- 结果：flutter analyze 零 issue；APK 已重新打包待真机验证

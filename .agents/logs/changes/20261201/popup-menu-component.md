# 弹出菜单抽公共组件 AppMenuButton

- 日期：2026-12-01
- 任务：全站 5 处 PopupMenuButton 的稿子样式（.engine-menu/.engine-item）抽公共组件
- 内容：
  - 新增 core/theme/popup_menu.dart：AppMenuButton（白底描边/圆角 12/阴影 8 的菜单壳，透传 child/icon/constraints/tooltip/position）+ appMenuItem（13px 字/38px 行高/8px 圆角，selected 非 null 渲染选中态 brand-1 底+勾）
  - 替换 5 处：browser_header 引擎菜单（选中态）、diagnostics _MenuIconButton（壳+item）、library_page、download_tile（含 18px 触发图标）、transcode_page（原本默认样式，顺带统一）
  - 删除 library_page/download_tile 的本地 _menuAction 副本与 diagnostics 手抄样式
- 结果：flutter analyze 零 issue；全量测试唯一失败为既有竞态抖动（dash_mpd 单跑通过）；待真机验证菜单观感

# 设置页存储/代理互换 + 键视口方案修正

- 日期：2026-11-30
- 任务：修复「输入框又被遮挡」，并按用户要求把存储和代理互换位置
- 内容：
  - 遮挡根因：resizeToAvoidBottomInset: true 时 Scaffold 给 body 套 MediaQuery.removeViewInsets，_ProxyCard 里读到的键盘高度恒为 0，跟随逻辑从未触发
  - 修正：恢复 resizeToAvoidBottomInset: false（body 能拿到真实 inset）；键盘高度由列表末尾新增的 _BottomInsetSpacer（40 + inset）填充，inset 订阅收在这个 6 行小组件里——每帧只重建它和代理卡，不掉帧；_ProxyCard 跟随逻辑保留
  - 分组顺序互换：网络 → 下载 → 代理 → 存储 → 排查（原为 存储 → 代理），代理卡上移远离屏幕底部
- 结果：flutter analyze 无问题；APK 已重新打包，待真机验证

> 记录路径：.agents/logs/changes/20261208/design-preview-tweaks.md

# 总览分区合并 / 历史·收藏对齐行式稿 / 空态图标主题色

- 日期：2026-12-08
- 任务：三项 UI 修正——index 分区合并一行、历史/收藏页对齐 misc.html 行式样式、下载页空态图标改主题色并同步设计稿
- 内容：
  1. index.html：「总览」「设计标准」两个分区合并为一行两磁贴（sec-label「总览 / 设计标准」）
  2. history_page / bookmark_page：条目从任务卡（AppCard + 44 图标块）改为 misc.html `.entry` 行式——34×34 fill-2 灰底图标块 + 16 globe、标题 13 / meta 10、行高 14、按压 .985、条目间 1px 分隔线（left 46 起，date-label 后第一条与收藏首条不画，分隔线在 PressableScale 外不参与缩放）；收藏星标改 34 圆形透明底、17 实心星；列表 padding 顶 8；删除 AppCard / FileIcon 引用
  3. 空态图标浅 → 主题色：base.css `.empty svg.big` brand-4 → brand-6（全部稿子空态统一）；EmptyHint 同步 brand6；download_page._Empty 整个换成 EmptyHint（52 主题色 icon + 副文案「下载完成的任务会出现在这里」，与稿子新空态帧一致）
  4. download-tasks.html：新增「浅色 · 空态」帧（i-download symbol 主题色 + 标题 + 副文案），与 App 空态一一对应
- 结果：analyze 零 issue；全量测试 368 通过 9 跳过

## 追加：page-title 精简 + desktop.html 删除

- 15 个稿件的 page-title 简化为仅标题（去掉「移动端设计稿 ·」「布局对照 xxx.jpg」等修饰）
- 纠正上轮误判：desktop.html 文件实际存在（此前误以为不存在才删了 index 磁贴），按用户「desktop 相关删掉」指示删除文件本体；全目录已无 desktop 引用

## 追加：用户纠正 #2 方向——改稿对齐代码，非改代码对齐稿

- git checkout 回滚 history_page / bookmark_page 到已提交的任务卡实现（AppCard + 44 FileIcon + 36 星标钮）
- misc.html 重写对齐实现：.entry 改卡片规格（白底 1px border radius-lg shadow-1 padding 16、卡间 12）、.e-icon 44×44 radius-md brand-1 底 + 21 brand-5 图标 + 22% 边框、标题 14 / meta 11（间距 10）、按压 .98、.e-star 36 方形 fill-2 底 radius-md + 19 实心星 brand-6；移除失效的 .on 类
- empty_hint brand6 保留（属 #3 空态主题色）
- 结果：analyze 零 issue；回滚文件为已验证状态

## 追加：删除 frame-label 帧标签

- 用户要求设计稿每页只留标题：批量删除 15 个稿件共 28 处 frame-label 行（含「起始页 · 四个快捷入口」等），PowerShell 按行过滤保持 UTF-8 无 BOM
- base.css 清理死样式 .frame-label / .dot 两条规则
- 验证：frame-label / dot 全目录零残留；中文编码完好；page-title 不受影响

## 追加：常用网址锚点间隔 + 全局细滚动条 + 设置稿对齐实现

- common-sites.html：右侧锚点对齐实现 _GroupAnchor——每个锚点包 36×34 点击容器（.anchor）+ 18px 图标，间隔由 24 变 40
- base.css：新增全局细滚动条（4px 圆角细条，浏览器默认 ~16px 太粗）
- settings.html 对齐 settings_page.dart（用户指示改稿对齐代码）：
  1. 弹窗选中项 .dlg-item.on（文字 w600 brand-6），「下载完成后」与新增「搜索引擎」两弹窗帧应用
  2. 新增搜索引擎弹窗帧（百度/搜狗/360/必应，实现 _SearchEngineDialog）
  3. 弹窗帧里 brand-1 高亮行示意还原普通行（实现注释明确不搬该画法）
  4. 过滤小资源：输入框满宽 40 高 + 单个 KB/MB 切换钮（实现 _SizeInput 是单按钮 toggle，非双按钮）
  5. 关于卡改 label 左 56 / value 右 12px text3（实现 _AboutRow）
  6. 代理卡下补环境变量提示行（实现 _Hint）
- 结果：均为设计稿侧修改，Dart 无改动

## 追加：preview 总览底部截断修复

- 根因：稿件页面 body 有 48px 顶距 + page-title，手机壳被顶下去约 90px，而 preview iframe 高度恰为 844 → 每格手机壳底部被裁
- 方案：新增 design/embed.js（检测 ?embed=1 给 html 加 .embed 类，head 内执行防闪烁）；base.css 增加 html.embed 规则（body padding 0 / display block、page-title 隐藏）；16 个稿件 head 插入 embed.js；preview 14 个 iframe 全部带 ?embed=1 加载
- 过程失误：preview 替换时误吞闭合引号（iframe src 与 meta href），已修复并 grep 验证 29 处形态正确、零残留
- 效果：每格只露完整手机壳（844 高不再被裁）；多帧稿显示第一帧，点 meta 链接进原稿看全部帧

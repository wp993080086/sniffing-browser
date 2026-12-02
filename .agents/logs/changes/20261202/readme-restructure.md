> 记录路径：.agents/logs/changes/20261202/readme-restructure.md

# README 重构：项目介绍化，技术细节拆到 docs

- 日期：2026-12-02
- 任务：README 改为项目介绍（功能 + 使用 + 技术栈），功能截图取自设计稿，技术实现内容拆出
- 内容：
  1. 截图：design/mobile/*.html 注入 CSS（只留指定 frame + 左对齐）→ Chrome headless 截图 → ffmpeg crop(406x876) + q:v 4 压成 jpg，共 8 张到 docs/screenshot/（home/tabs/sniff/downloads/library/transcode/parse/settings，各 20~50KB）。坑：Chrome 窗口最小宽 ~516px 导致内容居中偏移裁切，用 516 视口 + 左对齐 + crop 解决；下载库/转换/解析页取第 2 个 frame（有值状态）
  2. 新建 docs/technical-notes.md：承接 README 原文搬运的运行构建、验证脚本、嗅探通道分叉、FFmpeg、Android 原生、日志排查、目录、已知限制、Windows 崩溃记录
  3. 重写 README.md：简介 + 功能分节（8 张配图）+ 使用步骤 + 技术栈 + 文档表 + 运行 + 状态；删去已实现大表（信息并入功能介绍）与技术细节段落
- 结果：README 315 行 → 145 行；截图渲染已抽查（下载页徽章完整、库/转换有值态）；临时文件已清理

## 追加：LOGO / LICENSE / 作者栏

- 用户指出首段 banner 误用 home.jpg（与浏览器节重复）→ 改为 LOGO：拷 mipmap-xxxhdpi/ic_launcher.png 到 docs/screenshot/logo.png 置顶 96px
- 仓库无开源协议 → 用户选 MIT，创建 LICENSE（版权行：鹏多多、GLM-5.3-Flash、Hy4-flash）
- README 文末新增「作者」「协议」两节；功能→使用→技术栈→文档→运行→状态主顺序保留

## 追加：功能列表补「首页」小节

- 起始页从「浏览器与多页签」拆出独立成节（LOGO + 搜索框 + 引擎切换 + 三快捷入口 + 新开页签行为），配 home.jpg 单图；浏览器节只留 tabs.jpg

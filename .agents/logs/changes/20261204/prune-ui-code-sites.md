> 记录路径：.agents/logs/changes/20261204/prune-ui-code-sites.md

# 再清理 UI 设计 / 生成器 / 代码 / 图片转换 / 前端类站点

- 日期：2026-12-04
- 任务：用户要求「UI 设计的、各种生成器、代码相关、图片转换、前端，都删了」。
- 删除口径（AskUserQuestion 二次确认）：
  - 范围选「仅清理导入站点」：不删 GitHub、Gitee、MDN、npm、华为开发者论坛、掘金、CSDN、阿里云开发者社区、力扣、腾讯云、Stack Overflow 等常用开发站。
  - 边界站点只多选「下载工具」，即删 M3U8下载器、Video 免费下载。
  - 保留灵感素材站（Dribbble、花瓣、GIPHY、500px、Unsplash、插图搜索等）、内容平台（微信公众平台、CSDN、头条号、稀土掘金大模型子站）、4 个 AI 排行站（arktoken.net / artificialanalysis.ai / lmarena.ai / openrouter.ai）。
- 内容：基于当前文件逐行精确删除 64 条 `_Site`：
  - 设计创意 36 条：圆角生成器、形状生成、水滴生成、代码图生成、创客贴、css布局大全、CSS Gradient渐变生成、冷熊简历、Ezgif、星系生成器、浪花生成、图标工场、jQuery插件库、蓝湖、Lunicode 字符画、MasterGo、MD2Card-MD转图片、摹客RP、墨刀、Notion 风格头像制作、Oimo 海浪特效、Text to ASCII、头像生成、稿定 PS 助理、在线印章生成器、滚动条生成、阴影生成、背景生成、元数据徽章、Spline、条纹生成、Studio 建站、词云图在线生成、Codrops 创意特效、Uiverse CSS 特效、渐变色。
  - 知识 & 学习 12 条：Hello 算法、前端面试系列、Flutter 实战、Dart演练场、印记中文前端文档、Dart语言和Flutter、前端小课、前端路上、JavaScript Rising Stars、Smashing Magazine、TypeScript、w3cways 前端导航。
  - 开发工具 & 技术 14 条：网易云信文档、BootCDN、EdgeOne CDN、FFmpeg、云效 Flow、Zion无代码开发平台、jsDelivr、Apache Kafka、npm 镜像、Gradle 包、Staticfile CDN、Transform Tools、UNPKG、Vercel。
  - 影音娱乐 2 条：M3U8下载器、Video 免费下载。
- 结果：
  - 删除前实际 184 条（此前日志记的 204 与当前文件不符，疑似之间另有手工删除；本次以前实际文件为准），删除后 120 条；13 组结构完好，无空组，无重复 URL。
  - 各组：搜索4 / 资讯8 / 邮箱5 / 购物7 / 社交社区18 / 知识&学习10 / 开发工具17 / 设计创意13 / 实用工具3 / 影音18 / 云盘&文档7 / AI5 / 杂物5。
  - `dart format --output=none --set-exit-if-changed` 零改动；重复 URL 检查通过。
- 待办：真机复测列表长度与锚点定位；确认无误后按语义提交并推送。

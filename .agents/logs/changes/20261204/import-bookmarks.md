> 记录路径：.agents/logs/changes/20261204/import-bookmarks.md

# 导入浏览器书签进常用网址

- 日期：2026-12-04
- 任务：把 `assets/favorites_2026_12_4.html`（Chrome 书签导出，549 条）里的稳定站点首页并入常用网址；境外站点卡片打「海外」标签；不新建分类，归入现有组，放不进去的进「杂物」。
- 内容：
  - 解析书签：按 DL/H3 层级还原分组，剥离 base64 ICON，提取 549 条（名称/URL/文件夹）。
  - 筛选规则（用户确认）：只收稳定站点首页；剔除文章 deep link、带 sid/session 的临时 URL、内网 IP、测试服/正式服后台、VPN 落地域名、成人站、内部系统（前公司/趣米分组）、非 http 协议。
  - 归一到 `https://host/` 后按域名去重；同源镜像（www4.bing.com / cloudflare.com / gemini.google）与现有 61 站点一并剔除；保留现有 61 站点不覆盖。
  - 最终 386 个站点：原 61 + 新 325，分 9 组（新增「杂物」用 `sites/anchor-misc.svg`）；海外标记 153 个（含现有清单里的 Google/YouTube/Gmail/Outlook/Coursera/Amazon 等）。
  - `_Site` 加 `overseas` 字段；`_SiteTile` 站名右侧、箭头前渲染「海外」小标签——浅色 `AppColors.infoBg` + `info`，深色 `scheme.surfaceContainerHighest` + `darkInfo`。
  - 名称清洗：按 `|`/`:`/`-` 取品牌主名，超长在空格处截断，避免拦腰切断英文单词。
- 结果：
  - `flutter analyze` 零 issue；`flutter build apk --release` 成功（106.4MB）。
  - 脚本核对：原 61 站点全部保留、386 URL 无重复、9 分组、海外 153。
  - 待真机复测：列表滚动性能（单页 386 条）、锚点定位、海外标签深浅色对比。
- 备注：`assets/favorites_2026_12_4.html` 是用户放入的源数据，未纳入提交。

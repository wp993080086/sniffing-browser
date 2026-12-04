> 记录路径：.agents/logs/changes/20261204/add-wallpaper-photo-sites.md

# 修正CSDN/ITDOG/Reddit + 新增壁纸摄影分组站点

- 日期：2026-12-04
- 任务：用户确认「1 按建议改、4 按建议改、5 按建议改；2/3/6/7 先不管」，并把一批壁纸/摄影网站归入「壁纸摄影」。
- 内容：
  - CSDN 两条同名：`mp.csdn.net` 改名「CSDN 博客」，`www.csdn.net` 改名「CSDN 官网」，URL 不动。
  - ITDOG（`itdog.cn`）`overseas` 从 `true` 改为 `false`。
  - Reddit 从 `https://www.reddit.com/t/software_and_apps/` 改为首页 `https://www.reddit.com/`。
  - 用户手动把分组「设计创意」改名为「壁纸 & 摄影」，本次按该名称继续扩充，未强行改回。
  - 新增 19 个站点，加上原有 500px / Unsplash 更名后仍在组内、GIPHY / 花瓣网保留，分组 4 → 23：
    - 国内壁纸：极简壁纸、彼岸图网、彼岸桌面、故宫壁纸、喵喵图库、360 壁纸官网、图虫。
    - 国内摄影：米拍、CNU 视觉联盟、LOFTER、Galleryee 光场、蜂鸟网影像；原「500像素 - 摄影作品」更名「500px 中国版」。
    - 海外：Pixabay、Pexels、Unsplash（原「图片搜索-壁纸」更名）、Wallpaper Abyss、Behance、1x.com、Pixieset、Flickr。
  - 去重处理：用户列表里「图虫 /explore/」与「图虫社区」合并为首页 `https://tuchong.com`；Pixabay/Pexels/Unsplash 在壁纸与摄影段落重复出现，只保留一条；「Pexels / Unsplash」文字段落无独立 URL，不新增。
  - 「故宫壁纸」按用户给的官方页面 `https://www.dpm.org.cn/lights/royal.html` 写入，未强行归一到站首页。
- 结果：
  - 11 组 112 站点，无重复 URL / 无重复名称，海外标记 38；各组：搜索4/资讯8/邮箱4/购物7/社区平台13/知识学习9/开发技术9/壁纸摄影23/影音16/云盘文档5/杂物14。
  - `dart format --output=none --set-exit-if-changed` 零改动；`flutter analyze` 零 issue。
- 追加：用户指出新站点缺少中文短描述，已按「名称 - 短描述」格式补齐 20 条（Pixieset 原本已是「Pixieset - 人像婚纱」，保持不变；GIPHY 原有描述不变；花瓣网为原有站点，未改）。
- 用户手动把 Pixieset 链接改成 `https://pixieset.com/example/`，本次原样保留，未归一到首页；需用户确认是否有意用该示例页。
- 校验：112 站点、无重复 URL/名称，壁纸摄影组 23 条仅花瓣网无短描述（原有站点）；format 零改动，analyze 零 issue。
- 待办：真机复测锚点（11 个图标，anchor-misc 仍重复用于壁纸摄影/杂物）；确认 Pixieset 链接；确认无误后提交推送。

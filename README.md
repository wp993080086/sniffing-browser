<p align="center"><img src="docs/screenshot/logo.png" width="128"></p>

# Sniffing Browser（嗅探浏览器）

跨端媒体嗅探浏览器。打开网页，自动捕获页面里的图片、音频、视频、HLS 与 DASH资源，支持下载、转码、下载库管理与导出到系统相册 / 音乐。

目标平台：**Android、Windows**（HarmonyOS NEXT 规划中）。一套 Flutter/Dart 代码。
Windows 已做桌面端适配：宽屏嗅探走右侧抽屉，点窗口 X 可选择最小化到托盘或退出。

## 功能

### 首页（起始页）

应用打开即达的常驻起始页：品牌 LOGO、大搜索框，下方是**常用网址**、历史记录、
收藏夹、视频解析入口。常用网址按搜索 / 资讯 / 邮箱 / 购物 / 社区 / 学习等分组，
右侧锚点可快速跳转，境外站点带「海外」标记。搜索引擎（百度 / 搜狗 / 360 / 必应）
在**设置页**切换。起始页关不掉、不占页签数；在这里输入地址会**新开页签**而不是
就地跳转，关光网页面也会落回这里。

<p align="center"><img src="docs/screenshot/home.jpg" width="200"></p>

### 浏览器与多页签

两层顶栏：前进后退 / 地址栏 / 刷新（加载中变停止），页签、下载、诊断入口。
每个页签独立 WebView（同时最多 4 个，超出按最久未用回收）。返回键由原生接管：
首页首次提示、再按一次最小化到后台；子页面与网页后退逐层返回。

<p align="center"><img src="docs/screenshot/tabs.jpg" width="200"></p>

### 媒体嗅探

浏览页面时自动捕获媒体资源，右下角悬浮球进入资源面板：按类型分组筛选、缩略图
（图片 + 视频首帧）、文件名 / 大小展示、一键入队。点资源先预览（看大图 / 试听试看），
下之前先确认是不是要的那个。嗅探到的请求会缓存 Referer / Cookie 等头，下载时补全，
应对防盗链站点；缩略图与预览也会带上 WebView Cookie，并对懒加载大图做 DOM 兜底补抓。
Windows 宽屏下资源面板改为右侧抽屉，移动端仍是底部抽屉。

<p align="center"><img src="docs/screenshot/sniff.jpg" width="200"></p>

### 下载

普通文件并发 3、断点续传（Range）、断网自动等待并递增重试；HLS / DASH 流媒体
自动解析清单，下载前可选清晰度、音轨、字幕轨，分片并发下载后无损合并。
下载页实时展示进度 / 速度 / 状态（下载中、等待网络、失败原因），未完成的任务重启后
自动续传。Android 下载期间挂前台服务保活，锁屏照常下载。

<p align="center"><img src="docs/screenshot/downloads.jpg" width="200"></p>

### 转换

下载完成后可转格式：TS → MP4 无损转封装、音频提取 MP3，也可在下载库对已完成的
文件批量转码。独立转换页展示排队 / 进行中（进度百分比）/ 已完成，任务落盘，
重启后续跑。Android 上转换产物自动写进系统媒体库（`音乐/SniffingBrowser`、
`视频/SniffingBrowser`），文件管理器里找得到。

<p align="center"><img src="docs/screenshot/transcode.jpg" width="200"></p>

### 下载库

按视频 / 音频 / 图片分组浏览、按名搜索；长按进多选，批量删除文件或批量转码。

<p align="center"><img src="docs/screenshot/library.jpg" width="200"></p>

### 视频解析

首页「视频解析」入口：粘贴抖音分享链接，直接解析出页面自己的完整 mp4 直链，
一键入下载队列。

<p align="center"><img src="docs/screenshot/parse.jpg" width="200"></p>

### 收藏夹与历史记录

地址栏星标一键收藏；页面加载自动记录历史（同地址去重），按天分组查看，支持单条
删除与清空，重启不丢。

### 设置

搜索引擎（百度 / 搜狗 / 360 / 必应）、HLS / DASH 分片并发（1~12）、小资源阈值过滤
（默认 0，不过滤）、混合内容放行、HTTP / SOCKS5 代理、站点规则、登录态（Cookie）管理、
存储管理（统计占用、清理无主文件）、完成后自动动作（导出 / 转 MP4 / 提取 MP3）。
页面底部「关于」卡片展示仓库地址、版本号与作者，版本号与 pubspec 有测试对齐。

<p align="center"><img src="docs/screenshot/settings.jpg" width="200"></p>

## 使用

1. **打开网页**：从首页「常用网址」直达，或在地址栏输入网址 / 搜关键词
2. **看嗅探结果**：页面播放视频 / 加载图片后，点右下角悬浮球，按类型筛、点资源预览
3. **下载**：点「下载」入队；流媒体先选清晰度 / 音轨。顶栏下载图标看进度
4. **转格式**：下载项菜单「转为 MP3 / MP4」，进度在「转换」页
5. **管理**：下载库按类型浏览、批量删 / 批量转码；完成后自动导出到系统相册 / 音乐
6. **出问题**：设置 → 排查 → 运行日志，可搜索过滤、导出文本

## 技术栈

- **Flutter 3.44 / Dart**（SDK 约束 `>=3.9.0`，兼容鸿蒙 3.35.8-ohos 分支）
- **WebView**：`flutter_inappwebview`（Android / 鸿蒙 ArkWeb 通道），Windows 走
  WebView2 + CDP 订阅嗅探
- **状态管理**：Riverpod + ChangeNotifier
- **流媒体**：HLS / DASH 清单解析、AES-128 解密、分片并发与合并自实现（纯 Dart）
- **转码**：Windows 调本机 ffmpeg 进程（绿包可内置）；Android 原生 FFmpegKit
  （MethodChannel 桥接，产物自动入 MediaStore）
- **导出**：Android MediaStore（无需存储权限），桌面纯 Dart 复制
- **日志**：文件日志（滚动）+ 全局错误捕获 + 应用内日志页

## 文档

| 文档 | 内容 |
| --- | --- |
| [docs/tech-design.md](docs/tech-design.md) | 架构与模块设计、方案推演、风险清单 |
| [docs/technical-notes.md](docs/technical-notes.md) | 运行构建前提、端到端验证脚本、嗅探通道平台差异、FFmpeg 部署、Android 原生桥接、日志排查、已知限制、崩溃排查记录 |
| [CHANGELOG.md](CHANGELOG.md) | 各版本新增 / 变更 / 修复清单 |
| [design/](design/) | UI 设计稿（HTML/CSS），v1.2.0 界面以这里为准（含常用网址、长按操作面板、深色态与桌面端） |

`design/screenshot/` 与 `docs/screenshot/` 下的截图为 v1.0.0 历史留档；v1.1.0 起界面以
`design/` 下的 HTML 设计稿为准，当前已同步到 v1.2.0。

## 运行

```bash
flutter pub get
flutter run -d windows      # 桌面
flutter run -d <android>    # Android
flutter build windows --release
flutter build apk --release
```

Windows 构建前提（WebView2、NuGet）、打绿包内置 ffmpeg、代理环境注意等见
[docs/technical-notes.md](docs/technical-notes.md)。更新已安装的 Windows 绿包时，
先完全退出旧进程，再把整包解压到**全新目录**——否则 exe 被占用会滞留旧版，
导致托盘 / 关窗拦截等新功能不生效。

## 状态

- **Windows**：核心链路（嗅探 → 队列 → 下载 → 分片合并 → 转码 mp4/mp3）已端到端实测；
  v1.1.0 起补齐宽屏侧栏、深色模式、关窗确认与系统托盘
- **Android**：USB 真机运行中；嗅探、MediaStore 导出、原生 FFmpegKit 转 MP3 已真机验证
- **HarmonyOS NEXT**：嗅探代码已写、未验证；`ohos/` 工程未生成（需 Flutter-OH SDK）

明确不做 / 暂不可行的：DRM 内容、微信视频号（无网页播放页，链接与会话绑定）

## 作者

- [**鹏多多**](https://github.com/wp993080086) — 项目作者
- **GLM-5.3-Flash** — TraeCode CN
- **Hy4 flash** — WorkBuddy

## 协议

[MIT](LICENSE) © 2026 鹏多多, GLM-5.3-Flash, Hy4 flash

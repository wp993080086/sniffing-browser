# 技术实现笔记

> 从 README 拆出的实现细节：运行构建前提、端到端验证、嗅探通道、FFmpeg、
> Android 原生桥接、日志排查、已知限制与崩溃排查记录。架构与模块设计见
> [tech-design.md](tech-design.md)。

## 运行

```bash
flutter pub get
flutter run -d windows      # 桌面
flutter run -d <android>    # Android
```

### Windows 构建前提

- **WebView2 Runtime**：Win11 与新版 Win10 自带，缺失时从微软官网装 Evergreen Runtime
- **NuGet**：`flutter_inappwebview_windows` 通过 NuGet 拉取 WebView2 SDK 和 WIL，缺了会报
  `NUGET-NOTFOUND`，构建直接失败。把 `nuget.exe` 放进 PATH 即可（本项目实测放在
  `~/.devtools/nuget.exe`，构建时前置到 PATH）

### Windows 打绿包（内置 ffmpeg）

默认 Windows 包**不含** ffmpeg，转码会提示「请安装」。要让绿包自带转码引擎（终端用户
无需装任何东西）：

```bash
dart run tools/prepare_windows_ffmpeg.dart   # 从本机拷 ffmpeg.exe 到 windows/ffmpeg/bin/
flutter build windows --release
```

脚本从 `SNIFF_FFMPEG_DIR` / `~/.devtools/ffmpeg/bin/` / PATH 找 `ffmpeg.exe`，找不到就
跳过、不阻断构建。CMake 的 `install(... OPTIONAL)` 会把它和许可证文件一起拷进
`build/windows/x64/runner/Release/`，正好落在 `SystemFfmpegEngine` 的查找路径上。

只内置 `ffmpeg.exe`（约 78MB）：`ffprobe.exe` 缺了只是转码进度退化为不确定圈，不影响转换
本身。二进制**不入库**（`.gitignore` 已排除），每次打包由脚本现拷。许可证义务见
`windows/ffmpeg/THIRD_PARTY_NOTICES.txt` —— 本机现成的是 gyan.dev **GPLv3** 构建；
若不想承担 GPL 义务，换同站的 LGPL 版覆盖即可（本项目的 TS→MP4 / MP3 不依赖 GPL 编码器）。

本机若配置了 HTTP 代理，`flutter test` / `flutter run` 可能因为 flutter_tester 的
localhost WebSocket 被代理拦截而报 `Invalid WebSocket upgrade request`。加环境变量即可：

```bash
NO_PROXY="localhost,127.0.0.1" flutter test
```

## 版本注意

| 组件 | 版本 |
| --- | --- |
| Flutter | 3.44.9（本机现有，可跑 Windows） |
| 鸿蒙必需 | 3.35.8-ohos，`flutter_inappwebview` 换 `br_v6.1.5_ohos` 分支 |

`pubspec.yaml` 的 SDK 约束写成 `>=3.9.0 <4.0.0`，两条版本线都能满足。切鸿蒙时按
`pubspec.yaml` 末尾注释替换 WebView 依赖即可。

## 验证脚本

除了常规单测，还有三条真实链路的端到端验证。默认跳过，需要显式开启：

```bash
# 下载链路：单文件 / HLS 合并 / AES-128 解密（12 项）
SNIFF_E2E=1 flutter test test/download_real_e2e_test.dart

# 队列与转码：需要网络，ffmpeg 测试还需要本机有 ffmpeg
RUN_E2E=1 flutter test test/download_queue_e2e_test.dart
RUN_E2E=1 flutter test test/transcode_e2e_test.dart
```

`test/download_real_e2e_test.dart` 调的是 `tools/verify_download.dart` 里的 `run()`：用本地 HTTP 服务提供 playlist，但分片是真实 CDN 的，所以解析、并发、解密、合并走的都是生产代码。**它不能用 `dart run` 跑** —— 下载链路依赖 `flutter/foundation`，`dart run` 没有 `dart:ui`，连编译都过不去。AES 那组刻意不写 `IV`，逼着下载器按 RFC 8216 用媒体序列号推导——这处写错不会报错，只会产出乱码。

## 嗅探通道按平台分叉

这一点必须写清楚，因为踩过一次坑：**Windows 上不能照搬移动端的写法**。

| 平台 | 通道 | 阻塞页面？ |
| --- | --- | --- |
| Android | `onLoadResource` + `shouldInterceptRequest` | 否 |
| HarmonyOS | 同上（ArkWeb `onInterceptRequest`） | 否 |
| **Windows** | **仅 CDP** | 否 |

`flutter_inappwebview_windows` 的实现里：

- 原生侧**没有** `onLoadResource`（只有 `onLoadResourceWithCustomScheme`），传了也不会触发
- `shouldInterceptRequest` 注册的是
  `AddWebResourceRequestedFilter("*", COREWEBVIEW2_WEB_RESOURCE_CONTEXT_ALL)`，
  每个请求都 `GetDeferral()` 挂起等 Dart 回话才放行。一个普通首页两三百个请求全串行
  排在主 isolate 上，**页面直接卡死无响应**

所以 Windows 端走 CDP 订阅，不影响请求本身。实现在
`lib/features/sniffer/data/cdp_sniffer.dart`。

## FFmpeg（桌面端）

桌面端直接调用本机 ffmpeg 进程，不引预编译包。查找顺序：

1. 环境变量 `SNIFF_FFMPEG_DIR` 指向的目录
2. 应用可执行文件同目录（或其 `bin/`、`ffmpeg/bin/` 子目录）—— 随应用分发时放这里
3. `~/.devtools/ffmpeg/bin/`（本机开发用的位置）
4. 系统 PATH

`ffmpeg` 和 `ffprobe` 都要有。ffprobe 只用于取总时长算进度百分比，缺了转换照样能跑，只是不显示百分比。

装到本机开发位置：

```bash
bash ~/.devtools/get-ffmpeg.sh
```

脚本从 npmmirror 拉静态构建，用 `gzip -t` 校验完整性并自动重试——这台机器到镜像的连接会中途断，一次拉不完。

## Android 原生能力（2026-11-12 新增，11-23 扩充）

`MainActivity.kt` 注册四个 MethodChannel，只在 Android 生效，桌面与鸿蒙不受影响：

| 通道 | 实现 | 能力 |
| --- | --- | --- |
| `sniffingbrowser/media_exporter` | `MediaExporterHandler.kt` | API 29+ 走 MediaStore + `IS_PENDING` 写入相册 / 音乐 / 下载目录，无需存储权限；API ≤ 28 走公共目录 + 媒体扫描 |
| `sniffingbrowser/transcoder` | `TranscodeBridge.kt` | FFmpegKit 执行 TS→MP4、抽 MP3、DASH 音视频合并，带进度与取消；TS→MP4 失败时自动回退「视频复制 + 音频 AAC 重编」 |
| `sniffingbrowser/thumbnailer` | `ThumbnailBridge.kt` | `MediaMetadataRetriever` 抽视频首帧，串行执行避免并发解码 |
| `sniffingbrowser/download_service` | `DownloadServiceBridge.kt` | 下载前台服务的通知栏进度与全局暂停 / 继续 / 取消反调 |

转码依赖写在 `android/app/build.gradle.kts`：
`dev.ffmpegkit-maintained:ffmpeg-kit-full:8.1.9`（LGPL、FFmpeg 8.1.2、
含 libmp3lame）。官方 `com.arthenica:ffmpeg-kit-*` 已于 2025-04 从 Maven Central 移除，
这里用社区维护的等价构建，**没有引入 Flutter pub 包**，所以 `pubspec.yaml` 不变。

AAR 只发布 `arm64-v8a` / `x86_64`，所以打包时用
`packaging { jniLibs { excludes += "lib/armeabi-v7a/**" } }` 把 32 位目录剔掉
（`defaultConfig.ndk.abiFilters` 不管用：`flutter build apk` 会透传
`-Ptarget-platform` 覆盖它）。32 位设备会在安装阶段报 `NO_MATCHING_ABIS`，
不会出现「装上了但一用转码就崩」。带 FFmpeg 的 debug APK 约 227MB。

## 日志与诊断

「设置 → 排查 → 运行日志」进日志页，能看到：

- 实时日志（搜索框按域名 / 文件名 / 错误信息过滤，可按级别只看警告以上或仅错误）
- 通道计数器（点顶部环境卡片展开）。判断嗅探为什么没结果：

| 现象 | 含义 |
| --- | --- |
| `cdp.responseReceived` 为 0 | CDP 没挂上（仅 Windows） |
| `sniffer.shouldIntercept` 为 0 | 原生回调没来（仅移动端） |
| 两者都有但 `sniffer.captured` 为 0 | 分类器把资源全过滤了 |
| `webview.loadStop` 有但 `captured` 为 0 | 页面打开了但嗅探没生效，日志里会有对应 warn |

日志文件位置（下载目录下的 `SniffingBrowser/logs/app.log`）：

- Windows / 桌面：`下载/SniffingBrowser/logs/app.log`
- Android：`/sdcard/Android/data/com.wp.sniffingbrowser/files/SniffingBrowser/logs/app.log`
- HarmonyOS：应用 `filesDir/SniffingBrowser/logs/app.log`

日志页的「导出为 txt」不看内存那 800 条，而是把 `app.log.1` + `app.log` 整段
（含之前几次启动的会话，每次启动有一条分隔线）拼上还没落盘的尾巴，前面附
版本 / 平台 / 存储路径 / 计数器。导出文件落在同目录的 `log-YYYYMMDD-HHmmss.txt`，
只保留最近 3 份。

导出之后**直接在应用内打开预览**（`log_view_page.dart`）：内容逐行铺成等宽文本，
可以滚动、跨行选中、复制全文，右上角再决定分享还是保存。

- 移动端：分享走系统面板，可以存到「文件」或直接发出去；
- 桌面端：分享按钮变成「用系统程序打开」，交给记事本之类。

预览页逐行渲染而不是整篇一个 `SelectableText`：几 MB 的日志一次性排版会把
主线程卡住。超过 20000 行时只显示前 20000 行（顶部有条说明），复制和分享的
始终是完整文件。

要翻之前导出的那几份，日志页右上角「更多 → 导出记录」（`log_exports_page.dart`）。
留这个入口是因为重导出来的已经不是当时那份了。

为什么要合并磁盘：最需要排的「闪退 / 白屏后重开」场景里，内存日志已经清空，
现场只剩在文件里。

全局错误捕获已装好（`FlutterError.onError`、`PlatformDispatcher.onError`、
`runZonedGuarded` 三重），崩溃信息会写进同一个文件。

## 目录

```
lib/
├── app/                  # App 入口、主题、全局 Provider
├── core/                 # 常量、平台判定、存储路径、媒体导出、日志、工具
└── features/
    ├── browser/          # WebView 与地址栏
    ├── sniffer/          # 分类器、捕获服务、CDP 通道、资源面板
    ├── downloader/       # 下载队列、单文件下载、HLS / DASH 子模块、下载库
    ├── resolver/         # 站内视频解析（抖音 hook + 解析页）
    ├── transcoder/       # 转换队列与引擎抽象
    ├── settings/         # 设置、站点规则、登录态、存储管理
    └── diagnostics/      # 日志与通道计数器页面
```

## 已知限制

- 仍 403 的站点：请求头已经尽量补齐（含 CookieManager 现取 Cookie），但要求
  `Origin`、`Sec-Fetch-*`、动态签名或绑定客户端 TLS 指纹的站点仍可能拒绝。
  任务会给 3 轮自动重试（每轮重新取 Cookie），签名过期或按 IP 拦截的仍会失败，
  需要回网页重新嗅探或换网络
- DRM（Widevine / FairPlay）内容无法处理
- YouTube、B 站这类签名 + MSE 拼流的站点抓不到原始分片（抖音走 hook 路线，
  不走嗅探）
- `blob:` 资源直接过滤，不显示
- 鸿蒙适配版 `transparentBackground` 不生效、`onReceivedError` 有空指针问题，代码里已绕开

## Windows 上的那个崩溃（已修复，记录备查）

`flutter_inappwebview_windows` 0.6.0 有个必崩的缺陷：
`PermissionRequestCallback` 的解码函数漏了 null 检查
（`webview_channel_delegate.cpp:57`）：

```cpp
return std::make_shared<PermissionResponse>(std::get<flutter::EncodableMap>(*value));
```

Dart 侧没提供 `onPermissionRequest` 时插件收到 null，`*value` 就是空指针，
`variant::index()` 读偏移 0x40 → `0xc0000005`，进程直接闪退。

**任何申请权限的网站都会崩**，`bing.com` 不申请所以看起来正常，`juejin.cn`
申请传感器权限就必崩。和嗅探通道无关——把 CDP 和错误回调全关掉仍然照崩。

规避方式：Dart 侧接管 `onPermissionRequest`，**永远返回有效的
`PermissionResponse`**（本项目一律 DENY），见 `webview_host.dart`。

### 原生崩溃怎么排查

Dart 侧的日志和错误捕获看不到原生崩溃。`windows/runner/main.cpp` 里装了
`SetUnhandledExceptionFilter` + `MiniDumpWriteDump`，崩溃时在 exe 同目录生成
`crash_<时间戳>.dmp`。

配合构建产物里的 `.pdb` 和 `llvm-symbolizer` 就能还原到源码行：

```bash
llvm-symbolizer --obj=flutter_inappwebview_windows_plugin.dll 0x18007a88b
# → std::_Variant_base<...>::index()  variant:763
```

# 设置页关于卡片 + 首页免责声明（2026-12-04）

## 改动
- `lib/features/settings/presentation/settings_page.dart`
  - 「排查」分区后新增「关于」分区 + `_AboutCard`，展示仓库地址 `https://github.com/wp993080086/sniffing-browser`、版本号 `v1.1.0`、作者 `鹏多多`。
  - 卡片为纯展示，仓库地址不做跳转；`_AboutRow` 支持长 URL 自动换行。
- `lib/features/browser/presentation/home_page.dart`
  - 删掉首页底部「当前搜索引擎：xx · 可在上方工具栏切换」提示（引擎已迁到设置页，文案也过时）。
  - 用 `SafeArea(top: false)` + `Column` 重构首页：主体仍在 `Expanded` 里居中且可滚动，底部固定一行免责声明：
    `免责声明：使用本软件产生的一切行为与后果均由使用者自行承担，与作者无关；请遵守法律法规，勿用于侵权或非法用途。`
  - 10px、居中、`onSurfaceVariant`；`SafeArea` 避开 Android 系统导航条，距底 10px，和右下角嗅探按钮（默认 bottom 60）不冲突。
  - 开屏 `_SplashApp` 也复用 `HomePage(logoSize: 56)`，所以免责声明在开屏也一致显示，切换时不会突然出现。

## 版本号集中管理（追加）
- 用户要求「版本号专门找个地方写，以后只改一处或两处」：`AppConstants` 成为 Dart 侧唯一来源，新增 `author`、`repoUrl`、`version = '1.1.0+1'`，以及派生 getter `displayVersion`（去掉 build number 加 `v` 前缀）。
- `pubspec.yaml` 同步改为 `1.1.0+1`，`app_version_test.dart` 继续盯着两者一致；以后升版本只改这两处。
- 设置页关于卡片三行都改读 `AppConstants`，不再写死任何文案；日志头、启动日志本来就用 `AppConstants.version`，自动跟随。
- 注意 `displayVersion` 是 getter 非常量，不能放进 `const _AboutRow(...)`。

## 注意
- `home_page.dart` 未跑全量 `dart format`：它会重排一处既有链式调用，产生无关 diff；新写代码已按格式手写。

## 验证
- `flutter analyze --no-pub`：No issues found。
- `flutter test test/app_version_test.dart test/log_export_test.dart test/browser_provider_test.dart test/tab_manager_test.dart`：27/27 通过（含此前一直失败的 app_version_test）。
- `flutter build apk --release`：成功，`build/app/outputs/flutter-apk/app-release.apk`（106.4MB）。

## 待办
- 真机确认免责声明不被导航条遮挡、设置页关于卡片显示正常；确认后再提交推送。

# 改动日志：修复深色模式「浅底白字」

## 背景

用户反馈深色模式「惨不忍睹」。排查结论：组件层 100+ 处已逐处写 `isDark ? scheme.x : AppColors.x`，唯独全局 `ThemeData` 三处硬编码浅色深浅共用，导致深色下页面底色仍是浅灰 `#F4F5FB`、文字却走 `scheme.onSurface`（近白），形成浅底白字。

用户确认范围：全局核心 + 零散漏改；保持 `ThemeMode.system` 跟随系统，不加手动开关；不动 WebView 内容强制深色。

## 改动

### 全局核心（app_theme.dart）
- `scaffoldBackgroundColor`：深色 `scheme.surface`，浅色 `AppColors.fill1`
- `appBarTheme`：去掉 const，深色背景 `scheme.surface`、前景/标题 `scheme.onSurface`
- `dividerTheme`：深色 `scheme.outlineVariant`

### 零散漏改
- `home_page.dart`：搜索框 hint / 放大镜统一 `hint = isDark ? scheme.onSurfaceVariant : AppColors.text3`（照抄 library 页正确写法）
- `design_icon.dart`：默认色改 nullable，新增 `resolveDesignIconColor(context, explicit)`——显式色优先，否则深色 `onSurface` / 浅色 `text1`；避免 26 处未传色调用在深底变黑图标
- AppColors 新增深色语义前景 `darkSuccess/darkWarning/darkError/darkInfo`（各比浅色版提亮一档）
- `download_tile.dart` 状态徽章、`transcode_page.dart` 状态图标改用深色语义色
- `section_label.dart`：深色无 `darkColor` 时用 `scheme.primary`，不再用深紫 brand6

### 测试
- 新增 `test/app_theme_test.dart`（4 项）：断言三处全局色明暗分流、深色语义色更亮
- 新增 `test/design_icon_test.dart`（3 项）：断言不传色时浅色 text1 / 深色 onSurface、显式色不受主题影响
  - 坑：`SvgPicture.theme` 在 flutter_svg 2.5.1 不公开，改为抽纯函数测试；同一 test 内连续 pump 两个 brightness 会拿到旧 theme，拆成独立用例；探针 Builder 需加 Key 定位，否则 `.first` 命中 MaterialApp 内部 Builder

## 验证

- `flutter analyze` 零 issue
- 相关测试：主题 4 项 + 图标 3 项 + 首页/下载卡 21 项 + 资源卡/设置页 7 项，全通过
- 全量测试：跑到 332 项仍零新增失败，唯一 `-1` 是既有 `app_version_test.dart` 版本号不一致；测试进程偶发挂起（transcode_store 附近），与本次改动无关
- 注：`dart format` 会重排 `home_page.dart:30` 的 `Navigator.push` 换行（周边无关格式），已手工还原，未再对该文件跑 format

## 结果

已按用户确认范围完成，未提交。待真机 adb 复测深色模式各页观感。

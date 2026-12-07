# 全盘修复图标分目录遗漏路径（2026-12-07）

## 背景
12-04 把 `assets/icons/` 平铺图标拆到 common/browser/media/settings/sites 五个子目录，并同步了大部分引用。但只改了单行 `DesignIcon('...')`，跨行调用和间接常量全部漏改，运行时去找 `assets/icons/clock.svg` 这类不存在的路径，图标空白。

## 排查方法
三轮扫描，互相校验：
1. 单行正则 `DesignIcon\('...'\)` + `SvgPicture.asset\('assets/icons/...'\)` —— 0 缺失（假阴性，跨行漏扫）。
2. **跨行**正则 `DesignIcon\(\s*'...'` —— 找出 20 处失效字面量。
3. 所有字符串字面量 + 资源 basename 反查 —— 再找出 23 处间接引用（常量表 / 工厂默认值 / 三元表达式），人工剔除 8 处非图标字符串（菜单 `'pause'`、页签 id `'home'`、JS 事件 `'play'`、CancelToken reason）。

## 修复清单（共 35 处）
跨行 `DesignIcon` 字面量 20 处：
- `transcode_page.dart`：clock×2 → common/clock、check-circle → common/check-circle、alert → common/alert、more → common/more
- `tab_switcher.dart`：film → media/film、close → common/close
- `video_resolver_page.dart`：film → media/film、close → common/close
- `download_page.dart` / `download_tile.dart` / `library_page.dart` / `common/more`
- `settings_page.dart`：chevron-right → common/chevron-right、help → common/help
- `site_rules_page.dart`：check → common/check、plus → common/plus
- `login_state_page.dart`：search → common/search
- `diagnostics_page.dart`：download → media/download
- `bookmark_page.dart`：star-fill → common/star-fill
- `storage_page.dart`：refresh → common/refresh

间接常量 15 处：
- `file_icon.dart` FileIconStyle：film/music/image/file → media/*
- `resource_tile.dart` `_iconFor()`：image/music/film/layers/file → media/*
- `library_page.dart`：hasQuery ? 'search' : 'folder' → common/*
- `bookmark_page.dart` / `history_page.dart`：FileIconStyle 'globe' → common/globe
- `video_resolver_page.dart` 工厂默认 icon：zap → settings/zap、download → media/download

## 测试同步
- `resource_tile_test.dart`：`_designIcon('image'/'music')` → `media/image` / `media/music`
- `browser_header_test.dart`：搜索引擎已在 12-04 移到设置页，测试仍断言顶栏「百度」。删掉该断言，几何校验改用「设置」tooltip，并校验下载在设置左侧。

## 未改动（确认是非图标字符串）
`download_queue.dart` CancelToken.reason `'pause'`、下载菜单 value `'pause'`、`tab_manager.dart` 页签 id `'home'`、`webview_host.dart` JS 事件 `'play'`。

## 校验
- 终检扫描：遗留旧路径 0、DesignIcon 失效 0；资源 63 个。
- pubspec 五个子目录声明完整；APK 解包 63 个 SVG 全部在包内。
- `flutter analyze`：No issues found。
- `flutter test`：341 passed / 9 skipped，全绿。
- `flutter build apk --release`：成功，106.4MB。
- 5 个文件有历史遗留格式差异（缩进/长行换行），本次只替换字符串，未跑全量 format 避免无关 diff。

## 建议
可加一条测试扫描源码里的图标引用是否都能解析到资源，防止以后再分目录时漏改。本次未擅自扩大范围。

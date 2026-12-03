# 计划：修复深色模式「浅底白字」

## 背景

用户反馈深色模式「惨不忍睹」。排查结论：组件层 100+ 处已逐处写 `isDark ? scheme.x : AppColors.x`，但全局 `ThemeData` 有三处硬编码浅色且深浅共用，加上少量零散漏改项，导致深色下页面底色仍为浅灰 `#F4F5FB`、文字却走 `scheme.onSurface`（近白），形成浅底白字。

用户确认范围：**全局核心 + 零散漏改**；深浅切换保持 `ThemeMode.system` 跟随系统，不加手动开关；不动 WebView 内容强制深色。

## 改动

### 1. 全局核心（app_theme.dart）
- `scaffoldBackgroundColor`：深色改 `scheme.surface`
- `appBarTheme`：深色背景 `scheme.surface`、前景/标题 `scheme.onSurface`（原 const 改为运行时）
- `dividerTheme`：深色改 `scheme.outlineVariant`

### 2. 零散漏改
- `home_page.dart:176` 搜索框 `hintStyle` 固定 `AppColors.text3` → 参照 `library_page.dart:492` 用 `isDark ? scheme.onSurfaceVariant : AppColors.text3`
- `design_icon.dart` 默认色改 nullable，build 内按 brightness 决定（显式传 color 的调用不受影响）
- `download_tile.dart` 状态徽章语义前景色加深色变体
- `transcode_page.dart` 状态图标语义色加深色变体
- `section_label.dart` 深色品牌色偏暗，提亮
- 新增深色语义色常量集中到 AppColors

### 3. 测试
- 新增 app_theme 测试：断言深浅两套 ThemeData 的 scaffold/AppBar/divider 色正确
- 全量测试回归

## 结果

已按计划完成：全局三处按 brightness 分支 + 零散漏改（首页 hint、DesignIcon 默认色、徽章/图标语义色、SectionLabel）+ 两个主题测试文件。`flutter analyze` 零 issue，相关测试全过，全量测试零新增失败（唯一既有 `app_version_test.dart` 失败）。未提交，待真机复测。详见 `.agents/logs/changes/20261203/dark-mode-fix.md`

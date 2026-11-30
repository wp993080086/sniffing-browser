> 记录路径：.agents/logs/changes/20261130/sniff-drawer-design.md

# 嗅探资源抽屉按设计稿复刻

- 日期：2026-11-30
- 任务：按 design/mobile/sniff.html 1:1 复刻嗅探底部抽屉；高度按用户要求取页面总高度的 80%（稿子的 78% 不采用）。
- 内容：
  - `resource_panel.dart`：抽屉 fill-1 底 + 顶部圆角 22、自绘 grabber（44×4）；头部标题 16px + 计数 14px + 清空 13px brand-6；chips 换设计稿样式（白底描边胶囊、选中态品牌渐变 + 白字 + check、0 计数也显示不带数字）；空态抽屉不显示 chips 行；空态 radar 52px brand-4 + 15px 标题 + 12px 描述。
  - `resource_tile.dart`：ListTile 换自绘行（上下留白 14、间距 12）、缩略图 48×48 圆角 12（渐变浅底 + brand-2 描边 + 类型图标 22px，真图整块铺满）、文件名 13px w500、类型行 11px text-3、下载按钮 36×36 brand-6。行为不变：点行预览、按钮下载。
  - 测试 `resource_tile_test.dart` 断言从 Material 图标改按 DesignIcon asset 名定位，测试意图不变。
- 结果：flutter analyze 零 issue；flutter test 全部通过（+311 ~9）。

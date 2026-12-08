import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sniffingbrowser/app/providers.dart';
import 'package:sniffingbrowser/core/constants/app_constants.dart';
import 'package:sniffingbrowser/core/platform/storage_paths.dart';
import 'package:sniffingbrowser/core/theme/app_toast.dart';
import 'package:sniffingbrowser/features/browser/providers/browser_tab.dart';
import 'package:sniffingbrowser/features/browser/providers/tab_manager.dart';
import 'package:sniffingbrowser/features/diagnostics/presentation/diagnostics_page.dart';
import 'package:sniffingbrowser/features/settings/presentation/settings_page.dart';

void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('sniff_settings_');
    await StoragePaths.initWithRoot(root);
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  testWidgets('设置页有运行日志入口，点了能进日志页', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: SettingsPage())),
    );
    await tester.pump();

    // 设置页内容比测试视口长，入口在下面，先滚过去。
    await tester.scrollUntilVisible(
      find.text('运行日志'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    // 排查区挪到页面最底部后，scrollUntilVisible 会因缓存命中提前停，
    // 行还留在视口外；再补一次 ensureVisible 保证真正滚进视口。
    await tester.ensureVisible(find.text('运行日志'));
    await tester.pump();
    final Finder entry = find.text('运行日志');
    expect(entry, findsOneWidget);

    await tester.tap(entry);
    await tester.pumpAndSettle();

    expect(find.byType(DiagnosticsPage), findsOneWidget);
  });

  testWidgets('仓库地址是超链接，点击复制并在应用内新开页签', (WidgetTester tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (MethodCall call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    // 设置页盖在浏览器上：用 Navigator 栈模拟，点链接后能退回浏览器页。
    // toast 需要 AppToastHost，和真实应用一致。
    await tester.pumpWidget(
      ProviderScope(
        child: AppToastHost(
          child: MaterialApp(
            home: Navigator(
              onGenerateRoute: (_) => MaterialPageRoute<void>(
                builder: (_) => const SettingsPage(),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 关于卡片在设置页最底部，列表懒加载，先滚到可见再断言。
    await tester.scrollUntilVisible(
      find.text(AppConstants.repoUrl),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    final Finder repo = find.text(AppConstants.repoUrl);
    expect(repo, findsOneWidget);
    // 超链接样式：带下划线、主题色，与版本号/作者的纯文本区分开。
    final Text style = tester.widget<Text>(repo);
    expect(style.style?.decoration, TextDecoration.underline);

    // 点链接会退回浏览器页，设置页随之卸载；先存好 container 再点。
    final ProviderContainer container = ProviderScope.containerOf(
      tester.element(find.byType(SettingsPage)),
    );
    await tester.tap(repo);
    await tester.pumpAndSettle();

    expect(copied, AppConstants.repoUrl);
    final TabManager tabs = container.read(tabManagerProvider);
    expect(
      tabs.liveTabs.any(
        (BrowserTab t) => t.page.currentUrl.contains(
          'github.com/wp993080086/sniffing-browser',
        ),
      ),
      isTrue,
    );
    // toast 的自动关闭定时器走完，否则测试结束时会报 Timer still pending。
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('小资源过滤默认留空不过滤，单位可切 KB', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: SettingsPage())),
    );
    await tester.pump();

    // 默认 0（不过滤）：输入框留空，显示提示文案与 MB 单位。
    expect(find.text('过滤小资源'), findsOneWidget);
    expect(find.text('留空或 0 不过滤'), findsOneWidget);
    expect(find.text('MB'), findsOneWidget);

    // 留空时切到 KB，依旧留空（0 不变）。
    await tester.tap(find.text('MB'));
    await tester.pump();
    expect(find.text('KB'), findsOneWidget);
    expect(find.text('留空或 0 不过滤'), findsOneWidget);
  });

  testWidgets('小资源阈值输入数字后切换单位保持字节数', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: SettingsPage())),
    );
    await tester.pump();

    final Finder input = find.byWidgetPredicate(
      (Widget w) => w is TextField && w.decoration?.hintText == '留空或 0 不过滤',
    );
    expect(input, findsOneWidget);
    await tester.enterText(input, '1');
    // 1 MB → 切 KB 保持字节数，显示 1024。
    await tester.tap(find.text('MB'));
    await tester.pump();
    expect(find.text('KB'), findsOneWidget);
    expect(find.text('1024'), findsOneWidget);

    // 日志系统的定时批量落盘，跨过去再结束测试。
    await tester.pump(const Duration(milliseconds: 600));
  });
}

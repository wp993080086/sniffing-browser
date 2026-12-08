import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sniffingbrowser/core/logging/app_log.dart';
import 'package:sniffingbrowser/core/platform/storage_paths.dart';
import 'package:sniffingbrowser/core/theme/app_toast.dart';
import 'package:sniffingbrowser/features/diagnostics/presentation/diagnostics_page.dart';
import 'package:sniffingbrowser/features/diagnostics/presentation/log_exports_page.dart';
import 'package:sniffingbrowser/features/diagnostics/presentation/log_view_page.dart';

/// 日志页的关键行为：条数太多时能按关键字和级别收敛到想看的那几条。
void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('sniff_log_page_');
    await StoragePaths.initWithRoot(root);
    AppLog.instance.resetForTesting();

    logInfo('Sniffer', '捕获到 m3u8 资源');
    logWarn('Download', '第 3 个分片失败');
    logError('Download', '403 站点拒绝');
  });

  tearDown(() async {
    // 不 reset 的话，日志的 flush 定时器会让 testWidgets 报「Timer still pending」，
    // 计数也会串到下一个测试。
    AppLog.instance.resetForTesting();
    AppLog.instance.resetCounters();
    try {
      if (await root.exists()) await root.delete(recursive: true);
    } catch (_) {
      // Windows 上预览页可能还占着文件句柄，临时目录留给系统清理。
    }
  });

  Future<void> pumpPage(WidgetTester tester) async {
    await tester.pumpWidget(
      const AppToastHost(child: MaterialApp(home: DiagnosticsPage())),
    );
    await tester.pump();
  }

  int logRows(WidgetTester tester) =>
      tester.widgetList(find.byType(SelectableText)).length;

  testWidgets('默认展示全部日志', (WidgetTester tester) async {
    await pumpPage(tester);

    expect(logRows(tester), 3);
    expect(find.text('运行日志'), findsOneWidget);
  });

  testWidgets('嗅探诊断默认展开，中文链路与结论一眼可见', (WidgetTester tester) async {
    await pumpPage(tester);

    // 不用点展开：链路行和结论卡片打开日志页就能看到。
    expect(find.text('页面开始加载'), findsOneWidget);
    expect(find.text('资源成功入列'), findsOneWidget);
    expect(
      find.textContaining('还没有打开过网页'),
      findsOneWidget,
      reason: '没有任何计数时给出可操作的结论',
    );
  });

  testWidgets('诊断卡与日志在同一滚动流，日志排在卡片下方不重叠',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await pumpPage(tester);
    await tester.pumpAndSettle();

    // 诊断卡和第一条日志都是 CustomScrollView 的 sliver，几何上依次排列。
    final Rect card = tester.getRect(find.byType(AnimatedSize));
    final Rect firstLog = tester.getRect(findLog('捕获到 m3u8 资源'));
    expect(firstLog.top, greaterThanOrEqualTo(card.bottom));
    expect(find.byType(CustomScrollView), findsOneWidget);
    // 不再有独立 ListView，日志不会滑到卡片下层。
    expect(find.byType(ListView), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('桌面窗口尺寸下诊断卡与日志仍是同一滚动流，不重叠不溢出',
      (WidgetTester tester) async {
    // Windows 默认窗口约 1280x720，比手机宽得多。布局是纯 Flutter 组件、
    // 没有平台分支，这里用桌面尺寸跑同一条几何断言，确认宽屏下也不退化成
    // 「卡片固定 + 列表独立滚」的双层结构。
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await pumpPage(tester);
    await tester.pumpAndSettle();

    final Rect card = tester.getRect(find.byType(AnimatedSize));
    final Rect firstLog = tester.getRect(findLog('捕获到 m3u8 资源'));
    expect(firstLog.top, greaterThanOrEqualTo(card.bottom));
    expect(find.byType(CustomScrollView), findsOneWidget);
    expect(find.byType(ListView), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('收起诊断卡后第一条日志上移，展开时下推',
      (WidgetTester tester) async {
    await pumpPage(tester);
    final double expandedTop =
        tester.getTopLeft(findLog('捕获到 m3u8 资源')).dy;

    await tester.tap(find.textContaining('嗅探通道'));
    await tester.pumpAndSettle();
    final double collapsedTop =
        tester.getTopLeft(findLog('捕获到 m3u8 资源')).dy;

    expect(collapsedTop, lessThan(expandedTop));
  });

  testWidgets('计数填满时展开诊断卡仍不溢出，日志可滚到',
      (WidgetTester tester) async {
    // 真机上打开过网页后计数点很多，展开内容能到 700px 以上。
    for (int i = 0; i < 12; i++) {
      AppLog.instance.bump('webview.loadStart', delta: 1000 + i);
      AppLog.instance.bump('sniffer.captured', delta: 1000 + i);
      AppLog.instance.bump('probe.counter.$i', delta: 100 + i);
    }
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await pumpPage(tester);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    // 往下滚能滚到日志行，说明日志没被诊断卡盖住。
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(findLog('403 站点拒绝'), findsOneWidget);
  });

  testWidgets('关键字搜索按 tag 与正文匹配', (WidgetTester tester) async {
    await pumpPage(tester);

    await tester.enterText(find.byType(TextField), '403');
    await tester.pump();

    expect(logRows(tester), 1);
    expect(findLog('403 站点拒绝'), findsOneWidget);
  });

  testWidgets('搜索不到时给出提示', (WidgetTester tester) async {
    await pumpPage(tester);

    await tester.enterText(find.byType(TextField), '不存在的关键字');
    await tester.pump();

    expect(logRows(tester), 0);
    expect(find.text('没有匹配的日志'), findsOneWidget);
  });

  testWidgets('级别过滤只看警告以上', (WidgetTester tester) async {
    await pumpPage(tester);

    await tester.tap(find.byTooltip('按级别过滤'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('警告以上').last);
    await tester.pumpAndSettle();

    expect(logRows(tester), 2);
    expect(findLog('捕获到 m3u8 资源'), findsNothing);
  });

  testWidgets('级别过滤只看错误', (WidgetTester tester) async {
    await pumpPage(tester);

    await tester.tap(find.byTooltip('按级别过滤'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('仅错误').last);
    await tester.pumpAndSettle();

    expect(logRows(tester), 1);
    expect(findLog('403 站点拒绝'), findsOneWidget);
  });

  testWidgets('导出后直接进应用内预览，不再只弹分享面板', (WidgetTester tester) async {
    await pumpPage(tester);

    // 导出要写真实文件，fake async 下推不动，必须放到 runAsync 里等。
    await tester.runAsync(() async {
      await tester.tap(find.byTooltip('导出为 txt'));
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    dismissAppToast();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(LogViewPage), findsOneWidget);
  });

  testWidgets('更多菜单里有导出记录入口', (WidgetTester tester) async {
    await pumpPage(tester);

    await tester.tap(find.byTooltip('更多'));
    await tester.pumpAndSettle();
    expect(find.text('导出记录'), findsOneWidget);

    await tester.tap(find.text('导出记录'));
    await tester.pumpAndSettle();

    expect(find.byType(LogExportsPage), findsOneWidget);
  });
}

/// 日志正文在 [SelectableText.rich] 的 TextSpan 里，普通 `find.textContaining`
/// 认不出来，得自己摊平了找。
Finder findLog(String needle) => find.byWidgetPredicate((Widget widget) {
  if (widget is! SelectableText) return false;
  final String text = widget.textSpan?.toPlainText() ?? widget.data ?? '';
  return text.contains(needle);
});

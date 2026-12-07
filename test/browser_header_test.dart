import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sniffingbrowser/features/browser/presentation/browser_header.dart';

Future<void> _pumpHeader(
  WidgetTester tester,
  Size size, {
  Brightness brightness = Brightness.light,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(
        theme: ThemeData(brightness: brightness),
        home: Scaffold(
          body: Column(
            children: <Widget>[
              BrowserHeader(onNavigate: (String value) {}),
              const Spacer(),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  testWidgets('顶栏分两层：上面导航与地址栏，下面功能入口', (WidgetTester tester) async {
    await _pumpHeader(tester, const Size(390, 844));

    // 第一层
    expect(find.byType(TextField), findsOneWidget);
    expect(find.byTooltip('后退'), findsOneWidget);
    expect(find.byTooltip('前进'), findsOneWidget);
    expect(find.byTooltip('刷新'), findsOneWidget);

    // 第二层
    // 设计稿复刻后第二行只有图标，入口改用 tooltip 定位。
    expect(find.byTooltip('下载队列'), findsOneWidget);
    expect(find.byTooltip('设置'), findsOneWidget);
    // 日志只留「设置 → 排查」一个入口，顶栏不再有虫形图标。
    expect(find.byTooltip('诊断日志'), findsNothing);
    expect(find.byIcon(Icons.bug_report_outlined), findsNothing);
    // 页签入口只数网页页签，起始页不算 —— 停在起始页时就是 0。
    expect(find.byTooltip('页签（0 个）'), findsOneWidget);

    // 嗅探入口在右下角悬浮按钮上，不在顶栏（见 sniff_fab_test.dart）。
    expect(find.text('嗅探'), findsNothing);

    final Offset field = tester.getCenter(find.byType(TextField));
    final Offset settings = tester.getCenter(find.byTooltip('设置'));
    final Offset download = tester.getCenter(find.byTooltip('下载队列'));

    // 功能入口整体在地址栏下方，且设置与下载同一行。
    expect(settings.dy, greaterThan(field.dy));
    expect(download.dy, greaterThan(field.dy));
    expect((settings.dy - download.dy).abs(), lessThan(1));

    // 功能按钮（下载、设置）靠右，设置在最右。
    expect(download.dx, lessThan(settings.dx));

    // 两层加起来不该比原来的 52px 单层高太多。
    final double headerHeight = tester
        .getSize(find.byType(BrowserHeader))
        .height;
    expect(headerHeight, lessThan(110));
  });

  testWidgets('窄屏 320 宽不溢出', (WidgetTester tester) async {
    await _pumpHeader(tester, const Size(320, 640));

    expect(tester.takeException(), isNull);
    expect(find.byTooltip('下载队列'), findsOneWidget);
  });

  testWidgets('深色主题下底部手势条区域跟随页面底色，不留白', (
    WidgetTester tester,
  ) async {
    await _pumpHeader(
      tester,
      const Size(390, 844),
      brightness: Brightness.dark,
    );

    final AnnotatedRegion<SystemUiOverlayStyle> region = tester.widget(
      find.descendant(
        of: find.byType(BrowserHeader),
        matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
      ),
    );
    final SystemUiOverlayStyle style = region.value;
    final Color surface = Theme.of(
      tester.element(find.byType(BrowserHeader)),
    ).colorScheme.surface;

    expect(style.systemNavigationBarColor, surface);
    expect(style.systemNavigationBarContrastEnforced, isFalse);
    expect(style.systemNavigationBarIconBrightness, Brightness.light);
  });

  testWidgets('浅色主题下底部手势条区域为白底深图标', (
    WidgetTester tester,
  ) async {
    await _pumpHeader(tester, const Size(390, 844));

    final AnnotatedRegion<SystemUiOverlayStyle> region = tester.widget(
      find.descendant(
        of: find.byType(BrowserHeader),
        matching: find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
      ),
    );
    final SystemUiOverlayStyle style = region.value;

    expect(style.systemNavigationBarColor, Colors.white);
    expect(style.systemNavigationBarContrastEnforced, isFalse);
    expect(style.systemNavigationBarIconBrightness, Brightness.dark);
  });
}

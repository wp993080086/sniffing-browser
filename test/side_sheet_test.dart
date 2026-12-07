import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sniffingbrowser/core/theme/drawer_sheet.dart';
import 'package:sniffingbrowser/features/sniffer/presentation/resource_panel.dart';

const Size _screen = Size(1024, 768);

Future<void> _pumpApp(WidgetTester tester, Widget child) {
  tester.view.physicalSize = _screen;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  return tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(home: Scaffold(body: Center(child: child))),
    ),
  );
}

void main() {
  testWidgets('侧边面板贴右、宽 420、全高', (WidgetTester tester) async {
    await _pumpApp(
      tester,
      Builder(
        builder: (BuildContext context) => ElevatedButton(
          onPressed: () => showSideSheet<void>(
            context: context,
            builder: (BuildContext context) =>
                const Center(child: Text('侧栏内容')),
          ),
          child: const Text('打开'),
        ),
      ),
    );

    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();

    final Rect rect = tester.getRect(find.text('侧栏内容'));
    // 内容在面板正中，面板宽 420、贴右、全高 → 内容中心 x = 1024 - 210。
    expect(rect.center.dx, closeTo(_screen.width - 210, 1));
    expect(rect.center.dy, closeTo(_screen.height / 2, 1));
  });

  testWidgets('侧边面板点遮罩可关闭', (WidgetTester tester) async {
    await _pumpApp(
      tester,
      Builder(
        builder: (BuildContext context) => ElevatedButton(
          onPressed: () => showSideSheet<void>(
            context: context,
            builder: (BuildContext context) =>
                const Center(child: Text('侧栏内容')),
          ),
          child: const Text('打开'),
        ),
      ),
    );

    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
    expect(find.text('侧栏内容'), findsOneWidget);

    // 点左侧遮罩区域（面板只占右侧 420）。
    await tester.tapAt(const Offset(100, 100));
    await tester.pumpAndSettle();
    expect(find.text('侧栏内容'), findsNothing);
  });

  testWidgets('侧栏模式隐藏 grabber，底部模式保留', (WidgetTester tester) async {
    Future<void> pumpPanel(bool sideSheet) async {
      tester.view.physicalSize = _screen;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: ResourcePanel(sideSheet: sideSheet),
            ),
          ),
        ),
      );
      await tester.pump();
    }

    await pumpPanel(true);
    expect(find.byKey(const ValueKey<String>('resource_panel_grabber')),
        findsNothing);

    await pumpPanel(false);
    expect(find.byKey(const ValueKey<String>('resource_panel_grabber')),
        findsOneWidget);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sniffingbrowser/core/platform/desktop_window.dart';
import 'package:sniffingbrowser/core/theme/confirm_dialog.dart';

void main() {
  /// 打开关窗确认框，并把它返回的 Future 交给 [capture]。
  ///
  /// 不能用 async 直接返回那个 Future —— async 会自动展开 Future，
  /// 导致弹窗还没点按钮就被 await，测试卡住。
  Future<void> pumpDialog(
    WidgetTester tester,
    void Function(Future<DesktopCloseAction?> result) capture,
  ) async {
    late Future<DesktopCloseAction?> result;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: Builder(
              builder: (BuildContext context) => ElevatedButton(
                onPressed: () {
                  result = showDesktopCloseDialog(context);
                },
                child: const Text('打开'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
    capture(result);
  }

  testWidgets('关窗确认框只有最小化与直接退出两个选项，无取消',
      (WidgetTester tester) async {
    await pumpDialog(tester, (_) {});

    expect(find.text('是否退出应用？'), findsOneWidget);
    expect(find.text('最小化到托盘'), findsOneWidget);
    expect(find.text('直接退出'), findsOneWidget);
    // 没有通用确认框的「取消」按钮。
    expect(find.text('取消'), findsNothing);
  });

  testWidgets('点最小化到托盘返回 minimizeToTray', (WidgetTester tester) async {
    late Future<DesktopCloseAction?> result;
    await pumpDialog(tester, (Future<DesktopCloseAction?> value) {
      result = value;
    });

    await tester.tap(find.text('最小化到托盘'));
    await tester.pumpAndSettle();

    expect(await result, DesktopCloseAction.minimizeToTray);
  });

  testWidgets('点直接退出返回 quit', (WidgetTester tester) async {
    late Future<DesktopCloseAction?> result;
    await pumpDialog(tester, (Future<DesktopCloseAction?> value) {
      result = value;
    });

    await tester.tap(find.text('直接退出'));
    await tester.pumpAndSettle();

    expect(await result, DesktopCloseAction.quit);
  });

  testWidgets('确认框用统一的遮罩色', (WidgetTester tester) async {
    await pumpDialog(tester, (_) {});

    final ModalRoute<dynamic>? route = ModalRoute.of(
      tester.element(find.text('是否退出应用？')),
    );
    expect(route, isNotNull);
    expect(route!.barrierColor, dlgMaskColor);
  });

  testWidgets('托盘左键点击（Windows 派发 MouseDown）会恢复并显示窗口',
      (WidgetTester tester) async {
    final TestDefaultBinaryMessengerBinding binding =
        TestDefaultBinaryMessengerBinding.instance;
    final List<MethodCall> calls = <MethodCall>[];
    Future<Object?> handler(MethodCall call) async {
      calls.add(call);
      if (call.method == 'isMinimized') return false;
      return null;
    }

    const MethodChannel windowChannel = MethodChannel('window_manager');
    binding.defaultBinaryMessenger
        .setMockMethodCallHandler(windowChannel, handler);
    addTearDown(() =>
        binding.defaultBinaryMessenger.setMockMethodCallHandler(windowChannel, null));

    DesktopWindowService.instance.onTrayIconMouseDown();
    // restoreFromTray 会写一条日志，日志批量 flush 有 400ms 定时器，
    // 不推进时钟会在测试收尾时留下 pending timer。
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(calls.any((MethodCall c) => c.method == 'show'), isTrue);
    expect(calls.any((MethodCall c) => c.method == 'focus'), isTrue);
  });

  test('托盘右键会主动弹出菜单', () async {
    final TestDefaultBinaryMessengerBinding binding =
        TestDefaultBinaryMessengerBinding.instance;
    final List<MethodCall> calls = <MethodCall>[];
    Future<Object?> handler(MethodCall call) async {
      calls.add(call);
      return null;
    }

    const MethodChannel trayChannel = MethodChannel('tray_manager');
    binding.defaultBinaryMessenger
        .setMockMethodCallHandler(trayChannel, handler);
    addTearDown(() =>
        binding.defaultBinaryMessenger.setMockMethodCallHandler(trayChannel, null));

    DesktopWindowService.instance.onTrayIconRightMouseDown();
    await Future<void>.delayed(Duration.zero);

    // Windows 插件右键只发事件，菜单必须由应用层主动弹出。
    expect(calls.any((MethodCall c) => c.method == 'popUpContextMenu'), isTrue);
  });

  test('初始化会拦截关窗并装配托盘', () async {
    // flutter test 跑在当前宿主（Windows）上，PlatformInfo 会判定为 Windows，
    // initialize 会真正走插件通道。用假 handler 接住，断言调用序列。
    final TestDefaultBinaryMessengerBinding binding =
        TestDefaultBinaryMessengerBinding.instance;
    final List<MethodCall> calls = <MethodCall>[];
    Future<Object?> handler(MethodCall call) async {
      calls.add(call);
      return null;
    }

    const MethodChannel windowChannel = MethodChannel('window_manager');
    const MethodChannel trayChannel = MethodChannel('tray_manager');
    binding.defaultBinaryMessenger
      ..setMockMethodCallHandler(windowChannel, handler)
      ..setMockMethodCallHandler(trayChannel, handler);
    addTearDown(() {
      binding.defaultBinaryMessenger
        ..setMockMethodCallHandler(windowChannel, null)
        ..setMockMethodCallHandler(trayChannel, null);
    });

    await DesktopWindowService.instance.initialize();

    // 拦截关窗的动作必须发生。
    expect(
      calls.any((MethodCall c) =>
          c.method == 'setPreventClose' && c.arguments['isPreventClose'] == true),
      isTrue,
    );
    // 托盘图标与右键菜单必须装配。
    final MethodCall? iconCall = calls.cast<MethodCall?>().firstWhere(
          (MethodCall? c) => c?.method == 'setIcon',
          orElse: () => null,
        );
    expect(iconCall, isNotNull);
    expect(iconCall!.arguments['iconPath'], contains('tray_icon.ico'));
    final MethodCall? menuCall = calls.cast<MethodCall?>().firstWhere(
          (MethodCall? c) => c?.method == 'setContextMenu',
          orElse: () => null,
        );
    expect(menuCall, isNotNull);
    expect(menuCall!.arguments.toString(), contains('显示主界面'));
    expect(menuCall.arguments.toString(), contains('退出'));
  });
}

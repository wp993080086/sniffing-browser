import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sniffingbrowser/core/platform/back_navigation.dart';
import 'package:sniffingbrowser/core/theme/app_toast.dart';

/// 拿一个存活的 WidgetRef 给 BackNavigation 用。
class _RefProbe extends ConsumerStatefulWidget {
  const _RefProbe({required this.onReady});

  final void Function(WidgetRef ref) onReady;

  @override
  ConsumerState<_RefProbe> createState() => _RefProbeState();
}

class _RefProbeState extends ConsumerState<_RefProbe> {
  @override
  void initState() {
    super.initState();
    widget.onReady(ref);
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

void main() {
  late WidgetRef ref;

  // 返回决策会打日志，AppLog 有 400ms 的 flush 定时器。tearDown 晚于
  // widget tree dispose，timer 检查在那之前就报了，所以在每个测试末尾 pump
  // 跨过 500ms 让定时器自然触发。
  Future<void> settleLogs(WidgetTester tester) async {
    // toastification 用 postFrameCallback 入列，先 settling 完才有 item 可关。
    await tester.pumpAndSettle();
    dismissAppToast();
    // 插件关闭时还会留一个短延迟用于释放 item，跨过去再结束测试。
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> pumpApp(WidgetTester tester, {Widget? secondary}) async {
    await tester.pumpWidget(
      ProviderScope(
        child: AppToastHost(
          child: MaterialApp(
            navigatorKey: appNavigatorKey,
            home: Navigator(
              onGenerateRoute: (RouteSettings settings) {
                return MaterialPageRoute<void>(
                  builder: (BuildContext context) => Scaffold(
                    body: Column(
                      children: <Widget>[
                        _RefProbe(onReady: (WidgetRef value) => ref = value),
                        ?secondary,
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // 测试环境里 primaryFocus 可能残留，先清掉避免误走「收键盘」分支。
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    BackNavigation.resetConfirm();
  }

  testWidgets('首页首次返回拦截并提示，二次返回才最小化到后台', (WidgetTester tester) async {
    await pumpApp(tester);

    expect(await BackNavigation.handleBack(ref), isFalse, reason: '首次只提示');
    await tester.pumpAndSettle();
    expect(find.text('再按一次返回桌面'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing, reason: '退出提示不再走底部 SnackBar');
    expect(
      find.ancestor(
        of: find.text('再按一次返回桌面'),
        matching: find.byKey(const Key('appToast')),
      ),
      findsOneWidget,
      reason: '退出提示应居中显示',
    );

    expect(await BackNavigation.handleBack(ref), isTrue, reason: '二次才切后台');
    await tester.pumpAndSettle();
    expect(find.text('再按一次返回桌面'), findsNothing, reason: '切后台时移除提示');
    await settleLogs(tester);
  });

  testWidgets('超过确认窗口后重新计数', (WidgetTester tester) async {
    await pumpApp(tester);

    expect(await BackNavigation.handleBack(ref), isFalse);
    BackNavigation.resetConfirm();
    expect(await BackNavigation.handleBack(ref), isFalse, reason: '重置后重新算首次');
    await settleLogs(tester);
  });

  testWidgets('有二级页时先 pop 二级页，不退出', (WidgetTester tester) async {
    await pumpApp(tester);

    // 在导航栈里压一个二级页。
    appNavigatorKey.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const Text('二级页')),
    );
    await tester.pumpAndSettle();

    expect(await BackNavigation.handleBack(ref), isFalse);
    await tester.pumpAndSettle();
    expect(find.text('二级页'), findsNothing, reason: '二级页应被 pop');
    await settleLogs(tester);
  });

  testWidgets('键盘聚焦时先收键盘，不算退出确认', (WidgetTester tester) async {
    await pumpApp(tester);

    // 真正的输入框：EditableText 才是「键盘开着」的判据。
    await tester.pumpWidget(
      ProviderScope(
        child: AppToastHost(
          child: MaterialApp(
            navigatorKey: appNavigatorKey,
            home: Scaffold(
              body: Column(
                children: <Widget>[
                  _RefProbe(onReady: (WidgetRef value) => ref = value),
                  const TextField(autofocus: true),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final FocusNode fieldFocus = tester
        .widget<EditableText>(find.byType(EditableText))
        .focusNode;
    expect(fieldFocus.hasFocus, isTrue, reason: '前置条件：输入框聚焦');

    expect(await BackNavigation.handleBack(ref), isFalse);
    expect(fieldFocus.hasFocus, isFalse, reason: '键盘应收起');
    await settleLogs(tester);
  });
}

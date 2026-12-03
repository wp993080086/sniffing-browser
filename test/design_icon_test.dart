import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sniffingbrowser/features/browser/presentation/design_icon.dart';

/// 用探针 Builder 在指定 brightness 下跑一次取色函数，同时记下当前主题色。
Future<(Color resolved, Color onSurface)> _probe(
  WidgetTester tester, {
  required Brightness brightness,
  Color? explicit,
}) async {
  late Color resolved;
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(brightness: brightness),
      home: Builder(
        key: const Key('probe'),
        builder: (BuildContext context) {
          resolved = resolveDesignIconColor(context, explicit);
          return const SizedBox.shrink();
        },
      ),
    ),
  );
  final Color onSurface = Theme.of(
    tester.element(find.byKey(const Key('probe'))),
  ).colorScheme.onSurface;
  return (resolved, onSurface);
}

void main() {
  testWidgets('浅色未传 color 用 text1', (WidgetTester tester) async {
    final (Color resolved, _) = await _probe(
      tester,
      brightness: Brightness.light,
    );
    expect(resolved, const Color(0xFF1C1E2B));
  });

  testWidgets('深色未传 color 用 onSurface', (WidgetTester tester) async {
    final (Color resolved, Color onSurface) = await _probe(
      tester,
      brightness: Brightness.dark,
    );
    expect(resolved, onSurface);
    expect(resolved, isNot(const Color(0xFF1C1E2B)));
  });

  testWidgets('显式传 color 不受主题影响', (WidgetTester tester) async {
    final (Color resolved, _) = await _probe(
      tester,
      brightness: Brightness.dark,
      explicit: Colors.green,
    );
    expect(resolved, Colors.green);
  });
}

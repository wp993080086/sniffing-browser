import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sniffingbrowser/app/providers.dart';
import 'package:sniffingbrowser/core/platform/storage_paths.dart';
import 'package:sniffingbrowser/features/downloader/data/download_queue.dart';
import 'package:sniffingbrowser/features/downloader/presentation/download_page.dart';

void main() {
  late Directory root;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('download_page_menu');
    await StoragePaths.initWithRoot(root);
  });

  tearDown(() async {
    if (await root.exists()) await root.delete(recursive: true);
  });

  testWidgets('页头三点菜单五项文案左对齐且不截断', (WidgetTester tester) async {
    // ProviderScope 销毁时会自己 dispose 覆盖进去的队列，别重复释放。
    final DownloadQueue queue = DownloadQueue();

    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          downloadQueueProvider.overrideWith((Ref ref) => queue),
        ],
        child: const MaterialApp(home: DownloadPage()),
      ),
    );
    await tester.tap(find.byTooltip('更多操作'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final List<Text> labels = tester
        .widgetList<Text>(
          find.descendant(
            of: find.byType(PopupMenuItem<String>),
            matching: find.byType(Text),
          ),
        )
        .toList();
    expect(labels.map((Text t) => t.data).toList(), <String?>[
      '全部开始',
      '全部暂停',
      '清空完成项',
      '清空失败项',
      '清空全部',
    ]);
    for (final Text label in labels) {
      // null 表示继承 DefaultTextStyle（默认左对齐），不能显式居中 / 右对齐。
      expect(
        label.textAlign == null || label.textAlign == TextAlign.start,
        isTrue,
      );
      expect(label.overflow, isNull);
    }
  });
}

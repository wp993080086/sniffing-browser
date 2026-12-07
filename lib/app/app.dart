import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/providers.dart';
import '../core/constants/app_constants.dart';
import '../core/platform/back_navigation.dart';
import '../core/theme/app_toast.dart';
import '../core/theme/app_theme.dart';
import '../features/browser/presentation/browser_page.dart';

class SniffingBrowserApp extends ConsumerStatefulWidget {
  const SniffingBrowserApp({super.key});

  @override
  ConsumerState<SniffingBrowserApp> createState() => _SniffingBrowserAppState();
}

class _SniffingBrowserAppState extends ConsumerState<SniffingBrowserApp> {
  @override
  void initState() {
    super.initState();
    // 恢复上次的转换 / 下载记录和历史、收藏。放在这里而不是 main()：
    // Provider 树在 runApp 之后才存在；也不能放进 build，否则每次重建都会
    // 再读一次磁盘。
    //
    // 设置放最前面：下载队列的代理与分片并发都是现取，但启动日志里先有
    // 「代理 xx、并发 x」才好排查后面的事。
    unawaited(ref.read(appSettingsProvider).load());
    unawaited(ref.read(transcodeQueueProvider).restore());
    unawaited(ref.read(downloadQueueProvider).restore());
    unawaited(ref.read(historyProvider).restore());
    unawaited(ref.read(bookmarkProvider).restore());

    // 原生返回键通道：Android 侧直接接管物理/手势返回，再问这里怎么处理。
    BackNavigation.register(ref);
  }

  @override
  Widget build(BuildContext context) {
    return AppToastHost(
      child: MaterialApp(
        title: AppConstants.appName,
        navigatorKey: appNavigatorKey,
        debugShowCheckedModeBanner: false,
        // 中文优先：engine 会把解析结果同步给 Android 的资源配置，WebView
        // 里的文字选择菜单（复制/全选）语言由它决定，缺省 en_US 会是英文。
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        supportedLocales: const <Locale>[Locale('zh'), Locale('en')],
        theme: buildAppTheme(Brightness.light),
        darkTheme: buildAppTheme(Brightness.dark),
        themeMode: ThemeMode.system,
        home: const BrowserPage(),
      ),
    );
  }
}

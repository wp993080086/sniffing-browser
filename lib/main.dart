import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'core/constants/app_constants.dart';
import 'core/logging/app_log.dart';
import 'core/platform/desktop_window.dart';
import 'core/platform/platform_info.dart';
import 'core/platform/storage_paths.dart';
import 'core/theme/app_theme.dart';
import 'features/browser/presentation/browser_header.dart';
import 'features/browser/presentation/home_page.dart';
import 'features/sniffer/presentation/sniff_fab.dart';

Future<void> main() async {
  // 整个启动流程放进 zone，才能捕获到异步链路里的未处理异常。
  // 不这么做的话，后台下载/嗅探里抛的错只会让任务静默失败，日志里什么都没有。
  runZonedGuarded<Future<void>>(
    () async {
      WidgetsFlutterBinding.ensureInitialized();

      // 先画一帧开屏（顶栏 + 起始页的真实组件），初始化期间不再是一片白。
      runApp(const ProviderScope(child: _SplashApp()));

      AppLog.instance.install();
      logInfo('Boot', '启动，平台=${PlatformInfo.displayName}');

      try {
        await StoragePaths.init();
        await AppLog.instance.attachFile();
      } catch (e, s) {
        // 路径初始化失败基本意味着存储不可用，继续启动只会在第一次下载时
        // 抛一个更难懂的错，不如直接把原因显示出来。
        logError('Boot', '存储初始化失败: $e\n$s');
        await AppLog.instance.flushNow();
        runApp(_FatalApp(message: e.toString()));
        return;
      }

      logInfo('Boot', '存储根目录: ${StoragePaths.root.path}');
      // Windows：拦截点 X 关窗 + 系统托盘。这里只做插件注册，尽早装好
      // 避免用户在这段间隙点 X 直接退出；弹窗要用的 navigator 上下文是
      // 点 X 那一刻才取，那时主界面已挂载。
      await DesktopWindowService.instance.initialize();
      // 日志是追加写的，跨多次启动之后没有分隔线就分不清哪段是哪次。
      AppLog.instance.banner(
        '启动 ${AppConstants.version} · ${PlatformInfo.displayName}',
      );
      runApp(const ProviderScope(child: SniffingBrowserApp()));
    },
    (Object error, StackTrace stack) {
      // zone 里漏出来的异常。记下来，不要让它静默消失。
      logError('Zone', '$error\n$stack');
    },
  );
}

/// 开屏页。直接渲染首页的真实结构（顶栏 + 起始页 + 嗅探 FAB），只禁掉交互：
/// logo 与首页用的是同一份布局代码，位置一致——初始化完成换回主界面时
/// 整棵树只是多了 WebView 和真实数据。开屏 logo 单独缩小到 56（首页仍 72），
/// 避免启动页视觉过重；系统 splash 图标同理用带留白的缩小版。
class _SplashApp extends StatelessWidget {
  const _SplashApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      themeMode: ThemeMode.system,
      home: IgnorePointer(
        child: Scaffold(
          // 结构对照 browser_page.dart：顶栏 + 网页区域（起始页盖在栈上 + FAB）
          body: Column(
            children: <Widget>[
              BrowserHeader(onNavigate: (_) {}),
              Expanded(
                child: Stack(
                  children: const <Widget>[
                    Positioned.fill(child: HomePage(logoSize: 56)),
                    SniffFab(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FatalApp extends StatelessWidget {
  const _FatalApp({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(Icons.error_outline, size: 40),
                const SizedBox(height: 12),
                const Text('存储目录初始化失败'),
                const SizedBox(height: 8),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

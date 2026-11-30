import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'core/constants/app_constants.dart';
import 'core/logging/app_log.dart';
import 'core/platform/platform_info.dart';
import 'core/platform/storage_paths.dart';
import 'core/theme/app_theme.dart';
import 'features/browser/presentation/design_icon.dart';

Future<void> main() async {
  // 整个启动流程放进 zone，才能捕获到异步链路里的未处理异常。
  // 不这么做的话，后台下载/嗅探里抛的错只会让任务静默失败，日志里什么都没有。
  runZonedGuarded<Future<void>>(
    () async {
      WidgetsFlutterBinding.ensureInitialized();

      // 先画一帧开屏（logo + 应用名），初始化期间不再是一片白。
      runApp(const _SplashApp());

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

/// 开屏页。稿子没有对应设计，用品牌渐变圆角底 + radar 图标 + 应用名做 logo；
/// 只在初始化完成前显示，初始化完直接整棵换成主界面。
class _SplashApp extends StatelessWidget {
  const _SplashApp();

  @override
  Widget build(BuildContext context) {
    final bool isDark =
        MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: isDark ? const Color(0xFF17182B) : AppColors.fill1,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Container(
                width: 76,
                height: 76,
                decoration: const BoxDecoration(
                  // 稿子 --gradient-brand：自下而上 accent → brand
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: <Color>[AppColors.accent5, AppColors.brand5],
                  ),
                  borderRadius: BorderRadius.all(Radius.circular(20)),
                ),
                child: const Center(
                  child: DesignIcon('radar', size: 40, color: Colors.white),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                AppConstants.appName,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white : AppColors.text1,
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

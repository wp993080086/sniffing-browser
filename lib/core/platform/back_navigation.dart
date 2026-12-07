import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers.dart';
import '../../features/browser/providers/tab_manager.dart';
import '../logging/app_log.dart';
import '../theme/app_toast.dart';

/// 系统返回（物理键 / 手势）统一入口。
///
/// 为什么不放 Flutter 的 `PopScope`：
/// - Android 13+ 预测式返回与 `flutter_inappwebview` 的 PlatformView 都会抢
///   返回事件，`PopScope` 在真机上收不到回调；
/// - 首页「再按一次退出」调用 `SystemNavigator.pop()` 时，pop 事件会被自己
///   `canPop: false` 的 PopScope 再拦一次，形成自锁，永远退不出去。
///
/// 现在由 Android 原生层接管返回键，通过 MethodChannel 问这里该怎么做；
/// Dart 返回 `true` 表示「确认离开界面」，原生才 moveTaskToBack(true) 切后台。
/// 桌面端没有原生通道，仍由 PopScope 调 [handleBack] 走同一套决策。
class BackNavigation {
  const BackNavigation._();

  static const MethodChannel _channel = MethodChannel(
    'sniffingbrowser/back_navigation',
  );

  /// 首页双击退出的确认窗口。
  static const Duration exitConfirmWindow = Duration(seconds: 2);

  // 重复回调去重由 Android 原生层的 handling 标志负责，Dart 侧不再设保护窗口：
  // 否则用户快速双击退出（<350ms）会被误判成重复回调吞掉。

  static DateTime? _lastHomeBack;
  static bool _registered = false;

  /// 在应用启动时注册一次。传 [ref] 以便每次返回都读最新的页签状态。
  static void register(WidgetRef ref) {
    if (_registered) return;
    _registered = true;
    _channel.setMethodCallHandler((MethodCall call) async {
      if (call.method != 'backPressed') {
        logWarn('Back', '未知返回通道调用: ${call.method}');
        return false;
      }
      return handleBack(ref);
    });
    logInfo('Back', '原生返回通道已注册');
  }

  /// 处理一次系统返回。
  ///
  /// 返回 `true` = 确认离开界面（Android 切后台，桌面端退出）；
  /// `false` = 已拦截（收键盘 / 退二级页 / 网页后退 / 关页签 / 首页首次提示）。
  static Future<bool> handleBack(WidgetRef ref) async {
    // 键盘开着时先收键盘，不算一次退出确认。
    // 关键：只看「有可编辑输入框聚焦」——primaryFocus 平时总是某个
    // FocusScopeNode 且 hasFocus=true，拿它判断会把所有返回都当成收键盘吞掉。
    final FocusNode? focus = FocusManager.instance.primaryFocus;
    final bool editing =
        (focus?.hasFocus ?? false) &&
        focus!.context != null &&
        focus.context!.findAncestorWidgetOfExactType<EditableText>() != null;
    if (editing) {
      focus.unfocus();
      logInfo('Back', '返回：先收起键盘');
      return false;
    }

    // 二级页（收藏 / 历史 / 设置 / 视频解析等）盖在 BrowserPage 上时，
    // 原生接管后 Flutter 不会自动 pop，这里主动退回一层。
    final NavigatorState? navigator = appNavigatorKey.currentState;
    if (navigator != null && navigator.canPop()) {
      logInfo('Back', '返回：pop 二级页');
      navigator.pop();
      return false;
    }

    final TabManager tabs = ref.read(tabManagerProvider);
    if (tabs.isHomeActive) {
      final DateTime now = DateTime.now();
      final DateTime? last = _lastHomeBack;
      if (last != null && now.difference(last) <= exitConfirmWindow) {
        _lastHomeBack = null;
        dismissAppToast();
        logInfo('Back', '返回：首页二次确认，最小化到后台');
        return true;
      }
      _lastHomeBack = now;
      logInfo('Back', '返回：首页首次，提示再按一次返回桌面');
      showAppToast('再按一次返回桌面');
      return false;
    }

    _lastHomeBack = null;
    logInfo('Back', '返回：网页后退或关页签');
    await tabs.handleBack();
    return false;
  }

  /// 切到别的页签时重置首页双击计数，避免拿离开前的那次凑双击。
  static void resetConfirm() {
    _lastHomeBack = null;
    dismissAppToast();
  }
}

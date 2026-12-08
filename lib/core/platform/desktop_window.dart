import 'dart:async';

import 'package:flutter/material.dart';
import 'package:tray_manager/tray_manager.dart';
import 'package:window_manager/window_manager.dart';

import '../constants/app_constants.dart';
import '../logging/app_log.dart';
import '../theme/app_toast.dart';
import '../theme/confirm_dialog.dart';
import 'platform_info.dart';

/// 点窗口关闭按钮后的两个去向。
enum DesktopCloseAction { minimizeToTray, quit }

/// Windows 桌面窗口生命周期：拦截点 X 关闭 + 系统托盘。
///
/// 为什么不用 PopScope：桌面端点标题栏 X 走的是 native close 事件，
/// Flutter 的 PopScope 收不到。只有 window_manager 的
/// setPreventClose(true) 能拦住，再把决定权通过 onWindowClose 交给这里。
class DesktopWindowService with WindowListener, TrayListener {
  DesktopWindowService._();
  static final DesktopWindowService instance = DesktopWindowService._();

  static const String _trayKeyShow = 'show';
  static const String _trayKeyQuit = 'quit';

  bool _initialized = false;
  bool _dialogShowing = false;

  /// 仅在 Windows 初始化。其余平台是空操作，避免给移动端引入插件调用。
  Future<void> initialize() async {
    if (!PlatformInfo.isWindowsDesktop || _initialized) return;
    _initialized = true;
    try {
      await windowManager.ensureInitialized();
      // 关键：拦住 native close，点 X 改为走 onWindowClose 回调。
      await windowManager.setPreventClose(true);
      windowManager.addListener(this);

      // 托盘图标必须落在 flutter_assets 下（插件在 Windows 上按此拼路径）。
      await trayManager.setIcon('assets/app/tray_icon.ico');
      await trayManager.setToolTip(AppConstants.appName);
      await trayManager.setContextMenu(
        Menu(
          items: <MenuItem>[
            MenuItem(key: _trayKeyShow, label: '显示主界面'),
            MenuItem.separator(),
            MenuItem(key: _trayKeyQuit, label: '退出'),
          ],
        ),
      );
      trayManager.addListener(this);
      logInfo('Window', '桌面关窗拦截与系统托盘已就绪');
    } catch (e, s) {
      logError('Window', '桌面窗口初始化失败: $e\n$s');
    }
  }

  @override
  void onWindowClose() {
    unawaited(_handleClose());
  }

  Future<void> _handleClose() async {
    if (_dialogShowing) return;
    final BuildContext? context = appNavigatorKey.currentContext;
    if (context == null) {
      // 启动早期拿不到界面，窗口已被拦住又弹不出确认框，直接退出兜底。
      await quit();
      return;
    }
    _dialogShowing = true;
    try {
      final DesktopCloseAction? action = await showDesktopCloseDialog(context);
      if (action == DesktopCloseAction.minimizeToTray) {
        await minimizeToTray();
      } else if (action == DesktopCloseAction.quit) {
        await quit();
      }
      // null = 用户按了 ESC 关掉弹窗。保持窗口原样，不替用户做退出决定；
      // 想走可以再点一次 X。
    } finally {
      _dialogShowing = false;
    }
  }

  Future<void> minimizeToTray() async {
    logInfo('Window', '关窗：最小化到托盘');
    await windowManager.hide();
  }

  Future<void> quit() async {
    logInfo('Window', '关窗：直接退出');
    // destroy 不受 preventClose 影响，仍先解除拦截更保险。
    await windowManager.setPreventClose(false);
    await windowManager.destroy();
  }

  Future<void> restoreFromTray() async {
    if (await windowManager.isMinimized()) await windowManager.restore();
    await windowManager.show();
    await windowManager.focus();
    logInfo('Window', '托盘：恢复窗口');
  }

  /// Windows 插件右键只派发这个事件，不会自己弹出菜单，必须在这里主动弹。
  /// 菜单内容由 initialize 里的 setContextMenu 装配（显示主界面 / 退出）。
  @override
  void onTrayIconRightMouseDown() {
    unawaited(trayManager.popUpContextMenu());
  }

  /// Windows 的 tray_manager 把左键点击派发成 MouseDown（其它平台是 MouseUp），
  /// 两个都接上，避免点托盘图标没反应。
  @override
  void onTrayIconMouseDown() {
    unawaited(restoreFromTray());
  }

  @override
  void onTrayIconMouseUp() {
    unawaited(restoreFromTray());
  }

  @override
  void onTrayMenuItemClick(MenuItem menuItem) {
    switch (menuItem.key) {
      case _trayKeyShow:
        unawaited(restoreFromTray());
      case _trayKeyQuit:
        unawaited(quit());
    }
  }
}

/// 关窗确认框：只有「最小化到托盘 / 直接退出」两个选项，不给取消。
Future<DesktopCloseAction?> showDesktopCloseDialog(BuildContext context) {
  return showDialog<DesktopCloseAction>(
    context: context,
    barrierDismissible: false,
    barrierColor: dlgMaskColor,
    builder: (BuildContext context) => AlertDialog(
      title: const Text('是否退出应用？'),
      content: const Text('最小化到托盘后，可从右下角托盘图标恢复。'),
      actions: <Widget>[
        TextButton(
          onPressed: () =>
              Navigator.of(context).pop(DesktopCloseAction.minimizeToTray),
          child: const Text('最小化到托盘'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(DesktopCloseAction.quit),
          child: const Text('直接退出'),
        ),
      ],
    ),
  );
}

import 'package:flutter/material.dart';

/// 设计稿主题色，取值一一对应 `design/mobile/base.css` 的 CSS 变量。
///
/// 命名保持设计稿口径（brand-5、accent-5 等），方便对照稿子查色。
class AppColors {
  const AppColors._();

  // 品牌渐变两端：自下而上 accent → brand（FAB、主按钮、进度条、开关）
  static const Color brand5 = Color(0xFF7579FF);
  static const Color accent5 = Color(0xFFB224EF);

  // 品牌色阶（浅底深字）
  static const Color brand1 = Color(0xFFF2F1FF);
  static const Color brand2 = Color(0xFFE4E6FF);
  static const Color brand3 = Color(0xFFC8CAFF);
  static const Color brand4 = Color(0xFFA2A6FF);
  static const Color brand6 = Color(0xFF5C60EC);
  static const Color brand8 = Color(0xFF34389B);

  // 强调色浅底
  static const Color accent1 = Color(0xFFFBEFFF);

  // 功能色：前景 / 浅底
  static const Color success = Color(0xFF2BA471);
  static const Color successBg = Color(0xFFE3F8EE);
  static const Color warning = Color(0xFFE37318);
  static const Color warningBg = Color(0xFFFFF1E0);
  static const Color error = Color(0xFFD54941);
  static const Color errorBg = Color(0xFFFDECEC);
  static const Color info = Color(0xFF3461FA);
  static const Color infoBg = Color(0xFFEAF0FF);

  // 中性色
  static const Color text1 = Color(0xFF1C1E2B);

  /// text-2 在稿子里是 text-1 的 62% 不透明度
  static const Color text2 = Color(0x9E1C1E2B);

  /// text-3 是 text-1 的 40% 不透明度
  static const Color text3 = Color(0x661C1E2B);
  static const Color border = Color(0xFFE6E8F2);
  static const Color borderStrong = Color(0xFFD5D8E6);
  static const Color fill1 = Color(0xFFF4F5FB);
  static const Color fill2 = Color(0xFFEEF0F7);

  /// 深色语义前景。深色卡片底是 scheme.surfaceContainerHighest，
  /// 直接用浅色的 success/warning/error/info 对比度不够，统一提亮一档。
  static const Color darkSuccess = Color(0xFF63D8A0);
  static const Color darkWarning = Color(0xFFFFB26B);
  static const Color darkError = Color(0xFFFF8E86);
  static const Color darkInfo = Color(0xFF8EA9FF);
}

/// 应用主题。浅色按设计稿 token 拼装；深色沿用品牌色播种，
/// 稿子未定义深色规范，等有规范再对齐。
ThemeData buildAppTheme(Brightness brightness) {
  final ColorScheme scheme;
  if (brightness == Brightness.light) {
    scheme = ColorScheme.light(
      primary: AppColors.brand5,
      onPrimary: Colors.white,
      primaryContainer: AppColors.brand1,
      onPrimaryContainer: AppColors.brand6,
      secondary: AppColors.accent5,
      onSecondary: Colors.white,
      secondaryContainer: AppColors.accent1,
      onSecondaryContainer: Color(0xFF9A16D8),
      error: AppColors.error,
      onError: Colors.white,
      errorContainer: AppColors.errorBg,
      surface: Colors.white,
      onSurface: AppColors.text1,
      surfaceContainerHighest: AppColors.fill2,
      onSurfaceVariant: AppColors.text2,
      outline: AppColors.border,
      outlineVariant: AppColors.border,
    );
  } else {
    scheme = ColorScheme.fromSeed(
      seedColor: AppColors.brand5,
      brightness: brightness,
    );
  }

  final bool isDark = brightness == Brightness.dark;

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    visualDensity: VisualDensity.adaptivePlatformDensity,
    // 这三处必须按 brightness 分支：组件层已逐处做 isDark，但页面底色和
    // 默认 AppBar / Divider 走的是全局 ThemeData；写死浅色就是「浅底白字」。
    scaffoldBackgroundColor: isDark ? scheme.surface : AppColors.fill1,
    appBarTheme: AppBarTheme(
      backgroundColor: isDark ? scheme.surface : Colors.white,
      foregroundColor: isDark ? scheme.onSurface : AppColors.text1,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: isDark ? scheme.onSurface : AppColors.text1,
        fontSize: 18,
        fontWeight: FontWeight.w600,
      ),
    ),
    dividerTheme: DividerThemeData(
      color: isDark ? scheme.outlineVariant : AppColors.border,
      thickness: 1,
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    // 平台视图（WebView）无法被 SnapshotWidget 光栅化：zoom 转场对被盖住的
    // 路由做快照时，WebView 的原生视图会脱离 Flutter 场景直接浮在最上层，
    // 这就是「首页按钮打开二级页时闪现已打开页面」。关掉快照让路由子树按
    // 普通方式逐帧绘制（WebView 本身在转场期间已被 Offstage 停绘）。
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: <TargetPlatform, PageTransitionsBuilder>{
        TargetPlatform.android: ZoomPageTransitionsBuilder(
          allowSnapshotting: false,
        ),
        TargetPlatform.windows: ZoomPageTransitionsBuilder(
          allowSnapshotting: false,
        ),
      },
    ),
  );
}

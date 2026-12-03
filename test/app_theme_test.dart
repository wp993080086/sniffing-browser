import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sniffingbrowser/core/theme/app_theme.dart';

void main() {
  group('buildAppTheme 全局色随明暗分流', () {
    final ThemeData light = buildAppTheme(Brightness.light);
    final ThemeData dark = buildAppTheme(Brightness.dark);

    test('scaffold 背景：浅色 fill1，深色 surface', () {
      expect(light.scaffoldBackgroundColor, AppColors.fill1);
      expect(dark.scaffoldBackgroundColor, dark.colorScheme.surface);
      expect(dark.scaffoldBackgroundColor, isNot(AppColors.fill1));
    });

    test('AppBar：深色用 surface 底 + onSurface 前景/标题', () {
      expect(light.appBarTheme.backgroundColor, Colors.white);
      expect(light.appBarTheme.titleTextStyle?.color, AppColors.text1);

      expect(dark.appBarTheme.backgroundColor, dark.colorScheme.surface);
      expect(dark.appBarTheme.foregroundColor, dark.colorScheme.onSurface);
      expect(
        dark.appBarTheme.titleTextStyle?.color,
        dark.colorScheme.onSurface,
      );
    });

    test('Divider：深色用 outlineVariant', () {
      expect(light.dividerTheme.color, AppColors.border);
      expect(dark.dividerTheme.color, dark.colorScheme.outlineVariant);
    });

    test('深色语义前景比浅色版更亮，避免深底上对比度不足', () {
      expect(
        AppColors.darkSuccess.computeLuminance(),
        greaterThan(AppColors.success.computeLuminance()),
      );
      expect(
        AppColors.darkWarning.computeLuminance(),
        greaterThan(AppColors.warning.computeLuminance()),
      );
      expect(
        AppColors.darkError.computeLuminance(),
        greaterThan(AppColors.error.computeLuminance()),
      );
      expect(
        AppColors.darkInfo.computeLuminance(),
        greaterThan(AppColors.info.computeLuminance()),
      );
    });
  });
}

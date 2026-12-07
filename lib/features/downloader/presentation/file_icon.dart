import 'dart:io';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../browser/presentation/design_icon.dart';
import '../../sniffer/domain/media_type.dart';

/// 类型图标块的配色，对应稿子 `.f-icon` 的 purple / violet / green / blue。
class FileIconStyle {
  const FileIconStyle(this.background, this.icon, this.iconName);

  final Color background;
  final Color icon;
  final String iconName;
}

/// 按媒体类型给配色。分组口径与下载库 `groupFor` 一致：
/// 视频（含 HLS / DASH）→ film、音频 → music、图片 → image、其余 → file。
FileIconStyle fileIconStyleFor(MediaType type) => switch (type) {
  MediaType.video || MediaType.hls || MediaType.dash => const FileIconStyle(
    AppColors.brand1,
    AppColors.brand5,
    'media/film',
  ),
  MediaType.audio => const FileIconStyle(
    AppColors.accent1,
    Color(0xFF9A16D8),
    'media/music',
  ),
  MediaType.image => const FileIconStyle(
    AppColors.successBg,
    AppColors.success,
    'media/image',
  ),
  MediaType.other => const FileIconStyle(
    AppColors.infoBg,
    AppColors.info,
    'media/file',
  ),
};

/// 44×44 彩色图标块，对应稿子 `.f-icon`。
///
/// [thumbnailPath] 非空时显示本地图片缩略图（仅图片任务且已落盘才传），
/// 读取失败回退到类型图标。项目没有视频缩略图依赖，视频 / 音频一律用类型图标。
class FileIcon extends StatelessWidget {
  const FileIcon({super.key, required this.style, this.thumbnailPath});

  final FileIconStyle style;
  final String? thumbnailPath;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: isDark ? scheme.surfaceContainerHighest : style.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark
              ? scheme.outlineVariant
              : style.icon.withValues(alpha: 0.22),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: thumbnailPath != null
            ? Image.file(
                File(thumbnailPath!),
                fit: BoxFit.cover,
                errorBuilder:
                    (
                      BuildContext context,
                      Object error,
                      StackTrace? stackTrace,
                    ) => _fallbackIcon(),
              )
            : _fallbackIcon(),
      ),
    );
  }

  Widget _fallbackIcon() {
    return Center(
      child: DesignIcon(style.iconName, size: 21, color: style.icon),
    );
  }
}

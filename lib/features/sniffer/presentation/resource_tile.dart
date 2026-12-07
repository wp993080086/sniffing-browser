import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/theme/app_card.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/pressable.dart';
import '../../../core/utils/format_util.dart';
import '../../browser/presentation/design_icon.dart';
import '../data/thumbnail_cache.dart';
import '../domain/media_classifier.dart';
import '../domain/media_item.dart';
import '../domain/media_type.dart';
import 'download_action.dart';
import 'media_preview_page.dart';

/// 单条捕获结果，视觉对照 design/mobile/sniff.html 的 `.res-card`：
/// 与下载页 / 下载库任务卡同款（AppCard），缩略图 + 文件名/类型行 + 下载按钮。
class ResourceTile extends ConsumerWidget {
  const ResourceTile({super.key, required this.item});

  final MediaItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final MediaType type = item.type;
    // 多条 HLS 里按文件名猜主清单，弱提示，不影响下载器的实际解析。
    final bool isMaster =
        type == MediaType.hls &&
        MediaClassifier.isLikelyMasterPlaylist(item.url);

    // 稿子 .res-card:active { transform:scale(.985) }。
    // 点整行看预览，右侧按钮才是下载：列表里名字都长一个样，
    // 先看一眼比下完再删便宜。
    return PressableScale(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (BuildContext context) => MediaPreviewPage(item: item),
        ),
      ),
      scale: 0.985,
      // 卡片间距由列表 separator 提供，这里不再自带上下留白。
      child: AppCard(
        badge: isMaster ? const _MasterBadge() : null,
        child: Row(
          spacing: 12,
          children: <Widget>[
            _ResourceThumb(item: item),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                // 稿子 .res-kind margin-top:10。
                spacing: 10,
                children: <Widget>[
                  _TileText(
                    item.fileName ?? item.url,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                  Text(
                    <String>[
                      type.label,
                      if (item.contentLength != null)
                        FormatUtil.bytes(item.contentLength),
                      if (item.label != null) item.label!,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Theme.of(context).colorScheme.onSurfaceVariant
                          : AppColors.text3,
                    ),
                  ),
                ],
              ),
            ),
            _DownloadButton(item: item),
          ],
        ),
      ),
    );
  }
}

/// HLS 疑似主清单角标，贴卡片右上角，样式对齐下载任务卡的 _StatusBadge。
/// 深色下用深底 + 提亮的功能色，避免字色压在深底上糊成一片。
class _MasterBadge extends StatelessWidget {
  const _MasterBadge();

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isDark ? scheme.surfaceContainerHighest : AppColors.infoBg,
        borderRadius: const BorderRadius.only(
          topRight: Radius.circular(16),
          bottomLeft: Radius.circular(8),
        ),
        border: Border(
          left: BorderSide(
            color: isDark ? scheme.outlineVariant : AppColors.border,
          ),
          bottom: BorderSide(
            color: isDark ? scheme.outlineVariant : AppColors.border,
          ),
        ),
      ),
      child: Text(
        '主清单',
        style: TextStyle(
          fontSize: 10,
          height: 1.0,
          fontWeight: FontWeight.w500,
          color: isDark ? AppColors.darkInfo : AppColors.info,
        ),
      ),
    );
  }
}

/// 文件名裁剪：13px 中字重、单行省略。
class _TileText extends StatelessWidget {
  const _TileText(
    this.text, {
    required this.fontSize,
    required this.fontWeight,
  });

  final String text;
  final double fontSize;
  final FontWeight fontWeight;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: Theme.of(context).brightness == Brightness.dark
            ? Theme.of(context).colorScheme.onSurface
            : AppColors.text1,
      ),
    );
  }
}

/// 右侧下载按钮，对应稿子 `.dl-btn`：36×36 圆角 12，brand-6 图标 20。
class _DownloadButton extends ConsumerWidget {
  const _DownloadButton({required this.item});

  final MediaItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color brand = Theme.of(context).brightness == Brightness.dark
        ? scheme.primary
        : AppColors.brand6;

    // 稿子 .dl-btn:active { transform:scale(.85); background:var(--brand-1) }
    return Tooltip(
      message: '下载',
      child: PressableScale(
        scale: 0.85,
        onTap: () => enqueueDownload(context, ref, item),
        pressedColor: Theme.of(context).brightness == Brightness.dark
            ? scheme.primaryContainer
            : AppColors.brand1,
        borderRadius: BorderRadius.circular(12),
        child: SizedBox(
          width: 36,
          height: 36,
          child: Center(child: DesignIcon('media/download', size: 20, color: brand)),
        ),
      ),
    );
  }
}

/// 列表左侧的缩略图，对应稿子 `.thumb`：48×48 圆角 12、品牌渐变浅底 +
/// brand-2 描边；取到真图时整块铺满裁切。
///
/// 取不到图（403、超时、格式不支持、鸿蒙未接原生抽帧）时一律退回类型图标，
/// 不显示 loading，也不显示破图 —— 列表里几十条同时转圈比没有图更难看。
class _ResourceThumb extends ConsumerStatefulWidget {
  const _ResourceThumb({required this.item});

  final MediaItem item;

  @override
  ConsumerState<_ResourceThumb> createState() => _ResourceThumbState();
}

class _ResourceThumbState extends ConsumerState<_ResourceThumb> {
  static const double _size = 48;

  /// null 表示这个类型本来就没有缩略图（音频 / HLS / DASH / 其它）。
  Future<Uint8List?>? _future;

  @override
  void initState() {
    super.initState();
    _future = _start();
  }

  @override
  void didUpdateWidget(covariant _ResourceThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 列表复用 State 时 item 会换人，不重新取图就会串图。
    if (oldWidget.item.id != widget.item.id) {
      _future = _start();
    }
  }

  Future<Uint8List?>? _start() {
    final ThumbnailCache cache = ref.read(thumbnailCacheProvider);
    if (!cache.supports(widget.item.type)) return null;
    return cache.get(widget.item);
  }

  @override
  Widget build(BuildContext context) {
    final Future<Uint8List?>? future = _future;
    if (future == null) return _iconBox(context);

    return SizedBox(
      width: _size,
      height: _size,
      child: FutureBuilder<Uint8List?>(
        future: future,
        // 已经取过的直接出图，避免滚回来闪一下图标。
        initialData: ref.read(thumbnailCacheProvider).peek(widget.item.id),
        builder: (BuildContext context, AsyncSnapshot<Uint8List?> snapshot) {
          final Uint8List? bytes = snapshot.data;
          if (bytes == null) return _iconBox(context);
          return ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.memory(
              bytes,
              width: _size,
              height: _size,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder:
                  (BuildContext context, Object error, StackTrace? stack) =>
                      _iconBox(context),
            ),
          );
        },
      ),
    );
  }

  /// 类型图标兜底块，对应稿子 `.thumb` 的渐变浅底样式。
  Widget _iconBox(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: _size,
      height: _size,
      decoration: BoxDecoration(
        // 稿子 --gradient-brand-soft：accent 8% → brand 8%，自下而上
        gradient: const LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: <Color>[Color(0x14B224EF), Color(0x147579FF)],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? scheme.outlineVariant : AppColors.brand2,
        ),
      ),
      child: Center(
        child: DesignIcon(
          _iconFor(widget.item.type),
          size: 22,
          color: isDark ? scheme.primary : AppColors.brand5,
        ),
      ),
    );
  }
}

/// 类型兜底图标，对应稿子：图片 image / 视频与 HLS film / 音频 music /
/// DASH layers / 其它 file。
String _iconFor(MediaType type) {
  switch (type) {
    case MediaType.image:
      return 'media/image';
    case MediaType.audio:
      return 'media/music';
    case MediaType.video:
    case MediaType.hls:
      return 'media/film';
    case MediaType.dash:
      return 'media/layers';
    case MediaType.other:
      return 'media/file';
  }
}

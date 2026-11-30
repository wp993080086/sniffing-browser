import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/platform/storage_paths.dart';
import '../../../core/theme/app_bar.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/pressable.dart';
import '../../../core/utils/format_util.dart';
import '../../browser/presentation/design_icon.dart';
import '../data/storage_manager.dart';

/// 应用私有目录的存储管理。
///
/// 只统计和清理私有 `downloads/` / `tmp/`。已导出到相册 / 音乐 / 下载目录的
/// MediaStore 副本不归应用管，这里既不统计也不删除。
class StoragePage extends ConsumerStatefulWidget {
  const StoragePage({super.key});

  @override
  ConsumerState<StoragePage> createState() => _StoragePageState();
}

class _StoragePageState extends ConsumerState<StoragePage> {
  StorageUsage? _usage;
  bool _cleaning = false;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
  }

  Future<void> _refresh() async {
    final StorageUsage usage = await const StorageManager().scan(
      tasks: ref.read(downloadQueueProvider).tasks,
      jobs: ref.read(transcodeQueueProvider).jobs,
    );
    if (!mounted) return;
    setState(() => _usage = usage);
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          duration: const Duration(seconds: 3),
          persist: false,
        ),
      );
  }

  Future<bool> _confirm({
    required String title,
    required String message,
    required String action,
  }) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        // 默认整屏居中偏下观感（按钮区把视觉重心压低了），整体上移一点
        alignment: const Alignment(0, -0.1),
        title: Text(title),
        content: Text(message),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(action),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _clean({bool temp = false, bool orphan = false}) async {
    if (_cleaning) return;
    final bool ok = await _confirm(
      title: temp ? '清理临时分片' : '清理无主文件',
      message: temp
          ? '只清理不属于未完成 / 失败任务的临时分片，'
                '正在下载和等待续传的任务不受影响。'
          : '只删除下载目录里没有下载或转换记录引用的文件，'
                '包括已经移除记录后剩下的孤儿文件。'
                '已导出到相册 / 音乐的副本不受影响。',
      action: '确认清理',
    );
    if (!ok || !mounted) return;

    setState(() => _cleaning = true);
    final StorageCleanResult result = await const StorageManager().clean(
      tasks: ref.read(downloadQueueProvider).tasks,
      jobs: ref.read(transcodeQueueProvider).jobs,
      temp: temp,
      orphan: orphan,
    );
    if (!mounted) return;
    setState(() => _cleaning = false);
    await _refresh();
    if (!mounted) return;
    _toast(
      result.count == 0
          ? '没有需要清理的文件'
          : '已清理 ${result.count} 项，释放 ${FormatUtil.bytes(result.freed)}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final StorageUsage? usage = _usage;

    return Scaffold(
      appBar: AppAppBar(
        titleText: '存储管理',
        actions: <Widget>[
          // 稿子 appbar 右侧的刷新 icon-btn：38×38，按下 scale .9 + fill-2 底
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: PressableScale(
              scale: 0.9,
              onTap: () => unawaited(_refresh()),
              pressedColor: _pressedColor(context),
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 38,
                height: 38,
                child: Center(
                  child: DesignIcon(
                    'refresh',
                    size: 20,
                    color: _iconColor(context),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        // 稿子 .page-body.pad，底部留 40
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: <Widget>[
          const _SectionLabel('占用'),
          _UsageCard(usage: usage),
          const SizedBox(height: 8),
          const _SectionLabel('清理'),
          if (usage != null && usage.cleanableTempBytes > 0)
            const Padding(
              padding: EdgeInsets.fromLTRB(2, 0, 2, 8),
              child: Text(
                '清理期间如果有新下载开始，先暂停下载再清理更稳妥。',
                style: TextStyle(
                  fontSize: 11,
                  height: 1.5,
                  color: AppColors.warning,
                ),
              ),
            ),
          _Group(
            rows: <_CleanRow>[
              _CleanRow(
                icon: const _RI(_IconVariant.purple, 'broom'),
                title: '清理可安全清理的临时分片',
                desc: usage == null
                    ? '统计中…'
                    : '${usage.cleanableTempCount} 项 · '
                          '${FormatUtil.bytes(usage.cleanableTempBytes)}',
                enabled:
                    _cleaning || usage == null || usage.cleanableTempCount == 0,
                onTap: () => unawaited(_clean(temp: true)),
              ),
              _CleanRow(
                icon: const _RI(_IconVariant.red, 'trash'),
                title: '清理无主文件',
                desc: usage == null
                    ? '统计中…'
                    : '${usage.orphanCount} 个文件 · '
                          '${FormatUtil.bytes(usage.orphanBytes)}',
                enabled: _cleaning || usage == null || usage.orphanCount == 0,
                onTap: () => unawaited(_clean(orphan: true)),
              ),
            ],
          ),
          // 稿子 .bottom-note：私有目录路径加粗提示
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 12, 2, 0),
            child: Text.rich(
              TextSpan(
                text: '私有目录：',
                style: TextStyle(
                  fontSize: 11,
                  height: 1.8,
                  color: _descColor(context),
                ),
                children: <InlineSpan>[
                  TextSpan(
                    text: StoragePaths.root.path,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: _iconColor(context),
                    ),
                  ),
                  const TextSpan(
                    text:
                        '\n系统应用信息里的「清除缓存」通常不清这里；'
                        '「清除数据」或卸载会删掉全部下载、设置和登录态。',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _pressedColor(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Theme.of(context).brightness == Brightness.dark
        ? scheme.surfaceContainerHighest
        : AppColors.fill2;
  }

  Color _iconColor(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Theme.of(context).brightness == Brightness.dark
        ? scheme.onSurfaceVariant
        : AppColors.text2;
  }

  Color _descColor(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Theme.of(context).brightness == Brightness.dark
        ? scheme.onSurfaceVariant
        : AppColors.text3;
  }
}

/// 稿子 `.sec-label`：12px 品牌色分组小标题。
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 4, 2, 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
          color: AppColors.brand6,
        ),
      ),
    );
  }
}

/// 稿子 `.usage-card`：品牌渐变浅底占用卡，大数字 + 四行明细。
class _UsageCard extends StatelessWidget {
  const _UsageCard({required this.usage});

  final StorageUsage? usage;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color accent = isDark ? scheme.primary : AppColors.brand6;
    final StorageUsage? usage = this.usage;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        // 稿子 --gradient-brand-soft：两层 8% 品牌色
        gradient: const LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.topCenter,
          colors: <Color>[Color(0x14B224EF), Color(0x147579FF)],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? scheme.primary.withValues(alpha: 0.3)
              : AppColors.brand2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            usage == null ? '统计中…' : FormatUtil.bytes(usage.totalBytes),
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w600,
              color: accent,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '应用私有目录合计，不含已导出副本',
            style: TextStyle(fontSize: 11, color: _descColor(context)),
          ),
          if (usage != null) ...<Widget>[
            const SizedBox(height: 10),
            _UsageRow(
              label: '下载 / 转换产物',
              value: FormatUtil.bytes(usage.productBytes),
              note: '${usage.productCount} 个文件',
              showTopDivider: false,
            ),
            _UsageRow(
              label: '断点缓存 .part',
              value: FormatUtil.bytes(usage.partialBytes),
              note: '${usage.partialCount} 个文件',
            ),
            _UsageRow(
              label: '无主文件',
              value: FormatUtil.bytes(usage.orphanBytes),
              note: '${usage.orphanCount} 个文件',
            ),
            _UsageRow(
              label: '临时分片',
              value: FormatUtil.bytes(usage.tempBytes),
              note: '${usage.tempCount} 项',
              showTopDivider: true,
            ),
          ],
        ],
      ),
    );
  }

  Color _descColor(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Theme.of(context).brightness == Brightness.dark
        ? scheme.onSurfaceVariant
        : AppColors.text3;
  }
}

/// 稿子 `.usage-row`：左标签、右「数值 + 小注」，行间淡品牌色分隔线。
class _UsageRow extends StatelessWidget {
  const _UsageRow({
    required this.label,
    required this.value,
    required this.note,
    this.showTopDivider = true,
  });

  final String label;
  final String value;
  final String note;

  /// 首行不画上分隔线（稿子用 `.usage-row + .usage-row` 只给行间画线）。
  final bool showTopDivider;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color accent = isDark ? scheme.primary : AppColors.brand6;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 2),
      decoration: showTopDivider
          ? const BoxDecoration(
              border: Border(
                // 稿子分隔线：rgba(117,121,255,.14)
                top: BorderSide(color: Color(0x247579FF)),
              ),
            )
          : null,
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                color: isDark ? scheme.onSurface : AppColors.text1,
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                value,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: accent,
                ),
              ),
              Text(
                note,
                style: TextStyle(fontSize: 10, color: _descColor(context)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Color _descColor(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Theme.of(context).brightness == Brightness.dark
        ? scheme.onSurfaceVariant
        : AppColors.text3;
  }
}

/// 稿子 `.ri` 配色。清理区用到 purple / red 两种。
enum _IconVariant { purple, red }

(Color, Color) _riColors(_IconVariant variant) => switch (variant) {
  // 稿子 .ri.purple: brand-1 底 brand-5 图标
  _IconVariant.purple => (AppColors.brand1, AppColors.brand5),
  // .ri.red: error-bg 底 error 图标
  _IconVariant.red => (AppColors.errorBg, AppColors.error),
};

/// 稿子 `.ri`：36×36 圆角图标块，边框为图标色 22%。
class _RI extends StatelessWidget {
  const _RI(this.variant, this.iconName);

  final _IconVariant variant;
  final String iconName;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final (_, Color fg) = _riColors(variant);
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: isDark
            ? Theme.of(context).colorScheme.surfaceContainerHighest
            : _riColors(variant).$1,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: fg.withValues(alpha: 0.22)),
      ),
      child: Center(child: DesignIcon(iconName, size: 18, color: fg)),
    );
  }
}

/// 稿子 `.group`：白底圆角卡，包裹两行清理入口。
class _Group extends StatelessWidget {
  const _Group({required this.rows});

  final List<_CleanRow> rows;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark
            ? Theme.of(context).colorScheme.surfaceContainerHighest
            : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? Theme.of(context).colorScheme.outlineVariant
              : AppColors.border,
        ),
        boxShadow: isDark
            ? null
            : const <BoxShadow>[
                // 稿子 --shadow-1: 0 1px 4px rgba(31,35,58,.06)
                BoxShadow(
                  color: Color(0x0F1F233A),
                  offset: Offset(0, 1),
                  blurRadius: 4,
                ),
              ],
      ),
      child: Column(
        children: <Widget>[
          for (final (int i, _CleanRow row) in rows.indexed) ...<Widget>[
            if (i > 0) const Divider(height: 1),
            row,
          ],
        ],
      ),
    );
  }
}

/// 稿子 `.row`：图标块 + 标题/描述 + chevron；`:active` 只垫 fill-1 底色。
/// 没有可清理内容或清理进行中时整行压暗、不响应点击。
class _CleanRow extends StatelessWidget {
  const _CleanRow({
    required this.icon,
    required this.title,
    required this.desc,
    required this.enabled,
    required this.onTap,
  });

  final _RI icon;
  final String title;
  final String desc;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color descColor = isDark ? scheme.onSurfaceVariant : AppColors.text3;

    final Widget row = Padding(
      padding: const EdgeInsets.all(14),
      child: Row(
        spacing: 12,
        children: <Widget>[
          icon,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: isDark ? scheme.onSurface : AppColors.text1,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  desc,
                  style: TextStyle(fontSize: 11, height: 1.5, color: descColor),
                ),
              ],
            ),
          ),
          DesignIcon('chevron-right', size: 16, color: descColor),
        ],
      ),
    );

    if (!enabled) return Opacity(opacity: 0.45, child: row);
    return PressableScale(
      // 稿子 .row:active 只变底色，不缩放
      scale: 1.0,
      onTap: onTap,
      pressedColor: isDark ? scheme.surfaceContainerHighest : AppColors.fill1,
      child: row,
    );
  }
}

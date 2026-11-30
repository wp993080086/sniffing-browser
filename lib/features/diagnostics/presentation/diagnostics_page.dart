import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/logging/app_log.dart';
import '../../../core/platform/platform_info.dart';
import '../../../core/theme/app_bar.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/pressable.dart';
import '../../browser/presentation/design_icon.dart';
import '../data/log_exporter.dart';
import 'log_exports_page.dart';
import 'log_view_page.dart';

/// 日志页：看日志、搜索、导出 txt。
///
/// 存在的理由很实际：嗅探“抓不到东西”或者下载静默失败时，界面上看不出是哪条
/// 通道断了。计数器能一眼判断：
/// - `cdp.responseReceived` 为 0 → CDP 没挂上
/// - `sniffer.shouldIntercept` 为 0 → 原生回调没来
/// - 两者都有但 `sniffer.captured` 为 0 → 分类器把所有东西都过滤掉了
///
/// 页面只展示内存里的最近 [AppLog.maxEntries] 条（实时）；导出才把磁盘上的历史
/// 一并带上——崩溃重开之后，内存已经空了，现场只剩在文件里。
///
/// 导出不再直接弹系统分享面板，而是先进入应用内预览（[LogViewPage]）：手机上
/// 分享面板只负责把文件送出去，看不到内容，而排错第一步恰恰是“看一眼”。
class DiagnosticsPage extends StatefulWidget {
  const DiagnosticsPage({super.key});

  @override
  State<DiagnosticsPage> createState() => _DiagnosticsPageState();
}

/// 级别过滤。排错时最常用的是「只看警告以上」，全部 800 条没人翻得完。
enum _LevelFilter {
  all('全部级别'),
  warnUp('警告以上'),
  errorOnly('仅错误');

  const _LevelFilter(this.label);

  final String label;
}

class _DiagnosticsPageState extends State<DiagnosticsPage> {
  final TextEditingController _search = TextEditingController();
  _LevelFilter _level = _LevelFilter.all;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppAppBar(
        titleText: '运行日志',
        actions: <Widget>[
          // 稿子 appbar 的三个 icon-btn（筛选 / 导出 / 更多）；
          // 菜单样式与首页搜索引擎切换菜单一致（_MenuIconButton）
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: _MenuIconButton<_LevelFilter>(
              iconName: 'filter',
              tooltip: '按级别过滤',
              entries: <(_LevelFilter, String, bool)>[
                for (final _LevelFilter value in _LevelFilter.values)
                  (value, value.label, value == _level),
              ],
              onSelected: (_LevelFilter value) =>
                  setState(() => _level = value),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            // 导出中的转圈占用同一个按钮位，导出期间不可再点
            child: Tooltip(
              message: '导出为 txt',
              child: PressableScale(
                scale: 0.9,
                onTap: _exporting ? null : _export,
                pressedColor: _pressedColor(context),
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 38,
                  height: 38,
                  child: Center(
                    child: _exporting
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        // 导出 = 把日志存到本机，用 download 而不是 upload
                        : DesignIcon(
                            'download',
                            size: 20,
                            color: _iconColor(context),
                          ),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 2, right: 12),
            child: _MenuIconButton<String>(
              iconName: 'more',
              tooltip: '更多',
              entries: const <(String, String, bool)>[
                ('copy', '复制当前日志', false),
                ('files', '导出记录', false),
                ('clear', '清空日志', false),
              ],
              onSelected: (String value) {
                switch (value) {
                  case 'copy':
                    _copy();
                  case 'files':
                    _openExports();
                  default:
                    _clear();
                }
              },
            ),
          ),
        ],
      ),
      body: AnimatedBuilder(
        animation: AppLog.instance,
        builder: (BuildContext context, Widget? _) {
          final List<LogEntry> shown = _filtered();
          return Column(
            children: <Widget>[
              _SearchField(controller: _search),
              _ChannelCard(shown: shown.length),
              if (shown.isEmpty)
                Expanded(
                  child: Center(
                    child: Text(
                      _search.text.trim().isEmpty && _level == _LevelFilter.all
                          ? '暂无日志'
                          : '没有匹配的日志',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                )
              else
                Expanded(child: _LogList(entries: shown)),
            ],
          );
        },
      ),
    );
  }

  /// 过滤后按「新的在上」返回：出问题时不用滚到底部找最后一条。
  List<LogEntry> _filtered() {
    final String query = _search.text.trim().toLowerCase();
    final List<LogEntry> result = <LogEntry>[];
    for (final LogEntry entry in AppLog.instance.entries) {
      if (!_levelAccepts(entry.level)) continue;
      if (query.isNotEmpty) {
        final String haystack = '${entry.tag} ${entry.message}'.toLowerCase();
        if (!haystack.contains(query)) continue;
      }
      result.add(entry);
    }
    return result.reversed.toList();
  }

  bool _levelAccepts(LogLevel level) {
    switch (_level) {
      case _LevelFilter.all:
        return true;
      case _LevelFilter.warnUp:
        return level == LogLevel.warn || level == LogLevel.error;
      case _LevelFilter.errorOnly:
        return level == LogLevel.error;
    }
  }

  Future<void> _export() async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final NavigatorState navigator = Navigator.of(context);
    setState(() => _exporting = true);
    try {
      // 导出的是全量（含磁盘历史），不是屏幕上过滤后的子集——排查要的是现场，
      // 不是当前搜索词的命中结果。
      final String text = await AppLog.instance.exportBundle();
      final File file = await LogExporter.write(text);

      if (!mounted) return;
      // 先把按钮恢复，而不是等预览页 pop 回来——它可能开着很久。
      setState(() => _exporting = false);
      messenger.showSnackBar(
        SnackBar(
          content: Text('已导出 ${LogExporter.labelOf(file)}'),
          duration: const Duration(seconds: 2),
        ),
      );
      // 导出完直接摊开给人看。以前手机上导出完只弹分享面板，用户连内容长
      // 什么样都看不到，等于把唯一的现场交出去了却没法自己读。
      await navigator.push(
        MaterialPageRoute<void>(
          builder: (BuildContext context) =>
              LogViewPage(path: file.path, title: LogExporter.labelOf(file)),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(
          content: Text('导出失败：$e'),
          duration: const Duration(seconds: 2),
        ),
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  void _openExports() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => const LogExportsPage(),
      ),
    );
  }

  Future<void> _copy() async {
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    final String text = await AppLog.instance.exportBundle();
    await Clipboard.setData(ClipboardData(text: text));
    messenger.showSnackBar(
      const SnackBar(
        content: Text('日志已复制到剪贴板'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  void _clear() {
    AppLog.instance.clear();
    AppLog.instance.resetCounters();
    setState(() {});
  }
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

/// 稿子 `.icon-btn`：38×38 圆角 12，按下 scale .9 + fill-2 底。
/// tooltip 由外层 PopupMenuButton / Tooltip 提供，这里不重复包。
class _AppBarIconButton extends StatelessWidget {
  const _AppBarIconButton({required this.iconName});

  final String iconName;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      scale: 0.9,
      pressedColor: _pressedColor(context),
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 38,
        height: 38,
        child: Center(
          child: DesignIcon(iconName, size: 20, color: _iconColor(context)),
        ),
      ),
    );
  }
}

/// 首页搜索引擎切换菜单同款：白底 12 圆角 + 1px 边、elevation 8、项高 38、
/// 选中项 brand-1 底 + 右侧勾。
class _MenuIconButton<T> extends StatelessWidget {
  const _MenuIconButton({
    required this.iconName,
    required this.tooltip,
    required this.entries,
    required this.onSelected,
  });

  final String iconName;
  final String tooltip;

  /// (值, 文案, 是否选中) 三元组；无选中态的菜单最后一项传 false。
  final List<(T, String, bool)> entries;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color brand = isDark ? scheme.primary : AppColors.brand6;

    return PopupMenuButton<T>(
      tooltip: tooltip,
      padding: EdgeInsets.zero,
      position: PopupMenuPosition.under,
      elevation: 8,
      color: isDark ? scheme.surfaceContainerHighest : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: isDark ? scheme.outline : AppColors.border),
      ),
      constraints: const BoxConstraints(minWidth: 150),
      onSelected: onSelected,
      itemBuilder: (BuildContext context) => <PopupMenuEntry<T>>[
        for (final (T value, String label, bool selected) in entries)
          PopupMenuItem<T>(
            value: value,
            height: 38,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: selected
                    ? (isDark ? scheme.primaryContainer : AppColors.brand1)
                    : null,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: <Widget>[
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                      color: selected
                          ? brand
                          : (isDark ? scheme.onSurface : AppColors.text1),
                    ),
                  ),
                  const Spacer(),
                  if (selected) DesignIcon('check', size: 15, color: brand),
                ],
              ),
            ),
          ),
      ],
      child: _AppBarIconButton(iconName: iconName),
    );
  }
}

/// 稿子 `.field`：44 高搜索输入框，search 图标 + focus 光晕，非空带清除钮。
class _SearchField extends StatefulWidget {
  const _SearchField({required this.controller});

  final TextEditingController controller;

  @override
  State<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<_SearchField> {
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocusChanged);
  }

  void _onFocusChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocusChanged);
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool focused = _focus.hasFocus;
    final Color iconColor = isDark ? scheme.onSurfaceVariant : AppColors.text3;

    // 稿子搜索框外层 padding: 12px 16px 0
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isDark ? scheme.surfaceContainerLowest : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            width: 1.5,
            color: focused
                ? (isDark ? scheme.primary : AppColors.brand5)
                : (isDark ? scheme.outlineVariant : AppColors.borderStrong),
          ),
          // 稿子 focus-within: box-shadow 0 0 0 3px rgba(117,121,255,.15)
          boxShadow: focused
              ? const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x267579FF),
                    blurRadius: 0,
                    spreadRadius: 3,
                  ),
                ]
              : null,
        ),
        child: Row(
          spacing: 8,
          children: <Widget>[
            DesignIcon('search', size: 18, color: iconColor),
            Expanded(
              child: TextField(
                controller: widget.controller,
                focusNode: _focus,
                autocorrect: false,
                // 点输入框以外的任意位置都收起键盘（默认行为在移动端不可靠）
                onTapOutside: (_) =>
                    FocusManager.instance.primaryFocus?.unfocus(),
                style: TextStyle(
                  fontSize: 14,
                  color: isDark ? scheme.onSurface : AppColors.text1,
                ),
                decoration: InputDecoration(
                  isCollapsed: true,
                  border: InputBorder.none,
                  hintText: '搜索域名、文件名、错误信息',
                  hintStyle: TextStyle(fontSize: 14, color: iconColor),
                ),
              ),
            ),
            if (widget.controller.text.isNotEmpty)
              PressableScale(
                scale: 0.85,
                onTap: widget.controller.clear,
                pressedColor: isDark
                    ? scheme.surfaceContainerHighest
                    : AppColors.fill2,
                borderRadius: BorderRadius.circular(9),
                child: const SizedBox(
                  width: 24,
                  height: 24,
                  child: Center(child: DesignIcon('close', size: 14)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 稿子 `.channel-card`：通道信息折叠卡，标题 + 等宽字体路径，点按展开计数。
class _ChannelCard extends StatefulWidget {
  const _ChannelCard({required this.shown});

  /// 当前过滤后可见的条数，跟总数一起显示，避免「怎么只剩几条」的疑惑。
  final int shown;

  @override
  State<_ChannelCard> createState() => _ChannelCardState();
}

class _ChannelCardState extends State<_ChannelCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color accent = isDark ? scheme.primary : AppColors.brand6;
    final Map<String, int> counters = AppLog.instance.counters;
    final List<MapEntry<String, int>> entries = counters.entries.toList()
      ..sort(
        (MapEntry<String, int> a, MapEntry<String, int> b) =>
            b.value.compareTo(a.value),
      );
    final int total = AppLog.instance.entries.length;
    final String channel = PlatformInfo.isWindowsDesktop ? 'CDP' : '原生回调';

    return Padding(
      // 稿子 .channel-card margin: 12px 16px 0
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: PressableScale(
        scale: 0.985,
        onTap: () => setState(() => _expanded = !_expanded),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDark ? scheme.surfaceContainerHighest : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark ? scheme.outlineVariant : AppColors.border,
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // 稿子 .ch-title：13/600，条数品牌色，右侧 chev-down
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        text: '${PlatformInfo.displayName} · 嗅探通道 $channel ',
                        children: <InlineSpan>[
                          TextSpan(
                            text: widget.shown == total
                                ? '$total 条'
                                : '${widget.shown}/$total 条',
                            style: TextStyle(color: accent),
                          ),
                        ],
                      ),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: isDark ? scheme.onSurface : AppColors.text1,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: _expanded ? 0.5 : 0,
                    duration: const Duration(milliseconds: 150),
                    child: DesignIcon('chev-down', size: 15, color: accent),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              // 稿子 .ch-path：10px mono，超长省略
              Text(
                AppLog.instance.logFile?.path ?? '日志文件不可用（仅内存记录）',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  fontFamily: 'monospace',
                  color: isDark ? scheme.onSurfaceVariant : AppColors.text3,
                ),
              ),
              if (_expanded) ...<Widget>[
                const SizedBox(height: 8),
                if (entries.isEmpty)
                  Text(
                    '暂无计数。打开一个网页后回到这里看。',
                    style: TextStyle(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                    ),
                  )
                else
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: entries.map((MapEntry<String, int> e) {
                      final bool zero = e.value == 0;
                      return Chip(
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        label: Text(
                          '${e.key}  ${e.value}',
                          style: TextStyle(
                            fontSize: 10,
                            color: zero ? scheme.onSurfaceVariant : null,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LogList extends StatelessWidget {
  const _LogList({required this.entries});

  final List<LogEntry> entries;

  @override
  Widget build(BuildContext context) {
    // 稿子 .log-list：padding 12 16 90（底部留手势条空间）
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 90),
      itemCount: entries.length,
      itemBuilder: (BuildContext context, int index) {
        final LogEntry entry = entries[index];
        return _LogRow(
          entry: entry,
          // 列表是倒序的，跨天的分隔要看「下一条」也就是 index+1。
          showDate:
              index == entries.length - 1 ||
              !_sameDay(entry.time, entries[index + 1].time),
        );
      },
    );
  }

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}

class _LogRow extends StatelessWidget {
  const _LogRow({required this.entry, required this.showDate});

  final LogEntry entry;

  /// 与相邻一条不在同一天时，把日期写在时间前面。
  final bool showDate;

  Color _timeColor(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Theme.of(context).brightness == Brightness.dark
        ? scheme.onSurfaceVariant
        : AppColors.text3;
  }

  /// 稿子 `.lv`：info 用品牌色，warn / err 用对应功能色。
  Color _levelColor(BuildContext context, {required bool forTag}) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    switch (entry.level) {
      case LogLevel.error:
        return isDark ? scheme.error : AppColors.error;
      case LogLevel.warn:
        return AppColors.warning;
      case LogLevel.info:
        // 稿子 info 级：级别列 brand-6，tag 列 brand-8
        return isDark
            ? scheme.primary
            : (forTag ? AppColors.brand8 : AppColors.brand6);
      case LogLevel.debug:
        return isDark ? scheme.onSurfaceVariant : AppColors.text3;
    }
  }

  String get _time {
    String two(int v) => v.toString().padLeft(2, '0');
    final String clock =
        '${two(entry.time.hour)}:${two(entry.time.minute)}:'
        '${two(entry.time.second)}';
    if (!showDate) return clock;
    return '${two(entry.time.month)}-${two(entry.time.day)} $clock';
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    // 稿子 .log-line：mono 11px 行高 1.65，纵向行距 3
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 14,
            padding: const EdgeInsets.only(top: 1),
            child: Text(
              entry.level.tag,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: _levelColor(context, forTag: false),
                fontFamily: 'monospace',
              ),
            ),
          ),
          SizedBox(
            width: showDate ? 92 : 62,
            child: Text(
              _time,
              style: TextStyle(
                fontSize: 11,
                height: 1.65,
                color: _timeColor(context),
                fontFamily: 'monospace',
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SelectableText.rich(
              TextSpan(
                children: <InlineSpan>[
                  TextSpan(
                    text: '${entry.tag} ',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: _levelColor(context, forTag: true),
                    ),
                  ),
                  // 稿子 .msg：恒为 text-1，超长换行
                  TextSpan(text: entry.message),
                ],
              ),
              style: TextStyle(
                fontSize: 11,
                height: 1.65,
                color: isDark ? scheme.onSurface : AppColors.text1,
                fontFamily: 'monospace',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

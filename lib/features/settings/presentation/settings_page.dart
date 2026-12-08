import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/platform/platform_info.dart';
import '../../../core/theme/app_bar.dart';
import '../../../core/theme/app_toast.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/confirm_dialog.dart';
import '../../../core/theme/group_card.dart';
import '../../../core/theme/pressable.dart';
import '../../../core/theme/section_label.dart';
import '../../browser/presentation/design_icon.dart';
import '../../browser/providers/tab_manager.dart';
import '../../diagnostics/presentation/diagnostics_page.dart';
import '../data/app_settings.dart';
import 'login_state_page.dart';
import 'site_rules_page.dart';
import 'storage_page.dart';

/// 设置页。入口在顶栏第二层的齿轮。
///
/// 分区按「改了会立刻影响下一次请求」优先排：网络（站点规则 / 登录态）、
/// 下载（并发、完成后动作、续传）、存储、排查（日志）、代理。
class SettingsPage extends ConsumerStatefulWidget {
  const SettingsPage({super.key});

  @override
  ConsumerState<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends ConsumerState<SettingsPage> {
  late final TextEditingController _proxyController;
  late final TextEditingController _sizeController;
  late int _concurrency;
  late bool _sizeInKb;

  @override
  void initState() {
    super.initState();
    final AppSettings settings = ref.read(appSettingsProvider);
    _proxyController = TextEditingController(text: settings.proxy);
    _concurrency = settings.segmentConcurrency;
    // 整 MB 时用 MB 显示，其余用 KB，省得看到 0.9765625 这种数。
    // 0（不过滤）留空，配合输入框的占位提示，比显示一个孤零零的 0 好懂。
    final int bytes = settings.minResourceSizeBytes;
    _sizeInKb = bytes % (1024 * 1024) != 0;
    _sizeController = TextEditingController(text: _sizeText(bytes));
  }

  @override
  void dispose() {
    _proxyController.dispose();
    _sizeController.dispose();
    super.dispose();
  }

  Future<void> _saveSize() async {
    final double? entered = double.tryParse(_sizeController.text.trim());
    final int bytes = entered == null || entered <= 0
        ? 0
        : (entered * (_sizeInKb ? 1024 : 1024 * 1024)).round();
    final AppSettings settings = ref.read(appSettingsProvider);
    await settings.setMinResourceSizeBytes(bytes);
  }

  /// 字节数转输入框文案。0 留空，其余按当前单位换算。
  String _sizeText(int bytes) {
    if (bytes <= 0) return '';
    return _sizeInKb
        ? (bytes / 1024).toStringAsFixed(0)
        : (bytes / (1024 * 1024)).toStringAsFixed(0);
  }

  /// 切换单位保持字节数不变：1 MB → 1024 KB，而不是变成 1 KB。
  Future<void> _changeSizeUnit(bool inKb) async {
    final double? entered = double.tryParse(_sizeController.text.trim());
    final int bytes = entered == null || entered <= 0
        ? 0
        : (entered * (_sizeInKb ? 1024 : 1024 * 1024)).round();
    setState(() => _sizeInKb = inKb);
    _sizeController.text = _sizeText(bytes);
    await _saveSize();
  }

  Future<void> _saveProxy() async {
    final AppSettings settings = ref.read(appSettingsProvider);
    await settings.setProxy(_proxyController.text);
    if (!mounted) return;
    showAppToast('已保存，新发起的请求立即生效');
  }

  @override
  Widget build(BuildContext context) {
    final AppSettings settings = ref.watch(appSettingsProvider);
    final SearchEngine searchEngine = ref
        .watch(tabManagerProvider)
        .searchEngine;
    final String envProxy = settings.envProxyRule.proxy;

    return Scaffold(
      appBar: const AppAppBar(titleText: '设置'),
      // 视口不随键盘压缩（压缩时 Scaffold 会给 body 移除 viewInsets，
      // 跟随逻辑就拿不到键盘高度了）；键盘高度由列表末尾的
      // _BottomInsetSpacer 补——订阅收在那个小组件里，inset 每帧变化
      // 只重建它，整页重建一次就要掉一串帧。
      resizeToAvoidBottomInset: false,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        children: <Widget>[
          const SectionLabel('浏览器'),
          GroupCard(
            rows: <_SettingRow>[
              _SettingRow(
                icon: const _RI(_IconVariant.blue, 'common/search'),
                title: '搜索引擎',
                help: '首页输入框里的关键词用哪个引擎搜索。',
                desc: searchEngine.label,
                onTap: () => _pickSearchEngine(searchEngine),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const SectionLabel('网络'),
          GroupCard(
            rows: <_SettingRow>[
              _SettingRow(
                icon: const _RI(_IconVariant.purple, 'settings/rule'),
                title: '站点规则',
                help:
                    '只有自动请求头搞不定的站点才需要在这里加规则，'
                    '可针对某个域名自定义请求头。',
                desc: '${settings.siteRules.length} 条',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (BuildContext context) => const SiteRulesPage(),
                  ),
                ),
              ),
              _SettingRow(
                icon: const _RI(_IconVariant.blue, 'settings/key'),
                title: '登录态管理',
                help:
                    '登录后下载就不用重复填头的那套，'
                    '浏览器里登录过的站点可直接复用。',
                desc: '查看 / 清除网站 Cookie',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (BuildContext context) => const LoginStatePage(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const SectionLabel('下载'),
          GroupCard(
            rows: <_SettingRow>[
              _SettingRow(
                icon: const _RI(_IconVariant.violet, 'media/layers'),
                title: '分片并发',
                help:
                    '频繁出现「第 N 个分片失败」通常是被 CDN 限流，'
                    '调到 3 或更低再试；网络很好时调高到 8~10 能快一些。',
                desc: 'HLS 任务同时下载分片数',
                trailing: _Stepper(
                  value: _concurrency,
                  min: AppSettings.minSegmentConcurrency,
                  max: AppSettings.maxSegmentConcurrency,
                  onChanged: (int value) {
                    setState(() => _concurrency = value);
                    settings.setSegmentConcurrency(value);
                  },
                ),
              ),
              _SettingRow(
                icon: const _RI(_IconVariant.purple, 'media/download'),
                title: '下载完成后',
                desc: settings.afterDownload.label,
                onTap: () => _pickAfterDownload(settings),
              ),
              _SettingRow(
                title: '重启后自动续传',
                help: '断点续传，不重新开始。',
                desc: '未下完的任务在下次启动时接着下',
                trailing: _DesignSwitch(
                  value: settings.autoResume,
                  onChanged: settings.setAutoResume,
                ),
              ),
              _SettingRow(
                title: '过滤小资源',
                help:
                    '捕获后先发一个 HEAD 请求读大小，小于阈值的不进列表，'
                    '读不到就照常显示。只作用于图片 / 视频 / 音频；'
                    'HLS 的清单只有几 KB，不代表视频大小，不受影响。',
                desc: '留空或填 0 表示不过滤，改完对新捕获的资源生效',
                below: _SizeInput(
                  controller: _sizeController,
                  inKb: _sizeInKb,
                  onUnitChanged: (bool inKb) =>
                      unawaited(_changeSizeUnit(inKb)),
                  onSave: _saveSize,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const SectionLabel('代理'),
          _ProxyCard(controller: _proxyController, onSave: _saveProxy),
          if (envProxy.isNotEmpty) _Hint('环境变量里读到 $envProxy，留空时用它。'),
          const SizedBox(height: 20),
          const SectionLabel('存储'),
          GroupCard(
            rows: <_SettingRow>[
              _SettingRow(
                icon: const _RI(_IconVariant.green, 'media/hard-drive'),
                title: '存储管理',
                desc: '查看下载 / 转换 / 临时文件占用并清理',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (BuildContext context) => const StoragePage(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const SectionLabel('排查'),
          GroupCard(
            rows: <_SettingRow>[
              _SettingRow(
                icon: const _RI(_IconVariant.orange, 'settings/log'),
                title: '运行日志',
                desc: '出错时看现场，可导出为 txt',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (BuildContext context) => const DiagnosticsPage(),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const SectionLabel('关于'),
          const _AboutCard(),
          // 列表末尾：常规留白 + 键盘高度（键盘弹出时代理卡要能滚上来）
          const _BottomInsetSpacer(),
        ],
      ),
    );
  }

  /// 选「下载完成后」的动作。桌面端不列导出：产物本来就在下载目录，
  /// 再「导出」只是原地多拷一份。
  Future<void> _pickAfterDownload(AppSettings settings) async {
    final List<AfterDownload> options = AfterDownload.values
        .where(
          (AfterDownload value) =>
              value != AfterDownload.export || PlatformInfo.isMobile,
        )
        .toList();
    final AfterDownload? picked = await showDialog<AfterDownload>(
      context: context,
      // 稿子 .dlg-mask：rgba(23,24,43,.5)
      barrierColor: dlgMaskColor,
      builder: (BuildContext context) => _AfterDownloadDialog(
        current: settings.afterDownload,
        options: options,
      ),
    );
    if (picked != null) await settings.setAfterDownload(picked);
  }

  /// 选首页输入框用的搜索引擎。
  Future<void> _pickSearchEngine(SearchEngine current) async {
    final SearchEngine? picked = await showDialog<SearchEngine>(
      context: context,
      barrierColor: dlgMaskColor,
      builder: (BuildContext context) => _SearchEngineDialog(current: current),
    );
    if (picked != null) ref.read(tabManagerProvider).setSearchEngine(picked);
  }
}

/// 关于卡片：仓库地址 / 版本号 / 作者。
/// 三个值都来自 AppConstants，升级版本只改 AppConstants + pubspec。
class _AboutCard extends StatelessWidget {
  const _AboutCard();

  @override
  Widget build(BuildContext context) {
    return GroupCard(
      rows: <Widget>[
        const _AboutRow(
          label: '仓库',
          value: AppConstants.repoUrl,
          isLink: true,
        ),
        _AboutRow(label: '版本号', value: AppConstants.displayVersion),
        const _AboutRow(label: '作者', value: AppConstants.author),
      ],
    );
  }
}

class _AboutRow extends ConsumerWidget {
  const _AboutRow({
    required this.label,
    required this.value,
    this.isLink = false,
  });

  final String label;
  final String value;

  /// 仓库地址是可点超链接：点击复制地址并在应用内新开页签打开。
  /// 版本号、作者仍为纯展示。
  final bool isLink;

  Future<void> _openLink(BuildContext context, WidgetRef ref) async {
    await Clipboard.setData(ClipboardData(text: value));
    showAppToast('仓库地址已复制');
    // 设置页是盖在浏览器上的二级页，开新页签后退回浏览器才看得到。
    if (context.mounted) Navigator.of(context).pop();
    ref.read(tabManagerProvider).createTab(url: value);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color labelColor = isDark ? scheme.onSurface : AppColors.text1;
    final Color valueColor = isDark ? scheme.onSurfaceVariant : AppColors.text3;
    // 链接用主题色 + 下划线，和稿子里的超链接一致；深浅色都保证可辨识。
    final Color linkColor = isDark ? scheme.primary : AppColors.brand6;

    final Widget text = Text(
      value,
      softWrap: true,
      style: TextStyle(
        fontSize: 12,
        height: 1.5,
        color: isLink ? linkColor : valueColor,
        decoration: isLink ? TextDecoration.underline : null,
        decorationColor: isLink ? linkColor : null,
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: <Widget>[
          SizedBox(
            width: 56,
            child: Text(
              label,
              style: TextStyle(fontSize: 14, color: labelColor),
            ),
          ),
          Expanded(
            child: isLink
                ? PressableScale(
                    onTap: () => _openLink(context, ref),
                    scale: 0.98,
                    child: text,
                  )
                : text,
          ),
        ],
      ),
    );
  }
}

/// 列表末尾的键盘高度填充：常规留白 40px + 当前键盘高度。
/// inset 订阅收在这个 6 行的小组件里——键盘动画期间每帧只重建它，
/// 不拖累整页（整页重建一次就要掉一串帧）。
class _BottomInsetSpacer extends StatelessWidget {
  const _BottomInsetSpacer();

  @override
  Widget build(BuildContext context) {
    return SizedBox(height: 40 + MediaQuery.viewInsetsOf(context).bottom);
  }
}

/// 稿子 `.row`：图标块 + 标题/描述 + 尾部控件；`:active` 只垫 fill-1 底色。
class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.title,
    this.icon,
    this.help,
    this.desc,
    this.trailing,
    this.below,
    this.onTap,
  });

  final _RI? icon;

  /// 标题旁问号展开的说明文案，null 表示没有问号。
  final String? help;
  final String title;
  final String? desc;
  final Widget? trailing;

  /// 标题下方整行宽度的附属控件（如输入框）。与 trailing 互斥，给调度
  /// 需要点击/输入的区域用，避免挤在窄小的 trailing 里。
  final Widget? below;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color descColor = isDark ? scheme.onSurfaceVariant : AppColors.text3;

    return PressableScale(
      // 稿子 .row:active 只变底色，不缩放
      scale: 1.0,
      onTap: onTap,
      pressedColor: isDark ? scheme.surfaceContainerHighest : AppColors.fill1,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          spacing: 12,
          children: <Widget>[
            ?icon,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: isDark ? scheme.onSurface : AppColors.text1,
                          ),
                        ),
                      ),
                      if (help != null) ...<Widget>[
                        const SizedBox(width: 3),
                        _QHelp(help!),
                      ],
                    ],
                  ),
                  if (desc != null && desc!.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      desc!,
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.5,
                        color: descColor,
                      ),
                    ),
                  ],
                  if (below != null) ...<Widget>[
                    const SizedBox(height: 10),
                    below!,
                  ],
                ],
              ),
            ),
            ?trailing,
            if (trailing == null)
              DesignIcon(
                'common/chevron-right',
                size: 16,
                color: isDark ? scheme.onSurfaceVariant : AppColors.text3,
              ),
          ],
        ),
      ),
    );
  }
}

/// 稿子 `.ri` 五种配色。
enum _IconVariant { purple, blue, violet, green, orange }

(Color, Color) _riColors(_IconVariant variant) => switch (variant) {
  // 稿子 .ri.purple: brand-1 底 brand-5 图标
  _IconVariant.purple => (AppColors.brand1, AppColors.brand5),
  _IconVariant.blue => (AppColors.infoBg, AppColors.info),
  // .ri.violet: accent-1 底 #9A16D8 图标
  _IconVariant.violet => (AppColors.accent1, const Color(0xFF9A16D8)),
  _IconVariant.green => (AppColors.successBg, AppColors.success),
  _IconVariant.orange => (AppColors.warningBg, AppColors.warning),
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
    if (isDark) {
      final ColorScheme scheme = Theme.of(context).colorScheme;
      return Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: fg.withValues(alpha: 0.22)),
        ),
        child: Center(child: DesignIcon(iconName, size: 18, color: fg)),
      );
    }
    final (Color bg, _) = _riColors(variant);
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: fg.withValues(alpha: 0.22)),
      ),
      child: Center(child: DesignIcon(iconName, size: 18, color: fg)),
    );
  }
}

/// 稿子 `.q-wrap` + `.tip`：标题旁的问号，点击在下方浮出深色气泡说明。
/// 气泡挂在 Overlay 上，点气泡外任意处收起。
class _QHelp extends StatefulWidget {
  const _QHelp(this.text);

  final String text;

  @override
  State<_QHelp> createState() => _QHelpState();
}

class _QHelpState extends State<_QHelp> {
  final LayerLink _link = LayerLink();
  OverlayEntry? _entry;

  void _remove() {
    _entry?.remove();
    _entry = null;
  }

  void _toggle() {
    if (_entry != null) {
      _remove();
      return;
    }
    _entry = OverlayEntry(
      builder: (BuildContext context) => Stack(
        children: <Widget>[
          // 透明全屏点击层：点别处收起（稿子靠再点一次问号，这里顺手多给一条路）
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _remove,
              child: const SizedBox.shrink(),
            ),
          ),
          IgnorePointer(
            child: CompositedTransformFollower(
              link: _link,
              targetAnchor: Alignment.bottomLeft,
              followerAnchor: Alignment.topLeft,
              offset: const Offset(0, 8),
              child: Container(
                width: 200,
                decoration: const BoxDecoration(
                  // 稿子 .tip：rgba(28,30,43,.92)
                  color: Color(0xEB1C1E2B),
                  borderRadius: BorderRadius.all(Radius.circular(8)),
                  boxShadow: <BoxShadow>[
                    // --shadow-2: 0 4px 14px rgba(31,35,58,.10)
                    BoxShadow(
                      color: Color(0x1A1F233A),
                      offset: Offset(0, 4),
                      blurRadius: 14,
                    ),
                  ],
                ),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: <Widget>[
                    Padding(
                      // 顶部多留一截给小箭头
                      padding: const EdgeInsets.fromLTRB(10, 12, 10, 8),
                      child: Text(
                        widget.text,
                        style: const TextStyle(
                          fontSize: 11,
                          height: 1.6,
                          color: Colors.white,
                          // 气泡挂在根 Overlay 上，没有 Material 提供的
                          // DefaultTextStyle，不显式关掉会带上框架兜底的
                          // 黄色双下划线
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ),
                    // 稿子 .tip::before：左上角 7×7 小箭头，对准问号中心
                    Positioned(
                      top: -3,
                      left: 6,
                      child: Transform.rotate(
                        angle: 3.14159 / 4,
                        child: Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: Color(0xEB1C1E2B),
                            borderRadius: BorderRadius.all(Radius.circular(1)),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
    Overlay.of(context).insert(_entry!);
  }

  @override
  void dispose() {
    _remove();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return CompositedTransformTarget(
      link: _link,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _toggle,
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: DesignIcon(
            'common/help',
            size: 16,
            color: isDark ? scheme.onSurfaceVariant : AppColors.text3,
          ),
        ),
      ),
    );
  }
}

/// 小资源阈值输入：带边框的数字框占满整行，KB/MB 切换在框右侧独立按钮。
///
/// 留空或 0 表示不过滤；失焦或按回车保存。单位切换只换换算基准，
/// 保持当前字节数不变（1 MB → 1024 KB），保存时才折算成字节落盘。
class _SizeInput extends StatelessWidget {
  const _SizeInput({
    required this.controller,
    required this.inKb,
    required this.onUnitChanged,
    required this.onSave,
  });

  final TextEditingController controller;
  final bool inKb;
  final ValueChanged<bool> onUnitChanged;
  final Future<void> Function() onSave;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color accent = isDark ? scheme.primary : AppColors.brand6;
    final Color border = isDark ? scheme.outlineVariant : AppColors.border;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        Expanded(
          child: TextField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onSubmitted: (_) => onSave(),
            onTapOutside: (_) {
              FocusManager.instance.primaryFocus?.unfocus();
              onSave();
            },
            style: TextStyle(
              fontSize: 14,
              color: isDark ? scheme.onSurface : AppColors.text1,
            ),
            decoration: InputDecoration(
              hintText: '留空或 0 不过滤',
              hintStyle: TextStyle(
                fontSize: 13,
                color: isDark ? scheme.onSurfaceVariant : AppColors.text3,
              ),
              filled: true,
              fillColor: isDark
                  ? scheme.surfaceContainerHighest
                  : AppColors.fill1,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: border),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: accent, width: 1.5),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        // 单位按钮固定在 40px 高，不能再塞进 suffixIcon——Center 会把它
        // 撑满输入框高度，变成一大块底色，输入框反而看不见。
        SizedBox(
          height: 40,
          child: PressableScale(
            scale: 0.9,
            onTap: () => onUnitChanged(!inKb),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: isDark ? scheme.primaryContainer : AppColors.brand2,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: border),
              ),
              child: Center(
                child: Text(
                  inKb ? 'KB' : 'MB',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: accent,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 稿子 `.stepper`：28×28 的 − / ＋ 与品牌色数字。
class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color accent = isDark ? scheme.primary : AppColors.brand6;

    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 10,
      children: <Widget>[
        _StepButton(
          iconName: 'common/minus',
          accent: accent,
          enabled: value > min,
          onTap: () => onChanged(value - 1),
        ),
        SizedBox(
          width: 20,
          child: Text(
            '$value',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: accent,
            ),
          ),
        ),
        _StepButton(
          iconName: 'common/plus',
          accent: accent,
          enabled: value < max,
          onTap: () => onChanged(value + 1),
        ),
      ],
    );
  }
}

/// 稿子 `.stepper button`：按下 scale(.88) + brand-1 底。
class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.iconName,
    required this.accent,
    required this.enabled,
    required this.onTap,
  });

  final String iconName;
  final Color accent;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    final Widget button = PressableScale(
      scale: 0.88,
      onTap: enabled ? onTap : null,
      pressedColor: isDark ? scheme.surfaceContainerHighest : AppColors.brand1,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: isDark ? scheme.surfaceContainerHighest : Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: isDark ? scheme.outline : AppColors.border),
        ),
        child: Center(child: DesignIcon(iconName, size: 14, color: accent)),
      ),
    );
    if (!enabled) return Opacity(opacity: 0.4, child: button);
    return button;
  }
}

/// 稿子 `.switch`：44×26 轨道 + 20 圆钮，选中为品牌渐变。
class _DesignSwitch extends StatelessWidget {
  const _DesignSwitch({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(!value),
      child: AnimatedContainer(
        width: 44,
        height: 26,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          color: value
              ? null
              : (isDark ? scheme.surfaceContainerHighest : AppColors.fill2),
          gradient: value
              ? const LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: <Color>[AppColors.accent5, AppColors.brand5],
                )
              : null,
          border: Border.all(
            color: value
                ? Colors.transparent
                : (isDark ? scheme.outline : AppColors.borderStrong),
          ),
        ),
        child: AnimatedAlign(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutBack,
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            width: 20,
            height: 20,
            margin: const EdgeInsets.all(3),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              boxShadow: <BoxShadow>[
                // 稿子 --shadow-2
                BoxShadow(
                  color: Color(0x1A1F233A),
                  offset: Offset(0, 4),
                  blurRadius: 14,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 稿子 `.proxy-card`：多行代理输入卡，聚焦品牌描边；保存钮悬浮右下角。
class _ProxyCard extends StatelessWidget {
  const _ProxyCard({required this.controller, required this.onSave});

  final TextEditingController controller;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Focus(
      child: Builder(
        builder: (BuildContext context) {
          final bool focused = Focus.of(context).hasFocus;
          if (focused && MediaQuery.viewInsetsOf(context).bottom > 0) {
            // 键盘 inset 逐帧变化（Android 上跟随键盘动画），每帧瞬时对齐
            // 一次：键盘升到哪，代理卡就露到哪，动画结束即稳定。相比
            // 「延迟几百毫秒再滚一次」没有迟滞，也不会被继续升起的键盘
            // 顶掉半截。inset 稳定后不再触发 build，循环自然停止。
            WidgetsBinding.instance.addPostFrameCallback((void _) {
              if (context.mounted) {
                Scrollable.ensureVisible(
                  context,
                  duration: Duration.zero,
                  alignment: 0.5,
                );
              }
            });
          }
          return Container(
            decoration: BoxDecoration(
              color: isDark ? scheme.surfaceContainerHighest : Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                width: 1.5,
                color: focused
                    ? (isDark ? scheme.primary : AppColors.brand5)
                    : (isDark ? scheme.outline : AppColors.borderStrong),
              ),
              boxShadow: focused
                  ? const <BoxShadow>[
                      // 稿子 focus 态：0 0 0 3px rgba(117,121,255,.15)
                      BoxShadow(
                        color: Color(0x267579FF),
                        blurRadius: 0,
                        spreadRadius: 3,
                      ),
                    ]
                  : null,
            ),
            child: Stack(
              children: <Widget>[
                Padding(
                  // 底部 40px 留给悬浮的保存钮（稿子 padding 10 14 36）
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 40),
                  child: TextField(
                    controller: controller,
                    minLines: 2,
                    maxLines: 4,
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    // 点输入框以外的任意位置都收起键盘（默认行为在移动端不可靠）
                    onTapOutside: (_) =>
                        FocusManager.instance.primaryFocus?.unfocus(),
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.6,
                      color: isDark ? scheme.onSurface : AppColors.text1,
                    ),
                    decoration: InputDecoration(
                      isCollapsed: true,
                      border: InputBorder.none,
                      hintText:
                          "HTTP 代理，留空表示直连。支持 http 与 socks5，"
                          "例如 'socks5://127.0.0.1:1080'",
                      hintStyle: TextStyle(
                        fontSize: 14,
                        height: 1.6,
                        color: isDark
                            ? scheme.onSurfaceVariant
                            : AppColors.text3,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  right: 6,
                  bottom: 5,
                  child: PressableScale(
                    scale: 0.95,
                    onTap: onSave,
                    pressedColor: isDark
                        ? scheme.surfaceContainerHighest
                        : AppColors.brand1,
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      child: Text(
                        '保存',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: isDark ? scheme.primary : AppColors.brand6,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// 稿子 `.dialog`：「下载完成后」选择弹窗。focus-within 高亮的行样式不搬 ——
/// 那是稿子示意「当前项」的画法，这里用行尾 check 图标表达。
class _AfterDownloadDialog extends StatelessWidget {
  const _AfterDownloadDialog({required this.current, required this.options});

  final AfterDownload current;
  final List<AfterDownload> options;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Dialog(
      backgroundColor: isDark
          ? scheme.surfaceContainerHighest
          : AppColors.fill1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              '下载完成后',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: isDark ? scheme.onSurface : AppColors.text1,
              ),
            ),
            const SizedBox(height: 8),
            for (final (int i, AfterDownload value)
                in options.indexed) ...<Widget>[
              if (i > 0) const Divider(height: 1, indent: 6, endIndent: 6),
              _DialogItem(
                label: value.label,
                selected: value == current,
                onTap: () => Navigator.of(context).pop(value),
              ),
            ],
            const SizedBox(height: 8),
            _DialogCancelButton(),
          ],
        ),
      ),
    );
  }
}

/// 搜索引擎选择弹窗。选项与设置页其它单选弹窗保持同一套样式。
class _SearchEngineDialog extends StatelessWidget {
  const _SearchEngineDialog({required this.current});

  final SearchEngine current;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Dialog(
      backgroundColor: isDark
          ? scheme.surfaceContainerHighest
          : AppColors.fill1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              '搜索引擎',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: isDark ? scheme.onSurface : AppColors.text1,
              ),
            ),
            const SizedBox(height: 8),
            for (final (int i, SearchEngine value)
                in SearchEngine.values.indexed) ...<Widget>[
              if (i > 0) const Divider(height: 1, indent: 6, endIndent: 6),
              _DialogItem(
                label: value.label,
                selected: value == current,
                onTap: () => Navigator.of(context).pop(value),
              ),
            ],
            const SizedBox(height: 8),
            _DialogCancelButton(),
          ],
        ),
      ),
    );
  }
}

/// 稿子 `.dlg-item`：14px 选项行，选中项行尾品牌色 check；`:active` 垫 fill-2。
class _DialogItem extends StatelessWidget {
  const _DialogItem({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return PressableScale(
      scale: 1.0,
      onTap: onTap,
      pressedColor: isDark ? scheme.surfaceContainerHighest : AppColors.fill2,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
                  color: selected
                      ? (isDark ? scheme.primary : AppColors.brand6)
                      : (isDark ? scheme.onSurface : AppColors.text1),
                ),
              ),
            ),
            if (selected)
              DesignIcon(
                'common/check',
                size: 18,
                color: isDark ? scheme.primary : AppColors.brand6,
              ),
          ],
        ),
      ),
    );
  }
}

/// 稿子 `.dlg-cancel`：整行描边按钮。
class _DialogCancelButton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color content = isDark ? scheme.primary : AppColors.brand6;

    return PressableScale(
      scale: 0.96,
      onTap: () => Navigator.of(context).pop(),
      pressedColor: isDark ? scheme.surfaceContainerHighest : AppColors.brand1,
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: isDark ? scheme.surfaceContainerHighest : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            width: 1.5,
            color: isDark
                ? scheme.primary.withValues(alpha: 0.5)
                : AppColors.brand4,
          ),
        ),
        child: Center(
          child: Text(
            '关闭',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: content,
            ),
          ),
        ),
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          height: 1.5,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

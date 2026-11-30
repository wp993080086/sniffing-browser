import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/theme/app_bar.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/pressable.dart';
import '../../browser/presentation/design_icon.dart';
import '../data/site_rule.dart';

/// 站点规则管理。
///
/// 绝大多数站点不需要配：request headers 会自动从嗅探结果里取，403 还有两套
/// 自动换头兜底。这里只给自动方案搞不定的特例用 —— 比如某个站点非要一个
/// 自定义鉴权头，或者它要求的 UA 和自动那两套都不一样。
class SiteRulesPage extends ConsumerStatefulWidget {
  const SiteRulesPage({super.key});

  @override
  ConsumerState<SiteRulesPage> createState() => _SiteRulesPageState();
}

class _SiteRulesPageState extends ConsumerState<SiteRulesPage> {
  late List<SiteRule> _rules;

  @override
  void initState() {
    super.initState();
    _rules = List<SiteRule>.from(ref.read(appSettingsProvider).siteRules);
  }

  Future<void> _save() async {
    await ref.read(appSettingsProvider).setSiteRules(_rules);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('已保存，新发起的下载立即生效'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  /// 删除后静默落盘，不弹「已保存」提示。
  Future<void> _remove(SiteRule rule) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('删除规则'),
        content: Text('删除 ${rule.domain} 的规则后，该站点恢复用自动请求头。'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (!(ok ?? false)) return;
    setState(() => _rules.remove(rule));
    await ref.read(appSettingsProvider).setSiteRules(_rules);
  }

  Future<void> _edit(SiteRule? existing) async {
    final SiteRule? result = await Navigator.of(context).push<SiteRule>(
      MaterialPageRoute<SiteRule>(
        builder: (BuildContext context) => _EditPage(rule: existing),
      ),
    );
    if (result == null) return;
    setState(() {
      if (existing == null) {
        _rules.add(result);
      } else {
        final int index = _rules.indexOf(existing);
        if (index >= 0) _rules[index] = result;
      }
    });
    await _save();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppAppBar(
        titleText: '站点规则',
        actions: <Widget>[
          // 稿子 appbar 右侧的保存 icon-btn：38×38，按下 scale .9 + fill-2 底
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: PressableScale(
              scale: 0.9,
              onTap: _save,
              pressedColor: isDark
                  ? scheme.surfaceContainerHighest
                  : AppColors.fill2,
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 38,
                height: 38,
                child: Center(
                  child: DesignIcon(
                    'check',
                    size: 20,
                    color: isDark ? scheme.onSurfaceVariant : AppColors.text2,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: _GlassFab(onTap: () => _edit(null)),
      // 稿子 .fab 定位：右 20、下 28（避让底部手势条）
      floatingActionButtonLocation: const _FabLocation(),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // 稿子 .intro：12px text-2 行高 1.8
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
            child: Text(
              '只有自动请求头搞不定的站点才需要加规则。域名写主域即可，'
              '会自动匹配它的子域；留空的项不覆盖原值。',
              style: TextStyle(
                fontSize: 12,
                height: 1.8,
                color: isDark ? scheme.onSurfaceVariant : AppColors.text2,
              ),
            ),
          ),
          Expanded(
            child: _rules.isEmpty
                // 稿子 .rule-empty：约 44% 高度处居中
                ? Center(
                    child: Text(
                      '还没有站点规则，点击右下角 + 新增',
                      style: TextStyle(
                        fontSize: 13,
                        color: isDark
                            ? scheme.onSurfaceVariant
                            : AppColors.text3,
                      ),
                    ),
                  )
                : ListView(
                    // 底部 96 留给悬浮 FAB
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                    children: <Widget>[
                      for (final SiteRule rule in _rules)
                        _RuleCard(
                          rule: rule,
                          onTap: () => _edit(rule),
                          // 稿子没画删除入口，长按卡片删除
                          onLongPress: () => _remove(rule),
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// 稿子 `.rule-card`：白底圆角卡，域名 + 匹配说明 + 键值对；
/// :active scale(.98)，点按进编辑页，长按删除。
class _RuleCard extends StatelessWidget {
  const _RuleCard({
    required this.rule,
    required this.onTap,
    required this.onLongPress,
  });

  final SiteRule rule;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    // 键值对按稿子顺序：User-Agent、Referer，再跟自定义头
    final List<(String, String)> entries = <(String, String)>[
      if (rule.userAgent.isNotEmpty) ('User-Agent', rule.userAgent),
      if (rule.referer.isNotEmpty) ('Referer', rule.referer),
      ...rule.headers.entries.map(
        (MapEntry<String, String> e) => (e.key, e.value),
      ),
    ];

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PressableScale(
        scale: 0.98,
        onTap: onTap,
        onLongPress: onLongPress,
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
              // 稿子 .rule-head：域名（mono）+ 右侧匹配说明
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      rule.domain,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        fontFamily: 'monospace',
                        color: isDark ? scheme.onSurface : AppColors.text1,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '匹配 *.${rule.domain}',
                    style: TextStyle(
                      fontSize: 10,
                      color: isDark ? scheme.onSurfaceVariant : AppColors.text3,
                    ),
                  ),
                ],
              ),
              // 稿子 .rule-rows：margin-top 10，行距 6
              if (entries.isNotEmpty) ...<Widget>[
                const SizedBox(height: 10),
                for (final (int i, (String, String) entry) in entries.indexed)
                  _RuleKV(
                    k: entry.$1,
                    v: entry.$2,
                    last: i == entries.length - 1,
                    isDark: isDark,
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 稿子 `.rule-kv`：11px mono 键值对，值超出省略（约占剩余空间 60%）。
class _RuleKV extends StatelessWidget {
  const _RuleKV({
    required this.k,
    required this.v,
    required this.last,
    required this.isDark,
  });

  final String k;
  final String v;
  final bool last;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.only(bottom: last ? 0 : 6),
      child: Row(
        children: <Widget>[
          Flexible(
            child: Text(
              k,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontFamily: 'monospace',
                color: isDark ? scheme.onSurfaceVariant : AppColors.text3,
              ),
            ),
          ),
          const Spacer(),
          Flexible(
            flex: 3,
            child: Text(
              v,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontFamily: 'monospace',
                color: isDark ? scheme.onSurface : AppColors.text1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 稿子 `.fab`：56×56 毛玻璃圆钮，:active scale(.9)。
class _GlassFab extends StatelessWidget {
  const _GlassFab({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return PressableScale(
      scale: 0.9,
      onTap: onTap,
      child: DecoratedBox(
        // 阴影画在裁剪层外，否则会被 ClipOval 裁掉
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: <BoxShadow>[
            // --shadow-glass: 0 8px 24px rgba(31,35,58,.16)
            BoxShadow(
              color: Color(0x291F233A),
              offset: Offset(0, 8),
              blurRadius: 24,
            ),
          ],
        ),
        child: ClipOval(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                // --glass-bg: rgba(255,255,255,.62)
                color: isDark
                    ? scheme.surface.withValues(alpha: 0.75)
                    : const Color(0x9EFFFFFF),
                border: Border.all(
                  // --glass-border: rgba(255,255,255,.55)
                  color: isDark
                      ? scheme.outlineVariant.withValues(alpha: 0.5)
                      : const Color(0x8CFFFFFF),
                ),
              ),
              child: SizedBox(
                width: 56,
                height: 56,
                child: Center(
                  child: DesignIcon(
                    'plus',
                    size: 26,
                    color: isDark ? scheme.primary : AppColors.brand6,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 稿子 `.fab` 定位：右 20、下 28，避让底部手势条。
class _FabLocation extends FloatingActionButtonLocation {
  const _FabLocation();

  @override
  Offset getOffset(ScaffoldPrelayoutGeometry scaffoldGeometry) {
    return Offset(
      scaffoldGeometry.scaffoldSize.width - 56.0 - 20.0,
      scaffoldGeometry.scaffoldSize.height -
          56.0 -
          28.0 -
          scaffoldGeometry.minViewPadding.bottom,
    );
  }
}

/// 单条规则的编辑页。额外请求头用每行 `Key: Value` 的文本框，避免为几个头
/// 再做一套动态表单 —— 规则本来就是给懂的人兜底用的。
class _EditPage extends StatefulWidget {
  const _EditPage({this.rule});

  final SiteRule? rule;

  @override
  State<_EditPage> createState() => _EditPageState();
}

class _EditPageState extends State<_EditPage> {
  late final TextEditingController _domain;
  late final TextEditingController _ua;
  late final TextEditingController _referer;
  late final TextEditingController _headers;

  @override
  void initState() {
    super.initState();
    final SiteRule? rule = widget.rule;
    _domain = TextEditingController(text: rule?.domain ?? '');
    _ua = TextEditingController(text: rule?.userAgent ?? '');
    _referer = TextEditingController(text: rule?.referer ?? '');
    _headers = TextEditingController(
      text: rule == null
          ? ''
          : rule.headers.entries
                .map((MapEntry<String, String> e) => '${e.key}: ${e.value}')
                .join('\n'),
    );
  }

  @override
  void dispose() {
    _domain.dispose();
    _ua.dispose();
    _referer.dispose();
    _headers.dispose();
    super.dispose();
  }

  void _done() {
    final String domain = _domain.text.trim().toLowerCase();
    if (domain.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('域名不能为空')));
      return;
    }
    final Map<String, String> headers = <String, String>{};
    for (final String line in _headers.text.split('\n')) {
      final int colon = line.indexOf(':');
      if (colon <= 0) continue;
      final String key = line.substring(0, colon).trim();
      final String value = line.substring(colon + 1).trim();
      if (key.isNotEmpty && value.isNotEmpty) headers[key] = value;
    }
    Navigator.of(context).pop(
      SiteRule(
        domain: domain,
        userAgent: _ua.text.trim(),
        referer: _referer.text.trim(),
        headers: headers,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppAppBar(
        titleText: widget.rule == null ? '添加规则' : '编辑规则',
        actions: <Widget>[
          TextButton(onPressed: _done, child: const Text('完成')),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: <Widget>[
          TextField(
            controller: _domain,
            autocorrect: false,
            // 点输入框以外的任意位置都收起键盘（默认行为在移动端不可靠）
            onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
            decoration: const InputDecoration(
              labelText: '域名',
              hintText: 'example.com',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _ua,
            autocorrect: false,
            onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
            decoration: const InputDecoration(
              labelText: 'User-Agent（可选）',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _referer,
            autocorrect: false,
            onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
            decoration: const InputDecoration(
              labelText: 'Referer（可选）',
              border: OutlineInputBorder(),
              isDense: true,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _headers,
            minLines: 3,
            maxLines: 8,
            autocorrect: false,
            onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
            decoration: const InputDecoration(
              labelText: '额外请求头（可选）',
              hintText: 'X-Custom-Token: abc123',
              helperText: '每行一个，格式 Key: Value',
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
    );
  }
}

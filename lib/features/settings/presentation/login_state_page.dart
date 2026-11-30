import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/platform/webview_cookies.dart';
import '../../../core/theme/app_bar.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/pressable.dart';
import '../../browser/presentation/design_icon.dart';

/// 登录态管理。
///
/// 这里只做浏览器那一半的事：看 / 清 WebView Cookie。
/// 「下次是否自动登录」由网站决定是否下发长期 Cookie，浏览器无法替它做主，
/// 所以界面上把这件事讲清楚，而不是放一个点了也没用的「自动登录」开关。
class LoginStatePage extends ConsumerStatefulWidget {
  const LoginStatePage({super.key});

  @override
  ConsumerState<LoginStatePage> createState() => _LoginStatePageState();
}

class _LoginStatePageState extends ConsumerState<LoginStatePage> {
  late final TextEditingController _urlController;
  List<CookieSummary> _cookies = const <CookieSummary>[];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _urlController = TextEditingController(
      text: ref.read(tabManagerProvider).currentUrl,
    );
  }

  @override
  void dispose() {
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _inspect() async {
    final String url = _urlController.text.trim();
    if (url.isEmpty) return;
    final List<CookieSummary> cookies = await WebViewCookies.forSite(url);
    if (!mounted) return;
    setState(() {
      _cookies = cookies;
      _loaded = true;
    });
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
  }) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('确认清除'),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool supported = WebViewCookies.isSupported;

    return Scaffold(
      appBar: AppAppBar(titleText: '登录态管理'),
      body: ListView(
        // 稿子 .page-body.pad，底部留 40
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: <Widget>[
          // 稿子 .info-card：说明「自动登录」由网站决定
          _InfoCard(
            title: '「下次自动登录」是谁决定的？',
            paragraphs: const <String>[
              '浏览器负责把网站写下的 Cookie 存好，并在每次请求时带回去；'
                  '应用重启后它们默认还在。是否下发「长期免登录凭证」由网站决定：'
                  '只发会话 Cookie 的站点，关掉页面就得重新登录，浏览器无法绕过。',
              '下载时会自动注入当前 WebView 里这个地址的 Cookie，'
                  '因此在这里清掉登录后就会重新出现 403。',
            ],
          ),
          if (!supported) ...<Widget>[
            const SizedBox(height: 12),
            _InfoCard(
              paragraphs: const <String>[
                '当前平台的 WebView Cookie 由系统自行管理，'
                    '这里只能查看 Android 上的登录态。',
              ],
            ),
          ],
          // 稿子 .sec-label，margin-top 20
          const SizedBox(height: 20),
          const _SectionLabel('按站点查看'),
          const SizedBox(height: 8),
          // 稿子 .view-row：输入框 + 主按钮
          Row(
            spacing: 10,
            children: <Widget>[
              Expanded(child: _SiteField(controller: _urlController)),
              _PrimaryButton(label: '查看', onTap: supported ? _inspect : null),
            ],
          ),
          // 查看结果：稿子没画，沿用设计 token 做简单列表
          if (_loaded) ...<Widget>[
            const SizedBox(height: 12),
            if (_cookies.isEmpty)
              Text(
                '这个地址没有可见的 Cookie（也可能还没登录过）',
                style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
              )
            else
              _CookieList(cookies: _cookies),
            if (supported) ...<Widget>[
              const SizedBox(height: 8),
              _OutlinePill(
                label: '清除该站 Cookie',
                onTap: () async {
                  final bool ok = await _confirm(
                    title: '清除该站登录态',
                    message: '会清掉这个地址对应的 Cookie，下次访问需要重新登录。',
                  );
                  if (!ok) return;
                  final bool done = await WebViewCookies.clearSite(
                    _urlController.text.trim(),
                  );
                  if (!mounted) return;
                  _toast(done ? '已清除' : '没有可清除的 Cookie');
                  await _inspect();
                },
              ),
            ],
          ],
          const SizedBox(height: 20),
          const _SectionLabel('全部站点'),
          const SizedBox(height: 8),
          // 稿子 .danger-pill：清除全部 Cookie 的描边按钮
          _OutlinePill(
            label: '清除全部 Cookie',
            onTap: supported
                ? () async {
                    final bool ok = await _confirm(
                      title: '清除全部登录态',
                      message: '所有站点的 Cookie 都会被删除，包括已经免登录的站点。',
                    );
                    if (!ok) return;
                    final bool done = await WebViewCookies.clearAll();
                    if (!mounted) return;
                    _toast(done ? '已清除全部 Cookie' : '没有可清除的 Cookie');
                    if (_loaded) await _inspect();
                  }
                : null,
          ),
        ],
      ),
    );
  }
}

/// 稿子 `.sec-label`：12px 品牌色分组小标题。
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 4, 2, 8),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
          color: isDark
              ? Theme.of(context).colorScheme.primary
              : AppColors.brand6,
        ),
      ),
    );
  }
}

/// 稿子 `.info-card`：白底圆角卡，标题 + 若干说明段。
class _InfoCard extends StatelessWidget {
  const _InfoCard({this.title, required this.paragraphs});

  final String? title;
  final List<String> paragraphs;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color desc = isDark ? scheme.onSurfaceVariant : AppColors.text2;

    return Container(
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
          if (title != null) ...<Widget>[
            Text(
              title!,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: isDark ? scheme.onSurface : AppColors.text1,
              ),
            ),
            const SizedBox(height: 8),
          ],
          // 稿子 .info-card p：12px text-2 行高 1.8，段间距 6
          for (final (int i, String p) in paragraphs.indexed) ...<Widget>[
            if (i > 0) const SizedBox(height: 6),
            Text(p, style: TextStyle(fontSize: 12, height: 1.8, color: desc)),
          ],
        ],
      ),
    );
  }
}

/// 稿子 `.view-row .field`：44 高输入框，focus 时 brand-5 边 + 3px 光晕。
class _SiteField extends StatefulWidget {
  const _SiteField({required this.controller});

  final TextEditingController controller;

  @override
  State<_SiteField> createState() => _SiteFieldState();
}

class _SiteFieldState extends State<_SiteField> {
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

    return AnimatedContainer(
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
          DesignIcon(
            'search',
            size: 18,
            color: isDark ? scheme.onSurfaceVariant : AppColors.text3,
          ),
          Expanded(
            child: TextField(
              controller: widget.controller,
              focusNode: _focus,
              keyboardType: TextInputType.url,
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
                hintText: '站点地址',
                hintStyle: TextStyle(
                  fontSize: 14,
                  color: isDark ? scheme.onSurfaceVariant : AppColors.text3,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 稿子 `.btn-primary`：渐变主按钮，:active scale(.96)。
class _PrimaryButton extends StatelessWidget {
  const _PrimaryButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      scale: 0.96,
      onTap: onTap,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          // 稿子 --gradient-brand：自下而上 accent → brand
          gradient: LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: <Color>[AppColors.accent5, AppColors.brand5],
          ),
          borderRadius: BorderRadius.all(Radius.circular(12)),
          boxShadow: <BoxShadow>[
            // --shadow-brand: 0 6px 18px rgba(132,101,255,.38)
            BoxShadow(
              color: Color(0x618465FF),
              offset: Offset(0, 6),
              blurRadius: 18,
            ),
          ],
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

/// 稿子 `.btn-outline`：白底品牌色字 + 1.5 brand-4 边；:active scale(.96) + brand-1 底。
/// PressableScale 的按压底色会被不透明子级盖住，所以这里自己管按压态。
class _OutlinePill extends StatefulWidget {
  const _OutlinePill({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  State<_OutlinePill> createState() => _OutlinePillState();
}

class _OutlinePillState extends State<_OutlinePill> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color content = isDark ? scheme.primary : AppColors.brand6;

    // 平台不支持时整颗压暗、不可点（对应原 disabled 按钮）。
    if (widget.onTap == null) {
      return Opacity(
        opacity: 0.45,
        child: _buildPill(context, scheme, isDark, content),
      );
    }
    return Listener(
      onPointerDown: (_) => setState(() => _pressed = true),
      onPointerUp: (_) => setState(() => _pressed = false),
      onPointerCancel: (_) => setState(() => _pressed = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: _buildPill(context, scheme, isDark, content),
      ),
    );
  }

  Widget _buildPill(
    BuildContext context,
    ColorScheme scheme,
    bool isDark,
    Color content,
  ) {
    return AnimatedScale(
      scale: _pressed ? 0.96 : 1,
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOut,
        width: double.infinity,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: _pressed
              ? (isDark ? scheme.surfaceContainerHighest : AppColors.brand1)
              : (isDark ? scheme.surfaceContainerHighest : Colors.white),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            width: 1.5,
            color: isDark
                ? scheme.primary.withValues(alpha: 0.5)
                : AppColors.brand4,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 7,
          children: <Widget>[
            DesignIcon('trash', size: 18, color: content),
            Text(
              widget.label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: content,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 查看结果列表。稿子没画这块，按 token 做成与说明卡同款的白底卡。
class _CookieList extends StatelessWidget {
  const _CookieList({required this.cookies});

  final List<CookieSummary> cookies;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color desc = isDark ? scheme.onSurfaceVariant : AppColors.text3;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: isDark ? scheme.surfaceContainerHighest : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? scheme.outlineVariant : AppColors.border,
        ),
      ),
      child: Column(
        children: <Widget>[
          for (final (int i, CookieSummary c) in cookies.indexed) ...<Widget>[
            if (i > 0) const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    c.name,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isDark ? scheme.onSurface : AppColors.text1,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${c.domain ?? '域名未知'} · ${c.expiryLabel}'
                    '${c.isHttpOnly == true ? ' · HttpOnly' : ''}',
                    style: TextStyle(fontSize: 11, color: desc),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

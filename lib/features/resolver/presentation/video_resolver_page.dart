import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/logging/app_log.dart';
import '../../../core/theme/app_bar.dart';
import '../../../core/theme/app_snack.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/pressable.dart';
import '../../../core/utils/hash_util.dart';
import '../../browser/presentation/design_icon.dart';
import '../../downloader/data/download_queue.dart';
import '../../sniffer/domain/media_item.dart';
import '../../sniffer/domain/media_type.dart';
import '../data/douyin_hook.dart';
import '../domain/resolved_batch.dart';
import '../domain/resolved_video.dart';

enum _Stage { input, loading, done, failed }

/// 短视频链接解析。
///
/// 整体是一条「用 WebView 代替人去翻页面」的路子：把用户粘的链接丢进一个
/// 真实的 WebView，注入 [DouyinHook] 读页面自己拿到的接口响应，拿到直链就把
/// WebView 拆掉，只留结果卡片和下载按钮。
///
/// WebView 在解析期间**不可见**：定位到屏幕外继续跑页面和注入脚本，前台只放
/// 解析动画。不能用 Offstage / 透明 —— 前者会让 platform view 停摆，后者在
/// Android 上盖不住原生层。代价是页面要求登录/验证时用户没法直接操作，因此
/// 除了详情接口还有分享页 SSR 这条兜底路线。
class VideoResolverPage extends ConsumerStatefulWidget {
  const VideoResolverPage({super.key});

  @override
  ConsumerState<VideoResolverPage> createState() => _VideoResolverPageState();
}

class _VideoResolverPageState extends ConsumerState<VideoResolverPage> {
  final TextEditingController _input = TextEditingController();
  final FocusNode _focus = FocusNode();

  InAppWebViewController? _web;
  Timer? _timeout;
  Timer? _shareFallback;

  _Stage _stage = _Stage.input;
  String? _targetUrl;

  /// 已经改道过的分享页地址，防止在两条路线之间来回弹。
  String? _shareTried;

  String _error = '';
  final ResolvedBatch _batch = ResolvedBatch();

  /// 首条命中后再等这么久收集同批视频，到点才切到结果页。抖音的主页接口
  /// 一次会吐十几条，命中就切的话后面的会丢。
  static const Duration _collectWindow = Duration(seconds: 2);
  Timer? _collectTimer;

  /// 整页兜底时长。抖音的接口正常几百毫秒就回来，40 秒还没动静基本是没戏了。
  static const Duration _totalTimeout = Duration(seconds: 40);

  /// 详情接口等这么久还没结果，就换分享页的 SSR 数据再试一次。
  static const Duration _shareAfter = Duration(seconds: 12);

  /// 首轮失败后再自动试一次；第二次仍失败才落到失败页。抖音偶尔首轮拿不到
  /// 数据，重载一次页面就能命中。输入类错误（没找到链接）不走重试。
  static const int _maxRetries = 1;
  int _retryCount = 0;

  /// InAppWebView 的 key，重试时自增以强制重建 WebView、重新加载页面并重新
  /// 注入脚本（同一 controller reload 不保证 userScript 重跑）。
  int _attempt = 0;

  @override
  void initState() {
    super.initState();
    // 大部分人是从抖音复制完链接直接切过来的，进来就先看一眼剪贴板。
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _readClipboard(silent: true),
    );
  }

  @override
  void dispose() {
    _timeout?.cancel();
    _shareFallback?.cancel();
    _collectTimer?.cancel();
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _readClipboard({bool silent = false}) async {
    String text = '';
    try {
      final ClipboardData? data = await Clipboard.getData(Clipboard.kTextPlain);
      text = data?.text ?? '';
    } catch (e) {
      logWarn('Resolver', '读剪贴板失败: $e');
    }

    final String? url = DouyinHook.extractUrl(text);
    if (!mounted) return;
    if (url == null) {
      if (!silent) _toast('剪贴板里没有抖音链接');
      return;
    }
    if (_input.text.trim() == url) return;
    setState(() => _input.text = url);
  }

  void _start() {
    final String? url = DouyinHook.extractUrl(_input.text);
    if (url == null) {
      setState(() {
        _stage = _Stage.failed;
        _error = '没找到抖音链接。把分享文案整段粘进来也可以，会自动挑出其中的链接。';
      });
      return;
    }

    _focus.unfocus();
    logInfo('Resolver', '开始解析: $url');
    _batch.clear();
    setState(() {
      _stage = _Stage.loading;
      _targetUrl = url;
      _error = '';
      _shareTried = null;
      _retryCount = 0;
      _attempt++;
    });
    _armTimers(url);
  }

  void _armTimers(String url) {
    _timeout?.cancel();
    _shareFallback?.cancel();

    _timeout = Timer(_totalTimeout, () {
      if (!mounted || _stage != _Stage.loading) return;
      _fail(
        '等了 ${_totalTimeout.inSeconds} 秒还没拿到视频地址。'
        '可能是链接失效、视频被删，或者页面要求登录 —— 可以点「重新解析」再试。',
      );
    });

    final String? id = DouyinHook.awemeId(url);
    if (id == null) return;

    // 详情接口要登录时，分享页的内联数据常常还能拿到。没别的路可走时才换，
    // 免得把本来正常的流程打断。
    _shareFallback = Timer(_shareAfter, () {
      if (!mounted || _stage != _Stage.loading || !_batch.isEmpty) return;
      final String share = DouyinHook.shareUrl(id);
      if (_shareTried == share) return;
      _shareTried = share;
      logInfo('Resolver', '详情接口没结果，改走分享页: $share');
      _web?.loadUrl(urlRequest: URLRequest(url: WebUri(share)));
    });
  }

  void _onHit(List<dynamic> args) {
    if (!mounted || _stage != _Stage.loading) return;
    final String raw = args.isEmpty ? '' : '${args.first}';

    Map<String, Object?>? json;
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) json = decoded;
    } catch (e) {
      logWarn('Resolver', '解析回传 JSON 失败: $e');
      return;
    }
    if (json == null) return;

    final ResolvedVideo video = ResolvedVideo.fromJson(json);
    if (!video.isUsable) return;
    if (!_batch.add(video)) return;

    // 第一条命中：停掉整页超时和分享页降级（已经有结果了），开一个短窗口
    // 收集同批的其他视频。窗口到点才切 done，否则主页的十几条会丢。
    if (_collectTimer == null) {
      _timeout?.cancel();
      _shareFallback?.cancel();
      _collectTimer = Timer(_collectWindow, () {
        if (!mounted || _stage != _Stage.loading) return;
        setState(() => _stage = _Stage.done);
      });
    }
    logInfo(
      'Resolver',
      '解析命中: ${video.displayName}（共 ${_batch.videos.length} 条）',
    );
  }

  void _fail(String message) {
    _timeout?.cancel();
    _shareFallback?.cancel();
    _collectTimer?.cancel();
    _collectTimer = null;

    if (_retryCount < _maxRetries) {
      _retryCount++;
      logWarn('Resolver', '$message 自动重试 $_retryCount/$_maxRetries');
      // 保持在 loading，只换 WebView 的 key 让它重建：重新加载页面、重新注入
      // 脚本，让首轮没赶上的详情请求再发一次。批次和分享页降级也要归零。
      _batch.clear();
      _web = null;
      setState(() {
        _shareTried = null;
        _attempt++;
      });
      _armTimers(_targetUrl!);
      return;
    }

    setState(() {
      _stage = _Stage.failed;
      _error = message;
    });
    logWarn('Resolver', message);
  }

  void _reset() {
    _timeout?.cancel();
    _shareFallback?.cancel();
    _collectTimer?.cancel();
    _collectTimer = null;
    _web = null;
    _batch.clear();
    setState(() {
      _stage = _Stage.input;
      _targetUrl = null;
      _shareTried = null;
      _error = '';
    });
  }

  void _download() {
    final List<ResolvedVideo> videos = _batch.selected;
    if (videos.isEmpty) return;

    final DownloadQueue queue = ref.read(downloadQueueProvider);
    for (final ResolvedVideo video in videos) {
      queue.enqueue(
        MediaItem(
          id: HashUtil.md5Short(video.url),
          url: video.url,
          type: MediaType.video,
          firstSeenAt: DateTime.now(),
          // 直链是抖音 CDN 的，Referer 按站点要求补上；缺了它部分节点会 403。
          pageUrl: 'https://www.douyin.com/',
          fileName: video.fileName,
          contentLength: video.sizeBytes > 0 ? video.sizeBytes : null,
          mimeType: 'video/mp4',
          requestHeaders: const <String, String>{
            'Referer': 'https://www.douyin.com/',
          },
          label: '抖音',
        ),
      );
    }

    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    showAppSnackBar(
      messenger,
      videos.length == 1
          ? '已加入下载队列：${videos.first.displayName}'
          : '已加入下载队列：${videos.length} 个视频',
    );
  }

  void _toast(String message) {
    if (!mounted) return;
    showAppSnackBar(ScaffoldMessenger.of(context), message);
  }

  @override
  Widget build(BuildContext context) {
    final bool busy = _stage == _Stage.loading;

    return Scaffold(
      appBar: AppAppBar(
        titleText: '视频解析',
        actions: <Widget>[
          if (_stage == _Stage.done || _stage == _Stage.failed)
            TextButton(
              onPressed: _reset,
              child: const Text('重新解析', style: TextStyle(fontSize: 13)),
            ),
        ],
      ),
      body: Column(
        children: <Widget>[
          // 稿子 .parse-row：粘贴框在上、解析按钮独占整行在下
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _PasteBox(controller: _input, focusNode: _focus),
                const SizedBox(height: 8),
                _DesignButton.primary('解析', onPressed: busy ? null : _start),
              ],
            ),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 280),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (Widget child, Animation<double> animation) {
                return FadeTransition(
                  opacity: animation,
                  child: ScaleTransition(
                    scale: Tween<double>(
                      begin: 0.98,
                      end: 1,
                    ).animate(animation),
                    child: child,
                  ),
                );
              },
              // 阶段切换要有 key，否则 idle / failed 都是 Center 不会触发过渡。
              child: KeyedSubtree(
                key: ValueKey<_Stage>(_stage),
                child: _content(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _content() {
    switch (_stage) {
      case _Stage.input:
        return _idleView();
      case _Stage.loading:
        return _loadingView();
      case _Stage.done:
        return _resultView();
      case _Stage.failed:
        return _failedView();
    }
  }

  Widget _idleView() {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    // 稿子 .empty：film 大图标 + 标题 + 两行说明
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            DesignIcon(
              'media/film',
              size: 52,
              color: isDark ? scheme.primary : AppColors.brand5,
            ),
            const SizedBox(height: 16),
            Text(
              '把抖音链接粘到上面',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: isDark ? scheme.onSurface : AppColors.text1,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '在抖音里点「分享 → 复制链接」，\n整段文案直接粘进来也行。',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                height: 1.7,
                color: isDark ? scheme.onSurfaceVariant : AppColors.text3,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _loadingView() {
    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        // WebView 必须留在 widget 树里且有真实尺寸，注入脚本才会跑。挪到屏幕外
        // 只是不让它出现在界面上；Android 的 platform view 会盖在 Flutter 图层
        // 上面，所以不能靠不透明前景遮，只能整体移走。
        Positioned(
          left: -12000,
          top: 0,
          width: 400,
          height: 800,
          child: InAppWebView(
            // 重试时换 key 强制重建：同一 controller reload 不保证注入脚本重跑。
            key: ValueKey<int>(_attempt),
            initialUrlRequest: URLRequest(url: WebUri(_targetUrl!)),
            initialSettings: InAppWebViewSettings(
              javaScriptEnabled: true,
              // 藏起来之后不能让页面自动出声；接口请求不依赖视频播放。
              mediaPlaybackRequiresUserGesture: true,
              // 嗅探那一套全关掉：这里只要页面自己跑起来，不需要我们看每个请求。
              useShouldInterceptRequest: false,
              useOnLoadResource: false,
              useShouldOverrideUrlLoading: true,
              supportMultipleWindows: false,
              thirdPartyCookiesEnabled: true,
              transparentBackground: false,
            ),
            initialUserScripts: UnmodifiableListView<UserScript>(<UserScript>[
              UserScript(
                source: DouyinHook.script,
                // 必须是文档开始前注入：晚一步，首屏那次详情请求已经发出去了。
                injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
                forMainFrameOnly: true,
              ),
            ]),
            onWebViewCreated: (InAppWebViewController controller) {
              _web = controller;
              controller.addJavaScriptHandler(
                handlerName: DouyinHook.channel,
                callback: _onHit,
              );
            },
            // 站点会往 App 里跳（snssdk1128:// 之类），拦掉，否则整页变成错误页。
            shouldOverrideUrlLoading:
                (
                  InAppWebViewController controller,
                  NavigationAction action,
                ) async {
                  final String scheme =
                      action.request.url?.scheme.toLowerCase() ?? '';
                  if (scheme != 'http' && scheme != 'https') {
                    logInfo('Resolver', '拦截站外跳转: ${action.request.url}');
                    return NavigationActionPolicy.CANCEL;
                  }
                  return NavigationActionPolicy.ALLOW;
                },
            onLoadStop: (InAppWebViewController controller, WebUri? url) async {
              logInfo('Resolver', '页面就绪: ${url ?? "(空)"}');
              // SSR 数据有时在 hydration 之后才挂上，加载完成再补扫一遍。
              try {
                await controller.evaluateJavascript(source: DouyinHook.rescan);
              } catch (_) {
                // 页面可能正在跳转，扫不到就算了，还有定时补扫兜着。
              }
            },
          ),
        ),
        Positioned.fill(
          child: _ParsingIndicator(
            retryLabel: _retryCount > 0
                ? '重试中 $_retryCount/$_maxRetries'
                : null,
          ),
        ),
      ],
    );
  }

  Widget _failedView() {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            DesignIcon('common/alert', size: 34, color: scheme.error),
            const SizedBox(height: 12),
            Text(
              _error,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                height: 1.6,
                color: isDark ? scheme.onSurfaceVariant : AppColors.text2,
              ),
            ),
            const SizedBox(height: 16),
            _DesignButton.outline('重新解析', onPressed: _start),
          ],
        ),
      ),
    );
  }

  Widget _resultView() {
    final List<ResolvedVideo> videos = _batch.videos;
    if (videos.isEmpty) return _failedView();
    // 单条保持原来的大卡片：用户粘的就是一个视频，不该多看一层勾选。
    if (videos.length == 1) return _singleResultView(videos.first);
    return _multiResultView(videos);
  }

  Widget _singleResultView(ResolvedVideo video) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: <Widget>[
        // 稿子 .result-card：缩略块 + 标题/元信息 + 整行描边下载按钮
        _ResultCard(video: video, actionLabel: '下载视频', onAction: _download),
        Center(
          child: TextButton(
            onPressed: _reset,
            child: const Text('换个链接', style: TextStyle(fontSize: 13)),
          ),
        ),
      ],
    );
  }

  Widget _multiResultView(List<ResolvedVideo> videos) {
    final int selected = _batch.selected.length;
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Row(
            children: <Widget>[
              Checkbox(
                value: _batch.isSelectedAll,
                // 全选实际上不切状态，只把勾选/取消交给每一行处理。
                onChanged: (bool? value) =>
                    setState(() => _batch.selectAll(value ?? false)),
              ),
              Text(
                '全选 · 已选 $selected / ${videos.length}',
                style: const TextStyle(fontSize: 13),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            itemCount: videos.length,
            separatorBuilder: (BuildContext context, int index) =>
                const SizedBox(height: 10),
            itemBuilder: (BuildContext context, int index) {
              final ResolvedVideo video = videos[index];
              return PressableScale(
                scale: 0.985,
                onTap: () => setState(() => _batch.toggle(video)),
                child: _ResultCard(
                  video: video,
                  actionLabel: '',
                  leading: Checkbox(
                    value: _batch.isSelected(video),
                    onChanged: (_) => setState(() => _batch.toggle(video)),
                  ),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
          child: Column(
            children: <Widget>[
              _DesignButton.primary(
                icon: 'media/download',
                selected > 0 ? '下载选中的 $selected 个' : '请先选择视频',
                onPressed: selected > 0 ? _download : null,
              ),
              Center(
                child: TextButton(
                  onPressed: _reset,
                  child: const Text('换个链接', style: TextStyle(fontSize: 13)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 解析中的全屏指示：进度环 + 中心链接图标 + 呼吸光晕。
/// 单独成组件是为了把 AnimationController 的生命周期收在这里，随 loading 阶段的
/// widget 一起销毁，不留悬挂的 ticker。
class _ParsingIndicator extends StatefulWidget {
  const _ParsingIndicator({this.retryLabel});

  /// 非空时显示「重试中 n/m」小字。
  final String? retryLabel;

  @override
  State<_ParsingIndicator> createState() => _ParsingIndicatorState();
}

class _ParsingIndicatorState extends State<_ParsingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color brand = isDark ? scheme.primary : AppColors.brand5;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SizedBox(
              width: 108,
              height: 108,
              child: AnimatedBuilder(
                animation: _breath,
                builder: (BuildContext context, Widget? child) {
                  final double t = _breath.value;
                  return Stack(
                    alignment: Alignment.center,
                    children: <Widget>[
                      // 呼吸光晕：缩放 + 淡入淡出，给等待过程一点生命感。
                      Transform.scale(
                        scale: 0.86 + 0.14 * t,
                        child: Container(
                          width: 108,
                          height: 108,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: brand.withValues(alpha: 0.08 + 0.10 * t),
                          ),
                        ),
                      ),
                      Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isDark ? scheme.surface : Colors.white,
                          boxShadow: <BoxShadow>[
                            BoxShadow(
                              color: brand.withValues(alpha: 0.16 + 0.10 * t),
                              blurRadius: 16 + 8 * t,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: 72,
                        height: 72,
                        child: CircularProgressIndicator(
                          strokeWidth: 3,
                          color: brand,
                          backgroundColor: brand.withValues(alpha: 0.12),
                        ),
                      ),
                      DesignIcon('common/link', size: 24, color: brand),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 22),
            Text(
              '正在解析…',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: isDark ? scheme.onSurface : AppColors.text1,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '正在读取视频信息，请稍候',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                height: 1.6,
                color: isDark ? scheme.onSurfaceVariant : AppColors.text3,
              ),
            ),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: widget.retryLabel == null
                  ? const SizedBox.shrink()
                  : Padding(
                      // 换 key 让每次重试都重新淡入。
                      key: ValueKey<String>(widget.retryLabel!),
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        widget.retryLabel!,
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark
                              ? scheme.onSurfaceVariant
                              : AppColors.text3,
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 稿子 `.paste-box`：72px 高的多行输入框，聚焦时品牌描边加柔光；
/// 有内容时右下角浮一个 `.clear-fab` 清空钮（28×28 白圆钮，按下缩放）。
class _PasteBox extends StatelessWidget {
  const _PasteBox({required this.controller, required this.focusNode});

  final TextEditingController controller;
  final FocusNode focusNode;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color hint = isDark ? scheme.onSurfaceVariant : AppColors.text3;

    return Focus(
      child: Builder(
        builder: (BuildContext context) {
          final bool focused = Focus.of(context).hasFocus;
          return Stack(
            children: <Widget>[
              Container(
                height: 72,
                padding: const EdgeInsets.fromLTRB(12, 10, 46, 10),
                decoration: BoxDecoration(
                  color: isDark ? scheme.surfaceContainerHighest : Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: focused
                        ? (isDark ? scheme.primary : AppColors.brand5)
                        : (isDark ? scheme.outline : AppColors.border),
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
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  expands: true,
                  maxLines: null,
                  autocorrect: false,
                  // 点输入框以外的任意位置都收起键盘（默认行为在移动端不可靠）
                  onTapOutside: (_) =>
                      FocusManager.instance.primaryFocus?.unfocus(),
                  keyboardType: TextInputType.url,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.6,
                    color: isDark ? scheme.onSurface : AppColors.text1,
                  ),
                  decoration: InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                    hintText: '粘贴抖音分享链接或整段文案',
                    hintStyle: TextStyle(fontSize: 13, color: hint),
                  ),
                ),
              ),
              Positioned.fill(
                child: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: controller,
                  builder: (BuildContext context, TextEditingValue value, _) {
                    if (value.text.isEmpty) return const SizedBox.shrink();
                    return Align(
                      alignment: Alignment.bottomRight,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 10, bottom: 10),
                        child: PressableScale(
                          scale: 0.85,
                          onTap: controller.clear,
                          pressedColor: isDark
                              ? scheme.surfaceContainerHighest
                              : AppColors.fill2,
                          borderRadius: BorderRadius.circular(14),
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: isDark ? scheme.surface : Colors.white,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0x0F1F233A),
                              ),
                              boxShadow: const <BoxShadow>[
                                // 稿子：0 2px 8px rgba(31,35,58,.16)
                                BoxShadow(
                                  color: Color(0x291F233A),
                                  offset: Offset(0, 2),
                                  blurRadius: 8,
                                ),
                              ],
                            ),
                            child: Center(
                              child: DesignIcon(
                                'common/close',
                                size: 14,
                                color: isDark
                                    ? scheme.onSurfaceVariant
                                    : AppColors.text2,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// 稿子 `.btn`：主按钮（品牌渐变底 + zap 图标）与描边按钮（.btn-outline）。
/// 按压态对应 `:active { transform:scale(.96) }`，无水波纹。
class _DesignButton extends StatelessWidget {
  const _DesignButton(
    this.label, {
    required this.onPressed,
    required this.outline,
    this.icon = '',
    this.height = 44,
    this.fontSize = 14,
  });

  factory _DesignButton.primary(
    String label, {
    VoidCallback? onPressed,
    String icon = 'settings/zap',
  }) {
    return _DesignButton(
      label,
      onPressed: onPressed,
      outline: false,
      icon: icon,
    );
  }

  factory _DesignButton.outline(
    String label, {
    VoidCallback? onPressed,
    String icon = 'media/download',
    double height = 40,
    double fontSize = 13,
  }) {
    return _DesignButton(
      label,
      onPressed: onPressed,
      outline: true,
      icon: icon,
      height: height,
      fontSize: fontSize,
    );
  }

  final String label;
  final VoidCallback? onPressed;
  final bool outline;
  final String icon;
  final double height;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color content = outline
        ? (isDark ? scheme.primary : AppColors.brand6)
        : Colors.white;

    final Widget button = PressableScale(
      scale: 0.96,
      onTap: onPressed,
      pressedColor: outline
          ? (isDark ? scheme.surfaceContainerHighest : AppColors.brand1)
          : null,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: outline
              ? (isDark ? scheme.surfaceContainerHighest : Colors.white)
              : null,
          gradient: outline
              ? null
              : const LinearGradient(
                  // 稿子 --gradient-brand：to top，accent 在下、brand 在上
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: <Color>[AppColors.accent5, AppColors.brand5],
                ),
          borderRadius: BorderRadius.circular(12),
          border: outline
              ? Border.all(
                  width: 1.5,
                  color: isDark
                      ? scheme.primary.withValues(alpha: 0.5)
                      : AppColors.brand4,
                )
              : null,
          boxShadow: outline
              ? null
              : const <BoxShadow>[
                  // 稿子 --shadow-brand: 0 6px 18px rgba(132,101,255,.38)
                  BoxShadow(
                    color: Color(0x618465FF),
                    offset: Offset(0, 6),
                    blurRadius: 18,
                  ),
                ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            if (icon.isNotEmpty) ...<Widget>[
              DesignIcon(icon, size: 18, color: content),
              const SizedBox(width: 7),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w600,
                color: content,
              ),
            ),
          ],
        ),
      ),
    );

    // 禁用态：稿子没有定义，这里压透明度示意
    if (onPressed == null) return Opacity(opacity: 0.45, child: button);
    return button;
  }
}

/// 稿子 `.result-card`：缩略块 + 标题/元信息 + 下载按钮。
/// 多选时 [leading] 放勾选框、[actionLabel] 传空串隐藏按钮行。
class _ResultCard extends StatelessWidget {
  const _ResultCard({
    required this.video,
    required this.actionLabel,
    this.onAction,
    this.leading,
  });

  final ResolvedVideo video;
  final String actionLabel;
  final VoidCallback? onAction;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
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
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              spacing: 12,
              children: <Widget>[
                ?leading,
                _Thumb(video),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        video.displayName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          height: 1.4,
                          color: isDark ? scheme.onSurface : AppColors.text1,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Row(
                        spacing: 8,
                        children: <Widget>[
                          _Tag('无水印'),
                          if (video.sizeLabel.isNotEmpty)
                            Text(
                              video.sizeLabel,
                              style: TextStyle(
                                fontSize: 11,
                                color: isDark
                                    ? scheme.onSurfaceVariant
                                    : AppColors.text3,
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (actionLabel.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: _DesignButton.outline(actionLabel, onPressed: onAction),
            ),
        ],
      ),
    );
  }
}

/// 稿子 `.rc-thumb`：108×64 圆角块，有封面用封面图，没有就品牌渐变 + film
/// 图标；右下角 `.dur` 时长角标。
class _Thumb extends StatelessWidget {
  const _Thumb(this.video);

  final ResolvedVideo video;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    final Widget placeholder = Container(
      decoration: BoxDecoration(
        gradient: isDark
            ? null
            : const LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: <Color>[AppColors.accent5, AppColors.brand5],
              ),
        color: isDark ? scheme.primary : null,
      ),
      child: Center(child: DesignIcon('media/film', size: 26, color: Colors.white)),
    );

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 108,
        height: 64,
        child: Stack(
          children: <Widget>[
            if (video.cover.isNotEmpty)
              Image.network(
                video.cover,
                width: 108,
                height: 64,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => placeholder,
              )
            else
              placeholder,
            if (video.durationLabel.isNotEmpty)
              Positioned(
                right: 5,
                bottom: 5,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1,
                  ),
                  decoration: const BoxDecoration(
                    // 稿子 .dur 底：rgba(23,24,43,.65)
                    color: Color(0xA617182B),
                    borderRadius: BorderRadius.all(Radius.circular(999)),
                  ),
                  child: Text(
                    video.durationLabel,
                    style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 稿子 `.tag.brand`：10px 品牌浅底小标签。
class _Tag extends StatelessWidget {
  const _Tag(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      decoration: BoxDecoration(
        color: isDark ? scheme.primaryContainer : AppColors.brand1,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w500,
          color: isDark ? scheme.onPrimaryContainer : AppColors.brand6,
        ),
      ),
    );
  }
}

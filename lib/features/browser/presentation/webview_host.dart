import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/logging/app_log.dart';
import '../../../core/platform/platform_info.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/app_toast.dart';
import '../../../core/theme/drawer_sheet.dart';
import '../../../core/theme/pressable.dart';
import '../../sniffer/data/cdp_sniffer.dart';
import '../data/history_service.dart';
import '../data/nav_guard.dart';
import '../../sniffer/data/sniffer_service.dart';
import '../../sniffer/domain/media_item.dart';
import '../../sniffer/presentation/download_action.dart';
import '../providers/browser_tab.dart';
import '../providers/tab_manager.dart';
import 'design_icon.dart';

/// 排查用的开关：用环境变量关掉某条通道或回调，定位崩溃来源。
///
/// 这个是临时诊断手段，正常启动不受影响（不设环境变量就是全开）。
/// 定位完可以删掉，或者留着当回归工具。
bool _debugOff(String name) {
  try {
    final String? value = Platform.environment[name];
    return value == '1' || value == 'true';
  } catch (_) {
    return false;
  }
}

/// 一个页签的 WebView 容器 + 嗅探回调接线。
///
/// 每个存活页签各有一个实例，靠 `IndexedStack` 同时挂在树上 —— 切换页签
/// 只是换显示的那一个，不重建，所以滚动位置和播放进度都还在。
///
/// 三端的嗅探通道**不一样**，这里按平台分支，不能写成一套：
///
/// | 平台 | 通道 | 是否阻塞页面 |
/// | --- | --- | --- |
/// | Android | `shouldInterceptRequest` 采请求头 + `onLoadResource` 发现资源 | 否 |
/// | HarmonyOS | 同上（ArkWeb 的 `onInterceptRequest`） | 否 |
/// | Windows | **只用 CDP**（`Network.responseReceived` / `requestWillBeSent`） | 否 |
///
/// Windows 为什么不能用 `shouldInterceptRequest`：插件注册的是
/// `AddWebResourceRequestedFilter("*", ALL)`，每个请求都要 `GetDeferral()`
/// 挂起等 Dart 回话。首页几百个请求串行排在主 isolate 上，页面直接卡死。
/// 而且 Windows 原生侧根本没有 `onLoadResource`（只有
/// `onLoadResourceWithCustomScheme`），那条所谓“兜底通道”是不存在的。
///
/// 详细论证见 `cdp_sniffer.dart` 顶部注释。
class WebViewHost extends ConsumerStatefulWidget {
  const WebViewHost({super.key, required this.tab, this.active = true});

  final BrowserTab tab;

  /// 这个页签是否在前台。
  ///
  /// 非前台时把 WebView 挂起（Android `WebView.onPause`、Windows `TrySuspend`）
  /// 并暂停页面里的音视频。`IndexedStack` 只是不绘制：后台页签的 JS 定时器、
  /// 视频解码、广告轮播照样在跑，四个存活页签就是四份开销叠加。
  final bool active;

  @override
  ConsumerState<WebViewHost> createState() => _WebViewHostState();
}

class _WebViewHostState extends ConsumerState<WebViewHost> {
  late final InAppWebViewSettings _settings;

  /// 菜单已弹出时忽略重复请求（长按与右键可能同时报到）。
  bool _menuOpen = false;
  late final CdpSniffer _cdp;
  late final bool _useCdp;
  late final TabManager _tabs;

  InAppWebViewController? _controller;

  /// 页面 console 错误的去重记录。
  ///
  /// 掘金这类站点会在一帧内打印几十条一模一样的错误（`parseImageXUrl ...`），
  /// 全量记下来会把真正有用的诊断日志冲没。按内容去重 + 总量封顶。
  final Set<int> _loggedConsole = <int>{};
  static const int _maxConsoleLogs = 40;

  /// 当前这次顶层导航是否可信（用户点链接 / 地址栏输入 / 站内跳转）。
  ///
  /// 只在 [shouldOverrideUrlLoading] 里判定，`onLoadStart` / `onLoadStop`
  /// 拿它决定要不要把地址记成资源来源页。
  bool _navTrusted = true;

  /// 上一次 onLoadStart 的「页面身份」（scheme+host+path，忽略 query/锚点）。
  /// 用来区分「真的换了页面」和「同一页 reload / WAF 挑战跳回」——后者不该
  /// 清空刚抓到的资源，否则会出现日志里 captured 有值、抽屉却空的情况。
  String? _lastPageKey;

  /// 已隔离过的站。同一广告站 30 秒内只开一个后台页签。
  final Map<String, DateTime> _isolatedHosts = <String, DateTime>{};

  final NavGuard _guard = NavGuard();

  BrowserTab get _tab => widget.tab;
  SnifferService get _sniffer => widget.tab.sniffer;

  @override
  void initState() {
    super.initState();
    _tabs = ref.read(tabManagerProvider);
    _useCdp = PlatformInfo.isWindowsDesktop && !_debugOff('SNIFF_DISABLE_CDP');
    _cdp = CdpSniffer(_sniffer);

    _settings = InAppWebViewSettings(
      javaScriptEnabled: true,
      // 部分站点（如 netbian）详情页是 https、壁纸原图却是 http。默认策略
      // 会直接拦掉这类图片请求，嗅探层连 URL 都拿不到，只能抓到一堆装饰图。
      mixedContentMode: MixedContentMode.MIXED_CONTENT_ALWAYS_ALLOW,
      // 视频站的播放器基本都要求自动播放能力，否则点了也没反应
      mediaPlaybackRequiresUserGesture: false,
      allowsInlineMediaPlayback: true,
      // Windows 上必须关掉：这个开关会把每个请求挂起等 Dart 回话，直接卡死页面。
      // 移动端保留，因为 Android / ArkWeb 的实现是异步的，不阻塞加载。
      useShouldInterceptRequest: !_useCdp,
      useOnLoadResource: !_useCdp,
      // 移动端拦掉 bilibili:// / intent:// 这类唤起 App 的跳转，否则整页会跳到
      // ERR_UNKNOWN_URL_SCHEME 错误页。Windows 不启用：插件开启后会改走另一条
      // 路径触发 onLoadStart，而 CDP 嗅探依赖那条路径的时序，不动已验过的桌面链路。
      useShouldOverrideUrlLoading: !_useCdp,
      // 鸿蒙适配版的 transparentBackground 有已知缺陷，保持 false
      transparentBackground: false,
      supportZoom: true,
      builtInZoomControls: true,
      displayZoomControls: false,
      javaScriptCanOpenWindowsAutomatically: true,
      // 多页签由我们自己接管（注入脚本拦 target=_blank / window.open），
      // 不需要原生的多窗口机制 —— 那套需要把 windowId 绑定到新的 WebView，
      // 而新 WebView 是异步建出来的，时序很难对齐。
      supportMultipleWindows: false,
      // 保留系统原生长按菜单：纯文字（正文段落）没有可打开的链接，
      // 只能靠系统的「复制/全选」。自定义链接菜单靠 JS 长按，两者各管一段。
      disableContextMenu: false,
      thirdPartyCookiesEnabled: true,
    );

    logInfo(
      'WebView',
      '初始化 ${_tab.id}，平台=${PlatformInfo.displayName}，'
          '嗅探通道=${_useCdp ? "CDP" : "原生回调"}',
    );
  }

  @override
  void dispose() {
    _cdp.dispose(_controller);
    // 原生控制器随后就被销毁，状态对象上不能再留着引用。
    _tabs.detachWeb(_tab.id);
    super.dispose();
  }

  /// 顶层导航的放行判断。
  ///
  /// 判定规则都在 [NavGuard] 里，这里只负责三件杂事：
  ///
  /// - 非网页协议（`intent://`、`bilibili://`、`weixin://`）一律取消，
  ///   否则会落到 ERR_UNKNOWN_URL_SCHEME 错误页；
  /// - 服务器重定向沿用本次导航的可信度 —— 302 到哪儿是站点自己的决定；
  /// - 把页面刚上报的点击喂给判定，让「脚本中转的点击」不被当成弹窗。
  ///
  /// 拦截的第二个作用是保住来源页。当前页一旦被顶成广告落地页，之后嗅探到的
  /// m3u8 会带着广告站的 Referer 去下载，服务端校验必然 403。
  Future<NavigationActionPolicy> _handleNavigation(
    InAppWebViewController controller,
    NavigationAction action,
  ) async {
    final String url = action.request.url?.toString() ?? '';
    final String scheme = Uri.tryParse(url)?.scheme.toLowerCase() ?? '';
    if (scheme != 'http' && scheme != 'https') {
      logWarn('WebView', '拦截非网页协议跳转: $url');
      return NavigationActionPolicy.CANCEL;
    }

    // 新页签首地址 / 地址栏提交 / 刷新 / 前进后退：用户的明确意图，走的是
    // 程序化 loadUrl（hasGesture=false），直接放行——否则会被下面的判定
    // 当成脚本跳转拦掉，表现为「新开的页签是白屏」。
    if (_tab.page.takeTrustedNavigation()) {
      _navTrusted = true;
      return NavigationActionPolicy.ALLOW;
    }

    // 服务器重定向沿用本次导航的可信度：302 到哪儿是站点自己的决定。
    if (action.isRedirect == true) return NavigationActionPolicy.ALLOW;

    // 后台页签的 WebView 是挂起状态，求值可能一直不返回。导航判定必须
    // 在几百毫秒内给出结论，否则插件那边会等不到回话，这次导航就卡住了。
    final (String, int)? tap = await _readPageTap(
      controller,
    ).timeout(const Duration(milliseconds: 300), onTimeout: () => null);
    if (tap != null) _guard.noteTap(href: tap.$1, atMs: tap.$2);

    final NavVerdict verdict = _guard.decide(
      url: url,
      currentUrl: _tab.page.currentUrl,
      hasUserGesture: action.hasGesture == true,
      enabled: _tabs.blockAutoRedirect,
      nowMs: DateTime.now().millisecondsSinceEpoch,
    );

    _navTrusted = verdict == NavVerdict.allow;
    if (verdict == NavVerdict.isolate) {
      _isolate(url);
      return NavigationActionPolicy.CANCEL;
    }
    return NavigationActionPolicy.ALLOW;
  }

  /// 读页面最近一次点击：`href`（可能是空串）与发生时间。
  ///
  /// `window.__sbLastTap` 由 [_pagePatch] 写入，格式 `href \t 毫秒时间戳`。
  /// 取不到（脚本还没注入、进程刚起来）就返回 null，交给判定按保守方式处理。
  Future<(String, int)?> _readPageTap(InAppWebViewController controller) async {
    try {
      final Object? raw = await controller.evaluateJavascript(
        source: 'window.__sbLastTap || ""',
      );
      String text = '$raw';
      if (text.length >= 2 && text.startsWith('"') && text.endsWith('"')) {
        text = text.substring(1, text.length - 1);
      }
      final int sep = text.lastIndexOf('\t');
      if (sep < 0) return null;
      final int? at = int.tryParse(text.substring(sep + 1));
      if (at == null) return null;
      return (text.substring(0, sep), at);
    } catch (e) {
      logDebug('WebView', '读取页面点击失败: $e');
      return null;
    }
  }

  /// 把可疑跳转隔离到后台页签，当前页一行不动。
  ///
  /// 隔离页里自己还会继续跳（广告落地页就是这么干的），那边不再派生，
  /// 否则点一次能裂变出十几个页签；同一个广告站 30 秒内也只留一个。
  void _isolate(String url) {
    if (_tab.spawnedInBackground) {
      logInfo('WebView', '隔离页内忽略后续跳转: $url');
      return;
    }

    final String host = Uri.tryParse(url)?.host ?? url;
    final DateTime now = DateTime.now();
    final DateTime? last = _isolatedHosts[host];
    if (last != null && now.difference(last) < const Duration(seconds: 30)) {
      return;
    }
    _isolatedHosts[host] = now;

    final BrowserTab? tab = _tabs.openInBackground(url);
    logWarn('WebView', '已把跳转隔离到后台页签: $url');
    if (tab == null) return;
    showAppToast(
      '已在后台页签打开：$host',
      duration: const Duration(seconds: 4),
      actionLabel: '查看',
      onAction: () => _tabs.activateTab(tab.id),
    );
  }

  void _capture(String url) {
    if (url.isEmpty) return;
    _sniffer.capture(url: url);
  }

  /// 页面身份：只取 scheme+host+path，丢掉 query 和锚点。
  ///
  /// 同一页面的多次 onLoadStart（下拉刷新、WAF 挑战跳回、location.reload）
  /// 会得到同一个 key；真正点链接换页则 key 不同。用它决定要不要清空资源列表。
  static String? _pageKey(Uri? url) {
    if (url == null || !url.hasScheme) return null;
    return '${url.scheme}://${url.host}${url.path}';
  }

  /// 读取页面声明的站点图标地址：优先 `link[rel*=icon]`，没有就退回
  /// `/favicon.ico`（能否加载由界面侧 Image 失败回退兜底）。
  static const String _faviconProbe = r'''
(function () {
  var links = document.querySelectorAll(
    'link[rel~="icon"],link[rel="shortcut icon"],link[rel="apple-touch-icon"],link[rel="apple-touch-icon-precomposed"]'
  );
  for (var i = 0; i < links.length; i++) {
    var href = links[i].href || '';
    if (/^https?:\/\//i.test(href)) return href;
  }
  if (/^https?:$/.test(location.protocol)) return location.origin + '/favicon.ico';
  return '';
})();
''';

  /// 自动播放兜底脚本。
  ///
  /// Chromium 的自动播放策略规定：**带声音**的音视频必须由用户手势触发。
  /// 内嵌 WebView 里没有这个手势上下文，站点写了 `autoplay` 也可能只是停住，
  /// 而同一个页面在系统浏览器里能播（顶层页面有用户激活 / 媒体参与度打分）。
  ///
  /// 但「把页面上所有 autoplay 视频都拉起来」在视频列表页是灾难：一屏十张卡片
  /// 就是十路同时解码，CPU 和内存立刻见底。所以这里加了三道限制：
  ///
  /// - 页面里**已经有视频在播**就不插手（用户自己点了，或者站点已经启动了）；
  /// - 只处理**视口内**、且宽高都不小于 40px 的（排除 1×1 的统计 / 探针 video）；
  /// - **一次只启动一个**。
  ///
  /// 剩下的交给 `_mediaGovernor`：谁开始播，就把其它全暂停。
  static const String _autoplayNudge = r'''
(function () {
  try {
    var vh = window.innerHeight || 0;
    var all = document.querySelectorAll('video');
    for (var j = 0; j < all.length; j++) {
      if (!all[j].paused) return 0;
    }

    var videos = document.querySelectorAll('video[autoplay]');
    for (var i = 0; i < videos.length; i++) {
      var v = videos[i];
      if (!v.paused) continue;
      var r = v.getBoundingClientRect();
      if (r.width < 40 || r.height < 40) continue;
      if (r.bottom <= 0 || r.top >= vh) continue;
      if (!v.muted) v.muted = true;
      var p = v.play();
      if (p && p.catch) p.catch(function () {});
      return 1;
    }
    return 0;
  } catch (e) { return -1; }
})();
''';

  /// 页面内媒体治理：播放互斥 + 后台暂停。
  ///
  /// 两件事：
  ///
  /// 1. **播放互斥**。站点自己的列表页常常让每个卡片都自动预览，声音叠在一起
  ///    之外，每个 `<video>` 都是一个独立解码器。这里监听 `play`（capture 阶段，
  ///    比站点自己的监听更早），谁开始播就把其它全部暂停。
  /// 2. **整页暂停**。暴露 `__sbMediaGovernor.pauseAll()`，切页签时由 Dart 调用。
  ///
  /// 注入失败只影响省电，不影响页面本身，所以整段包在 try 里。
  static const String _mediaGovernor = r'''
(function () {
  if (window.__sbMediaGovernor) return 'skip';

  function mediaNodes() {
    return document.querySelectorAll('video, audio');
  }

  document.addEventListener('play', function (e) {
    var target = e.target;
    if (!target) return;
    var tag = target.tagName;
    if (tag !== 'VIDEO' && tag !== 'AUDIO') return;
    var all = mediaNodes();
    for (var i = 0; i < all.length; i++) {
      var m = all[i];
      if (m === target || m.paused) continue;
      try { m.pause(); } catch (err) {}
    }
  }, true);

  window.__sbMediaGovernor = {
    pauseAll: function () {
      var all = mediaNodes();
      var paused = 0;
      for (var i = 0; i < all.length; i++) {
        if (all[i].paused) continue;
        try { all[i].pause(); paused++; } catch (err) {}
      }
      return paused;
    }
  };

  return 'ok';
})();
''';

  /// 页面侧补丁，一个页面只注入一次。
  ///
  /// 三件事：
  ///
  /// 1. 把「新窗口打开」改写为「新页签打开」。`supportMultipleWindows: false`
  ///    时，站点的 `target=_blank` 和 `window.open` 会被 WebView 直接在当前页
  ///    打开 —— 用户点一个链接，当前页就被顶掉了。这里在 DOM 层接管：
  ///    `a[target=_blank]` 的点击（capture 阶段，比站点自己的代理更早）、
  ///    `window.open(url)`、桌面习惯的 Ctrl / Cmd + 点击。不改
  ///    `window.location` 的跳转 —— 那是页面内导航，本来就该留在当前页签。
  /// 2. **记录真实点击**（`window.__sbLastTap` = `href \t 时间戳`）。原生
  ///    `shouldOverrideUrlLoading` 拿不到可靠手势，导航判定要回来问页面。
  /// 3. 点击时通知 Dart 收起地址栏键盘 —— 网页是 platform view，那里的
  ///    点击 Flutter 收不到，只能让页面自己喊一声。
  static const String _pagePatch = r'''
(function () {
  if (window.__sbTabPatch) return 'skip';
  window.__sbTabPatch = true;

  function openInTab(url) {
    try {
      window.flutter_inappwebview.callHandler('sb_open_tab', String(url));
    } catch (e) {}
  }

  var rawOpen = window.open;
  window.open = function (url) {
    if (typeof url === 'string') {
      var u = url.trim().toLowerCase();
      if (u.indexOf('http://') === 0 || u.indexOf('https://') === 0) {
        openInTab(url);
        return null;
      }
    }
    return rawOpen ? rawOpen.apply(window, arguments) : null;
  };

  document.addEventListener('click', function (e) {
    // 长按菜单弹出后松开手指会补一个 click，吞掉它，避免误开链接。
    // 标志由 touchstart 重置、fire 置位，覆盖「按住很久才松手」的情况。
    if (window.__sbLongPressFired) {
      window.__sbLongPressFired = false;
      e.preventDefault();
      e.stopPropagation();
      return;
    }
    var href = '';
    var anchor = e.target;
    while (anchor && anchor.tagName !== 'A') anchor = anchor.parentElement;
    if (anchor) {
      var lower = (anchor.href || '').toLowerCase();
      if (lower.indexOf('http://') === 0 || lower.indexOf('https://') === 0) {
        href = anchor.href;
      }
    }
    window.__sbLastTap = href + '\t' + Date.now();
    try {
      window.flutter_inappwebview.callHandler('sb_user_tap');
    } catch (err) {}
  }, true);

  document.addEventListener('click', function (e) {
    var node = e.target;
    while (node && node.tagName !== 'A') node = node.parentElement;
    if (!node) return;
    var href = node.href || '';
    var u = href.toLowerCase();
    if (u.indexOf('http://') !== 0 && u.indexOf('https://') !== 0) return;
    var blank = (node.getAttribute('target') || '').toLowerCase() === '_blank';
    if (!blank && !e.ctrlKey && !e.metaKey) return;
    e.preventDefault();
    openInTab(href);
  }, true);

  // 长按弹出 App 自己的操作菜单（新标签 / 后台 / 复制）。
  // 真机上 WebView 原生长按菜单会抢先弹出、JS 的 contextmenu 事件常不派发，
  // 所以移动端自己用 touch 计时判定长按；桌面端仍走右键。
  (function () {
    function absUrl(raw) {
      if (!raw) return '';
      var abs = raw;
      try { abs = new URL(raw, location.href).href; } catch (err) {}
      var v = abs.toLowerCase();
      if (v.indexOf('http://') === 0 || v.indexOf('https://') === 0) return abs;
      return '';
    }
    function anchorHref(el) {
      // 有的站点卡片是 <a> 但没有 href，靠 data-href / data-url 存跳转地址。
      return absUrl(el.href || el.getAttribute('data-href') || el.getAttribute('data-url'));
    }
    function imageUrl(el) {
      return absUrl(el.currentSrc || el.src || el.getAttribute('data-src') || el.getAttribute('data-original'));
    }
    function videoUrl(el) {
      var raw = el.currentSrc || el.src;
      if (!raw && el.querySelector) {
        var s = el.querySelector('source');
        if (s) raw = s.getAttribute('src') || s.src;
      }
      return absUrl(raw);
    }
    function isVideoUrl(raw) {
      var v = (raw || '').toLowerCase();
      return /\/v\/|\/video|watch|player|\/play|\.mp4|\.m3u8|\.webm|ac=|bilibili\.com\/video|douyin\.com\/video/.test(v);
    }
    // 视频卡片：卡片容器里放着 video，或卡片本身指向视频页。
    // 视频站（如 A 站）列表卡片常常没有 <a href>，靠 resource-id 之类的属性表达目标。
    function cardTarget(el) {
      var card = el;
      for (var d = 0; card && d < 6; d++, card = card.parentElement) {
        if (card.tagName === 'BODY' || card.tagName === 'HTML') break;
        var cls = typeof card.className === 'string' ? card.className : '';
        var isCard = /(card|feed|video|thumb|play)/i.test(cls) ||
          (card.tagName === 'LI' && card.hasAttribute && card.hasAttribute('resource-id'));
        if (!isCard) continue;
        var rid = card.getAttribute ? card.getAttribute('resource-id') : '';
        if (rid && /^\d+$/.test(rid) && location.hostname.indexOf('acfun.cn') >= 0) {
          return { kind: 'video', url: 'https://m.acfun.cn/v/?ac=' + rid };
        }
        var v = card.querySelector ? card.querySelector('video') : null;
        if (v) {
          var vu = videoUrl(v);
          if (vu) return { kind: 'video', url: vu };
        }
        var linkEl = card.tagName === 'A'
          ? card
          : (card.querySelector ? card.querySelector('a[href],a[data-href],a[data-url]') : null);
        if (linkEl) {
          var lu = anchorHref(linkEl);
          if (lu) return { kind: isVideoUrl(lu) ? 'video' : 'link', url: lu };
        }
        var attr = card.getAttribute
          ? (card.getAttribute('data-href') || card.getAttribute('data-url') || card.getAttribute('data-link'))
          : '';
        if (attr) {
          var au = absUrl(attr);
          if (au) return { kind: isVideoUrl(au) ? 'video' : 'link', url: au };
        }
      }
      return null;
    }
    // 返回 { kind, url }：图片 / 视频卡片 / 普通链接各自走对应菜单；
    // 纯文本返回 null，不拦截，交给系统自带的文本选择与复制。
    function resolveTarget(el) {
      if (!el || el.nodeType !== 1) return null;
      var card = cardTarget(el);
      if (card) return card;
      for (var n = el, i = 0; n && i < 3; n = n.parentElement, i++) {
        if (n.tagName === 'IMG') {
          var iu = imageUrl(n);
          if (iu) return { kind: 'image', url: iu };
        }
        if (n.tagName === 'VIDEO' || n.tagName === 'SOURCE') {
          var vu = videoUrl(n);
          if (vu) return { kind: 'video', url: vu };
        }
      }
      // 普通链接。
      for (var a = el; a && a.nodeType === 1; a = a.parentElement) {
        if (a.tagName === 'A') {
          var hu = anchorHref(a);
          if (hu) return { kind: 'link', url: hu };
        }
      }
      return null;
    }
    var lpTimer = null, lpTarget = null, lpFired = false;

    function fire(target) {
      lpFired = true;
      // 长按后松开手指会补一个 click，用标志位让点击拦截吞掉它，
      // 直到下一次 touchstart 才重置（时间窗口不可靠：用户可能按住很久）。
      window.__sbLongPressFired = true;
      try {
        window.flutter_inappwebview.callHandler('sb_link_menu', target.kind, target.url || '');
      } catch (err) {}
    }
    function cancelLp() {
      if (lpTimer !== null) { clearTimeout(lpTimer); lpTimer = null; }
      lpTarget = null;
    }
    // 桌面右键：替掉系统菜单，拿到同一套操作项。
    document.addEventListener('contextmenu', function (e) {
      var target = resolveTarget(e.target);
      if (!target) return;
      e.preventDefault();
      // 移动端长按也会派发 contextmenu，与定时器只允许触发一次。
      if (lpFired) return;
      if (lpTimer !== null) { clearTimeout(lpTimer); lpTimer = null; }
      fire(target);
    }, true);
    // 移动端长按：touchstart 时启动独立定时器，到点即触发。
    // 真机日志证实华为 WebView 长按约 280ms 就派发 touchcancel 把手势接管走，
    // 所以 touchcancel 不取消定时器；手指真的滑动（touchmove）才算放弃。
    document.addEventListener('touchstart', function (e) {
      cancelLp();
      lpFired = false;
      window.__sbLongPressFired = false;
      if (e.touches.length !== 1) return;
      var x = e.touches[0].clientX;
      var y = e.touches[0].clientY;
      // 长按后系统可能插入覆盖层，e.target 变成系统的 DIV，
      // 所以按手指坐标从最上层真实元素往上找。
      var hit = document.elementFromPoint(x, y);
      var target = resolveTarget(hit) || resolveTarget(e.target);
      if (!target) return;
      lpTarget = target;
      lpTimer = setTimeout(function () {
        lpTimer = null;
        if (lpFired || !lpTarget) return;
        var firing = lpTarget;
        lpTarget = null;
        fire(firing);
      }, 500);
    }, { passive: true, capture: true });
    // 页面真的滚起来就取消长按，避免滑动时误弹菜单。
    // 不按 touchmove 位移判断：华为 WebView 长按期间坐标会跳变，误伤正常长按。
    window.addEventListener('scroll', function () {
      cancelLp();
    }, { passive: true, capture: true });
    // 手指抬起：短按立刻取消定时器，否则每次轻点都会在 500ms 后弹菜单。
    // touchcancel 不能取消——华为长按会先派发它，手指没滑动就不是滚动取消。
    document.addEventListener('touchend', function () {
      cancelLp();
    }, { passive: true, capture: true });
  })();

  return 'ok';
})();
''';

  /// 从页面 DOM 兜底捞媒体链接。
  ///
  /// 为什么需要：壁纸 / 图库站的大图常是懒加载（`data-src`）或只放在
  /// `srcset` / `<a href>` 里，真正的高清图请求可能被 WAF 拦在发起前，
  /// 原生嗅探通道（shouldIntercept / onLoadResource）根本看不到 —— 表现
  /// 就是「网页上看得见大图，嗅探列表里只有小图」。DOM 里一定有它的地址，
  /// 页面加载完扫一遍补进嗅探即可。
  ///
  /// 只认带媒体扩展名的绝对 URL：CSS background、base64、装饰 svg 一律不碰，
  /// 交给 [SnifferService.capture] 做最终分类、去重和忽略规则判断。
  /// `srcset` 取描述符最大的那一档（2x > 1x、宽 > 窄），保证捞到的是高清版。
  static const String _domMediaHarvest = r'''
(function () {
  var found = [];
  var media = /\.(jpg|jpeg|png|gif|webp|bmp|avif|mp4|m4v|webm|mp3|m4a|aac|flac|m3u8|mpd)(\?|#|$)/i;

  function add(u) {
    if (!u || typeof u !== 'string') return;
    u = u.trim();
    if (u.indexOf('data:') === 0 || u.indexOf('blob:') === 0) return;
    if (u.indexOf('//') === 0) u = location.protocol + u;
    if (u.indexOf('http://') !== 0 && u.indexOf('https://') !== 0) return;
    if (!media.test(u)) return;
    if (found.indexOf(u) < 0) found.push(u);
  }

  // srcset：按像素密度 / 宽度描述符取最大的一档。
  function addSrcset(set) {
    if (!set) return;
    var best = '', bestScore = 0;
    set.split(',').forEach(function (part) {
      var bits = part.trim().split(/\s+/);
      if (!bits.length) return;
      var score = 0;
      if (bits.length > 1) {
        var d = parseFloat(bits[1]);
        if (!isNaN(d)) score = bits[1].indexOf('x') >= 0 ? d * 10000 : d;
      }
      if (score >= bestScore) { bestScore = score; best = bits[0]; }
    });
    add(best);
  }

  var imgs = document.querySelectorAll('img');
  for (var i = 0; i < imgs.length; i++) {
    var im = imgs[i];
    add(im.currentSrc);
    add(im.src);
    add(im.getAttribute('data-src'));
    add(im.getAttribute('data-original'));
    addSrcset(im.getAttribute('srcset'));
    addSrcset(im.getAttribute('data-srcset'));
  }
  var sources = document.querySelectorAll('source');
  for (var j = 0; j < sources.length; j++) {
    add(sources[j].src);
    addSrcset(sources[j].getAttribute('srcset'));
  }
  var anchors = document.querySelectorAll('a[href]');
  for (var k = 0; k < anchors.length; k++) {
    add(anchors[k].href);
  }
  return found;
})();
''';

  /// 记一条浏览历史。
  ///
  /// 只有真正加载完成的网页才记：`onLoadStart` 里记会把失败页、被拦的重定向
  /// 也写进去。标题要在 `handleLoadStop` 之后取，那时 `getTitle()` 才回来。
  void _recordHistory(WebUri? url) {
    final String pageUrl = url?.toString() ?? '';
    if (!HistoryService.isWebUrl(pageUrl)) return;
    ref.read(historyProvider).record(url: pageUrl, title: _tab.page.title);
  }

  /// 触发一次自动播放兜底。失败只记日志，不影响页面。
  ///
  /// 非前台页签不调用：后台页面自己播起来是最没有理由的耗电。
  Future<void> _nudgeAutoplay(InAppWebViewController controller) async {
    if (!widget.active) return;
    try {
      final Object? result = await controller.evaluateJavascript(
        source: _autoplayNudge,
      );
      final int kicked = result is int ? result : int.tryParse('$result') ?? 0;
      if (kicked > 0) {
        logInfo('WebView', '自动播放兜底：已启动 $kicked 个 video[autoplay]');
      }
    } catch (e) {
      logWarn('WebView', '自动播放兜底脚本执行失败: $e');
    }
  }

  /// 注入媒体治理脚本（播放互斥 + 暂停入口）。页面换掉后 window 是新的，要重注。
  Future<void> _installMediaGovernor(InAppWebViewController controller) async {
    try {
      await controller.evaluateJavascript(source: _mediaGovernor);
    } catch (e) {
      logWarn('WebView', '媒体治理脚本执行失败: $e');
    }
  }

  /// 暂停页面里正在播放的所有音视频。切走页签时调用。
  Future<void> _pauseMedia(InAppWebViewController controller) async {
    try {
      final Object? paused = await controller.evaluateJavascript(
        source:
            'window.__sbMediaGovernor ? '
            'window.__sbMediaGovernor.pauseAll() : 0',
      );
      final int count = paused is int ? paused : int.tryParse('$paused') ?? 0;
      if (count > 0) {
        logInfo('WebView', '切走页签，已暂停 $count 个媒体（${_tab.id}）');
      }
    } catch (e) {
      logDebug('WebView', '暂停媒体失败（${_tab.id}）: $e');
    }
  }

  /// 前台 / 后台切换时挂起或恢复 WebView。
  ///
  /// `pause()` 在 Android 上对应 `WebView.onPause()`，Windows 上对应
  /// `ICoreWebView2.TrySuspend`——前者停掉绘制与动画，后者还会把渲染进程挂起，
  /// 后台页签不再吃 CPU。两者都**不**停 JS 定时器，所以媒体要单独用脚本暂停。
  ///
  /// 切回前台**不自动续播**：等同于系统浏览器切后台的行为，用户自己点播放。
  void _applyActive(bool active) {
    final InAppWebViewController? controller = _controller;
    if (controller == null) return;
    if (active) {
      unawaited(controller.resume());
      return;
    }
    unawaited(_pauseMedia(controller));
    unawaited(controller.pause());
    logInfo('WebView', '页签转入后台，挂起 WebView（${_tab.id}）');
  }

  @override
  void didUpdateWidget(covariant WebViewHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) {
      _applyActive(widget.active);
    }
  }

  /// 每次加载完成后补一次页面补丁（页面换掉后 window 是新的）。
  Future<void> _installPagePatch(InAppWebViewController controller) async {
    try {
      final Object? result = await controller.evaluateJavascript(
        source: _pagePatch,
      );
      if ('$result' == 'ok') {
        logInfo('WebView', '已接管新窗口打开与页面点击上报（${_tab.id}）');
      }
    } catch (e) {
      logWarn('WebView', '页面补丁执行失败: $e');
    }
  }

  /// 读取当前页面的站点图标地址并写进页签，供页签切换器替换默认图标。
  Future<void> _refreshFavicon(InAppWebViewController controller) async {
    try {
      final Object? raw = await controller.evaluateJavascript(
        source: _faviconProbe,
      );
      String fav = raw is String ? raw : '';
      if (fav.length >= 2 && fav.startsWith('"') && fav.endsWith('"')) {
        fav = fav.substring(1, fav.length - 1);
      }
      if (fav.isNotEmpty) _tabs.handleFavicon(_tab.id, fav);
    } catch (e) {
      logDebug('WebView', '读取站点图标失败: $e');
    }
  }

  /// 长按图片 / 视频卡片 / 普通链接（桌面右键）后的操作菜单。
  ///
  /// JS 侧按命中元素区分图片 / 视频卡片 / 普通链接，各自给对应动作；
  /// 纯文本不拦截，交给系统原生的文本选择与复制。
  /// 用底部抽屉而非浮层菜单：网页是 platform view，浮层压不住；返回
  /// 手势也交给 Navigator，不用和浏览器的 PopScope 抢。
  Future<void> _showLinkMenu(String kind, String url) async {
    // 长按与右键可能同时报到，菜单已弹出时忽略后续请求。
    if (_menuOpen) return;
    _menuOpen = true;
    try {
      final bool isVideo = kind == 'video';
      final String? action = await showDrawerSheet<String>(
        context: context,
        builder: (BuildContext sheetContext) =>
            _LinkActionSheet(kind: kind, url: url),
      );
      if (action == null || !mounted) return;
      switch (action) {
        case 'tab':
          unawaited(_tabs.openInNewTab(url));
          break;
        case 'background':
          _tabs.openInBackground(url);
          showAppToast(isVideo ? '已在后台页签打开视频' : '已在后台页签打开');
          break;
        case 'copy':
          await Clipboard.setData(ClipboardData(text: url));
          if (mounted) showAppToast('链接已复制');
          break;
        case 'save':
          _saveImage(url);
          break;
      }
    } finally {
      _menuOpen = false;
    }
  }

  /// 长按图片选「保存图片」：复用嗅探下载队列，已有条目直接用，
  /// 没有就先补捕获一条图片（带当前页 Referer / 请求头）。
  void _saveImage(String url) {
    // 页面里的图片地址可能是无扩展名的 CDN 地址，显式带上 image MIME 让它入列。
    MediaItem? item = _sniffer.capture(url: url, mimeType: 'image/*');
    if (item == null) {
      for (final MediaItem existing in ref.read(snifferProvider).items) {
        if (existing.url == url) {
          item = existing;
          break;
        }
      }
    }
    if (item == null) {
      showAppToast('无法保存该图片');
      return;
    }
    enqueueDownload(context, ref, item);
  }

  /// 页面加载完成后从 DOM 兜底补抓媒体链接。
  ///
  /// 和原生嗅探互补：那条路靠请求真的发出去，懒加载 / WAF 拦截前的大图
  /// 看不到；这条路直接读 DOM，网页显示得出来的图就一定有地址。
  /// 失败只记日志，绝不影响页面。
  Future<void> _harvestDomMedia(InAppWebViewController controller) async {
    try {
      final Object? raw = await controller.evaluateJavascript(
        source: _domMediaHarvest,
      );
      if (raw is! List) return;
      int added = 0;
      for (final Object? value in raw) {
        final String? url = value is String ? value : null;
        if (url == null || url.isEmpty) continue;
        if (_sniffer.capture(url: url) != null) added++;
      }
      if (added > 0) {
        AppLog.instance.bump('sniffer.domHarvest', delta: added);
        logInfo('WebView', 'DOM 兜底补抓 $added 个资源（${_tab.id}）');
      }
    } catch (e) {
      logDebug('WebView', 'DOM 媒体扫描失败: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final String? initialUrl = _tab.pendingUrl;
    // 诊断开关：错误类回调在 Windows 上是否接线
    final bool errorCallbacks = !_debugOff('SNIFF_DISABLE_ERROR_CB');
    // 鸿蒙适配版的 onReceivedError 有已知空指针缺陷（对应 PR 尚未合入），
    // 那边不接这个回调，避免为了日志反而引入崩溃。
    final bool useErrorCallback =
        errorCallbacks && PlatformInfo.current != AppPlatform.ohos;

    return InAppWebView(
      initialUrlRequest: initialUrl == null
          ? null
          : URLRequest(url: WebUri(initialUrl)),
      // 外层浏览器页面挂着 GestureDetector（收键盘），不加这个 WebView 会在
      // 手势竞争里吃亏：原生长按选字、拖选会被 Flutter 侧吃掉。
      gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
        Factory<EagerGestureRecognizer>(() => EagerGestureRecognizer()),
      },
      initialSettings: _settings,
      onWebViewCreated: (InAppWebViewController controller) {
        _controller = controller;
        // initialUrlRequest 只在创建时生效，用掉就清掉，
        // 免得休眠页签恢复时又加载一次同样的地址。
        _tab.pendingUrl = null;
        if (initialUrl != null) {
          // 休眠页签恢复：用户切回页签就是明确意图，放行这次程序化导航。
          _tab.page.markTrustedNavigation();
        }
        AppLog.instance.bump('webview.created');
        logInfo('WebView', 'WebView 创建完成（${_tab.id}）');
        _tabs.attach(_tab.id, controller);
        try {
          controller.addJavaScriptHandler(
            handlerName: 'sb_open_tab',
            callback: (List<dynamic> args) {
              final String url = args.isEmpty ? '' : '${args.first}';
              if (url.isNotEmpty) {
                unawaited(_tabs.openInNewTab(url));
              }
              return null;
            },
          );
        } catch (e) {
          logWarn('WebView', '注册新页签通道失败: $e');
        }
        try {
          controller.addJavaScriptHandler(
            handlerName: 'sb_user_tap',
            // 网页是 platform view，那里的点击 Flutter 拿不到，
            // 地址栏的焦点（以及键盘）只能靠页面喊一声才收得起来。
            callback: (List<dynamic> args) {
              FocusManager.instance.primaryFocus?.unfocus();
              return null;
            },
          );
        } catch (e) {
          logWarn('WebView', '注册点击通道失败: $e');
        }
        try {
          controller.addJavaScriptHandler(
            handlerName: 'sb_link_menu',
            callback: (List<dynamic> args) {
              final String kind = args.length > 1 ? '${args[0]}' : 'link';
              final String url = args.length > 1 ? '${args[1]}' : '';
              if (url.isNotEmpty) unawaited(_showLinkMenu(kind, url));
              return null;
            },
          );
        } catch (e) {
          logWarn('WebView', '注册链接菜单通道失败: $e');
        }
        if (_useCdp) {
          // 不 await：挂载失败不应该挡住页面加载，内部已经记了日志。
          _cdp.install(controller);
        }
        // 新页签默认在前台，这条只在「恢复的页签不是当前页」时才走到。
        if (!widget.active) _applyActive(false);
      },
      // 只放行 http/https，其余协议（bilibili:// / intent:// / weixin:// 等）
      // 是站点用来唤起原生 App 的，WebView 解析不了。取消后当前页面保持不变。
      // 必须显式返回 ALLOW：插件把 Dart 侧的 null 解码成 CANCEL，返回 null 会拦掉所有导航。
      shouldOverrideUrlLoading: _useCdp ? null : _handleNavigation,
      onLoadStart: (InAppWebViewController controller, WebUri? url) {
        AppLog.instance.bump('webview.loadStart');
        // 换页面就清空本页签的捕获列表：跨页面的资源混在一起，用户很容易下错东西。
        // 但同一页的 reload（WAF 挑战跳回、下拉刷新、location.reload）不该清——
        // 否则刚抓到的图片被清掉，日志里 captured 有值、抽屉却空。只清自己这一份。
        final String? key = _pageKey(url);
        final bool samePage = key != null && key == _lastPageKey;
        if (!samePage) {
          _sniffer.clear();
          _lastPageKey = key;
        }
        _sniffer.setCurrentPage(url?.toString(), trusted: _navTrusted);
        _tabs.handleLoadStart(_tab.id, url);
        logInfo(
          'WebView',
          '开始加载（${_tab.id}）: ${url ?? "(空)"}'
              '${samePage ? "（同页重载，保留已捕获资源）" : ""}',
        );
      },
      onLoadStop: (InAppWebViewController controller, WebUri? url) async {
        AppLog.instance.bump('webview.loadStop');
        _sniffer.setCurrentPage(url?.toString(), trusted: _navTrusted);
        final int captured = _sniffer.count;
        logInfo(
          'WebView',
          '加载完成（${_tab.id}）: ${url ?? "(空)"}，本页捕获 $captured 个资源',
        );
        if (captured == 0) {
          // 页面能打开但抓不到东西 = 嗅探通道没通。把这条单独记成 warn，
          // 免得淹没在普通日志里。
          logWarn(
            'WebView',
            '加载完成但捕获数为 0，嗅探通道可能未生效'
                '（通道=${_useCdp ? "CDP" : "原生回调"}）',
          );
        }
        await _tabs.handleLoadStop(_tab.id, url);
        _recordHistory(url);
        unawaited(_installPagePatch(controller));
        unawaited(_refreshFavicon(controller));
        unawaited(_installMediaGovernor(controller));
        // 懒加载图常在完成回调之后才挂 src，稍等一下再扫 DOM 兜底。
        Timer(const Duration(milliseconds: 800), () {
          if (mounted) unawaited(_harvestDomMedia(controller));
        });
        if (widget.active) {
          // 首屏视频的 src 常常是 hydration 之后才挂上去的，等一会儿再兜一次。
          unawaited(_nudgeAutoplay(controller));
          Timer(const Duration(milliseconds: 1500), () {
            if (!mounted) return;
            unawaited(_nudgeAutoplay(controller));
          });
        } else {
          // 后台页签加载完成时，页面的 autoplay 可能已经自己起来了。
          unawaited(_pauseMedia(controller));
        }
      },
      onProgressChanged: (InAppWebViewController controller, int progress) {
        _tabs.handleProgress(_tab.id, progress);
        // 每 25% 记一个计数，卡住时能看出停在哪一段
        if (progress % 25 == 0) {
          AppLog.instance.bump('webview.progress.$progress');
        }
      },
      // SPA 站点（哔哩哔哩等）换页走 history.pushState，不触发
      // loadStart/loadStop —— 顶栏前进后退的可用态和地址栏全靠这里刷新。
      onUpdateVisitedHistory:
          (InAppWebViewController controller, WebUri? url, bool? isReload) {
            _tabs.handleVisitedHistory(_tab.id, url);
          },
      onReceivedError: useErrorCallback
          ? (
              InAppWebViewController controller,
              WebResourceRequest request,
              WebResourceError error,
            ) {
              AppLog.instance.bump('webview.receivedError');
              logWarn(
                'WebView',
                '资源加载失败: ${request.url} — ${error.description}',
              );
            }
          : null,
      onReceivedHttpError: errorCallbacks
          ? (
              InAppWebViewController controller,
              WebResourceRequest request,
              WebResourceResponse errorResponse,
            ) {
              AppLog.instance.bump('webview.httpError');
              logWarn(
                'WebView',
                'HTTP ${errorResponse.statusCode}: ${request.url}',
              );
            }
          : null,
      onConsoleMessage: errorCallbacks
          ? (InAppWebViewController controller, ConsoleMessage message) {
              // 只记 error 级别，且按内容去重 + 封顶。
              if (message.messageLevel != ConsoleMessageLevel.ERROR) return;
              if (_loggedConsole.length >= _maxConsoleLogs) return;
              if (_loggedConsole.add(message.message.hashCode)) {
                logWarn('Console', message.message);
              }
            }
          : null,
      // 权限请求必须接管，不能留给插件默认实现。
      //
      // flutter_inappwebview_windows 0.6.0 的 PermissionRequestCallback 解码
      // 函数（webview_channel_delegate.cpp:57）漏了 null 检查：
      //
      //   return std::make_shared<PermissionResponse>(std::get<EncodableMap>(*value));
      //
      // Dart 侧不提供这个回调时，插件收到的是 null，`*value` 就是空指针，
      // `variant::index()` 读偏移 0x40 直接访问违规，整个进程闪退。
      // 任何申请通知 / 定位 / 摄像头权限的网站都会踩到（bing 不申请所以没事，
      // 掘金会申请）。
      //
      // 所以这里永远返回一个有效对象。做嗅探下载器用不到这些权限，一律拒绝。
      onPermissionRequest:
          (InAppWebViewController controller, PermissionRequest request) async {
            AppLog.instance.bump('webview.permissionRequest');
            logInfo(
              'WebView',
              '拒绝权限请求: ${request.resources} 来源=${request.origin}',
            );
            return PermissionResponse(
              resources: request.resources,
              action: PermissionResponseAction.DENY,
            );
          },
      // Windows 上这两个回调不接线：原生侧不触发，接了也是死代码。
      onLoadResource: _useCdp
          ? null
          : (InAppWebViewController controller, LoadedResource resource) {
              final String? url = resource.url?.toString();
              if (url != null) {
                AppLog.instance.bump('sniffer.onLoadResource');
                _capture(url);
              }
            },
      shouldInterceptRequest: _useCdp
          ? null
          : (
              InAppWebViewController controller,
              WebResourceRequest request,
            ) async {
              AppLog.instance.bump('sniffer.shouldIntercept');
              final String url = request.url.toString();
              final Map<String, String>? headers = request.headers;
              if (headers != null && headers.isNotEmpty) {
                _sniffer.cacheRequestHeaders(url, headers);
              }
              _capture(url);
              // 返回 null 表示不修改请求，交还给 WebView 自己处理。
              // 返回一个响应会接管请求，页面就会白屏。
              return null;
            },
    );
  }
}

/// 长按图片 / 视频 / 链接后的底部操作面板。
///
/// 沿用稿子抽屉外壳（fill-1 底、顶部圆角 22），动作区按 `.group` 白卡 +
/// `.row` 布局：36 彩色图标块 + 14px 标题，和设置 / 收藏页一致。
class _LinkActionSheet extends StatelessWidget {
  const _LinkActionSheet({required this.kind, required this.url});

  final String kind;
  final String url;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final bool isImage = kind == 'image';
    final bool isVideo = kind == 'video';
    final String title = isImage ? '图片' : (isVideo ? '视频' : '链接');
    final List<_LinkAction> actions = isImage
        ? const <_LinkAction>[
            _LinkAction('tab', '在新窗口打开图片', 'common/forward', _ActionTone.brand),
            _LinkAction('save', '保存图片', 'media/download', _ActionTone.success),
          ]
        : isVideo
        ? const <_LinkAction>[
            _LinkAction('tab', '在新窗口打开视频', 'common/forward', _ActionTone.brand),
            _LinkAction(
              'background',
              '在后台打开视频',
              'common/tabs',
              _ActionTone.violet,
            ),
          ]
        : const <_LinkAction>[
            _LinkAction('tab', '在新标签页里打开', 'common/forward', _ActionTone.brand),
            _LinkAction(
              'background',
              '后台新标签页打开',
              'common/tabs',
              _ActionTone.violet,
            ),
            _LinkAction('copy', '复制链接', 'common/clipboard', _ActionTone.info),
          ];

    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // 稿子 .grabber：44×4 圆角条，与页签 / 资源面板一致
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 10),
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: isDark ? scheme.outlineVariant : AppColors.borderStrong,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 6,
              children: <Widget>[
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: isDark ? scheme.onSurface : AppColors.text1,
                  ),
                ),
                Text(
                  url,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    color: isDark ? scheme.onSurfaceVariant : AppColors.text3,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Container(
              clipBehavior: Clip.antiAlias,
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
                  for (final (int i, _LinkAction action)
                      in actions.indexed) ...<Widget>[
                    if (i > 0)
                      Divider(
                        height: 1,
                        color: isDark
                            ? scheme.outlineVariant
                            : AppColors.border,
                      ),
                    _LinkActionRow(
                      action: action,
                      onTap: () => Navigator.of(context).pop(action.id),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 动作项配色，对应稿子 `.ri` 的 purple / violet / green / blue。
enum _ActionTone { brand, violet, success, info }

class _LinkAction {
  const _LinkAction(this.id, this.label, this.icon, this.tone);

  final String id;
  final String label;
  final String icon;
  final _ActionTone tone;
}

class _LinkActionRow extends StatelessWidget {
  const _LinkActionRow({required this.action, required this.onTap});

  final _LinkAction action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final (Color bg, Color fg) = switch (action.tone) {
      _ActionTone.brand =>
        isDark
            ? (scheme.primaryContainer, scheme.primary)
            : (AppColors.brand1, AppColors.brand5),
      _ActionTone.violet =>
        isDark
            ? (scheme.secondaryContainer, scheme.secondary)
            : (AppColors.accent1, const Color(0xFF9A16D8)),
      _ActionTone.success =>
        isDark
            ? (const Color(0xFF173A2D), AppColors.darkSuccess)
            : (AppColors.successBg, AppColors.success),
      _ActionTone.info =>
        isDark
            ? (const Color(0xFF222A44), AppColors.darkInfo)
            : (AppColors.infoBg, AppColors.info),
    };
    return PressableScale(
      scale: 0.985,
      onTap: onTap,
      pressedColor: isDark ? scheme.surfaceContainerHigh : AppColors.fill1,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          spacing: 12,
          children: <Widget>[
            // 稿子 .row .ri：36×36 圆角 12 图标块，1px 同色系描边
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: bg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isDark
                      ? scheme.outlineVariant
                      : fg.withValues(alpha: 0.22),
                ),
              ),
              child: Center(
                child: DesignIcon(action.icon, size: 18, color: fg),
              ),
            ),
            Expanded(
              child: Text(
                action.label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: isDark ? scheme.onSurface : AppColors.text1,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

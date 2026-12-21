import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/logging/app_log.dart';
import '../../sniffer/data/resource_size_probe.dart';
import '../../sniffer/data/sniffer_service.dart';
import 'browser_provider.dart';
import 'browser_tab.dart';

// 界面层（顶栏 / 首页）要枚举搜索引擎，但不必各自去 import 状态实现文件。
export 'browser_provider.dart' show SearchEngine;

/// 多页签的持有者，同时也是顶栏读状态的入口。
///
/// 两件事容易混，先分清：
///
/// - **页签**（[BrowserTab]）是逻辑单位，开多少个都行，只存 URL / 标题 / 嗅探结果；
/// - **存活页签**（[liveTabs]）才是真正持有原生 WebView 的那几个。
///
/// 原生 WebView 一个实例大约 50~100MB，开十个就是灾难，所以只留 [maxLive] 个。
/// 超出的按最后活跃时间淘汰，页签本身不删，切回去时用记下的地址重新加载
/// （滚动位置和播放进度会丢，这是省内存的代价）。
class TabManager extends ChangeNotifier {
  TabManager({
    this.maxLive = 4,
    this.maxTabs = 20,
    this.sizeProbe,
    this.minSizeBytes,
  }) {
    // 常驻起始页。它不是「用户开的窗口」，所以建在 _tabs 里但打上 pinned，
    // 关不掉、不占 WebView 槽位、也不参与导航替换。
    _create(id: homeTabId, activate: true, pinned: true);

    // `SNIFF_HOME_URL` 的语义是「启动直接进某个页面」，和起始页不冲突：
    // 起始页留着，另外开一个网页页签盖在它前面。
    final String? startup = AppConstants.startupUrl;
    if (startup != null && startup.isNotEmpty) {
      _create(url: startup, activate: true);
    }
  }

  /// 常驻起始页的页签 id。
  static const String homeTabId = 'home';

  /// 嗅探条目的异步大小探测。所有页签共用一个实例，并发闸门也是全局的 ——
  /// 每个页签各开 3 路会在多标签场景下把请求数放大到几十。
  final ResourceSizeProbe? sizeProbe;

  /// 小资源过滤阈值 getter。按请求现取，设置页改完立刻生效。
  final int Function()? minSizeBytes;

  /// 同时存活的 WebView 数量上限。
  final int maxLive;

  /// 逻辑页签数量上限，防止误触把内存和列表撑爆。
  final int maxTabs;

  final List<BrowserTab> _tabs = <BrowserTab>[];

  /// 持有 WebView 的页签，顺序即 `IndexedStack` 的顺序，必须稳定。
  final List<String> _live = <String>[];

  String _activeId = '';
  int _seq = 0;
  SearchEngine _searchEngine = SearchEngine.baidu;

  /// 阻止页面自己跳转（跨站的、非用户手势的顶层导航）。
  ///
  /// 视频站和资源站的 popunder 靠脚本把当前页顶成广告落地页，点一次按钮能连跳
  /// 好几个站。拦掉之后还有第二个好处：来源页不会被污染，嗅探结果的 Referer
  /// 才是对的（见 [SnifferService.setCurrentPage]）。
  ///
  /// 默认开启。站内跳转和用户点链接一律放行，所以正常浏览几乎无感；
  /// 真遇到需要脚本跳转的站点，顶栏盾牌一键关掉。
  bool _blockAutoRedirect = true;

  /// 有二级页面正要盖到浏览器上（打开点在 [Navigator.push] 之前置位）。
  ///
  /// BrowserPage 隐藏 WebView 靠 `ModalRoute.isCurrent`，但这个标记要等
  /// 转场动画第一帧的重建才生效——push 后的第一帧 WebView 还在树上，
  /// 就是用户看到的「闪现已打开页面」。打开点先置位，第一帧之前就停绘。
  bool _routeOverlayPending = false;
  bool get routeOverlayPending => _routeOverlayPending;
  set routeOverlayPending(bool value) {
    if (_routeOverlayPending == value) return;
    _routeOverlayPending = value;
    notifyListeners();
  }

  /// 当前活跃页签的加载进度。
  ///
  /// 每个 [BrowserController] 各自有一个 progress，这里只转发「现在这个」——
  /// 顶栏和进度条不关心后台页签在加载什么。
  final ValueNotifier<double> progress = ValueNotifier<double>(0);

  BrowserTab? _progressSource;

  List<BrowserTab> get tabs => List<BrowserTab>.unmodifiable(_tabs);

  /// 存活页签，给 `IndexedStack` 用。顺序稳定，不能按活跃时间重排，
  /// 否则切换时子节点的 key 会对调，WebView 全部重建。
  List<BrowserTab> get liveTabs {
    final List<BrowserTab> result = <BrowserTab>[];
    for (final String id in _live) {
      final BrowserTab? tab = _byId(id);
      if (tab != null) result.add(tab);
    }
    return result;
  }

  /// 当前页签。所有页签都被关掉的瞬间会落到列表首个，不会返回 null。
  /// 列表首个恒为起始页，所以这里永远拿得到东西。
  BrowserTab get activeTab => _byId(_activeId) ?? _tabs.first;

  /// 起始页页签。恒存在。
  BrowserTab get homeTab => _byId(homeTabId) ?? _tabs.first;

  /// 当前是否停在起始页。界面靠它决定盖不盖 [HomePage]。
  bool get isHomeActive => activeTab.pinned;

  String get activeId => activeTab.id;

  /// 网页页签数量，**不含**常驻起始页。
  /// 顶栏和切换器都用它，用户看到的数字才和他开出来的窗口数一致。
  int get tabCount => _tabs.where((BrowserTab t) => !t.pinned).length;
  SearchEngine get searchEngine => _searchEngine;
  bool get blockAutoRedirect => _blockAutoRedirect;

  /// 当前页签的嗅探结果。资源面板、FAB 角标、下载配对都读它。
  SnifferService get activeSniffer => activeTab.sniffer;

  String get currentUrl => activeTab.page.currentUrl;
  String get title => activeTab.page.title;
  bool get isLoading => activeTab.page.isLoading;
  bool get canGoBack => activeTab.page.canGoBack;
  bool get canGoForward => activeTab.page.canGoForward;

  /// 起始页或空白页。两者都不该有后退历史。
  bool get isHomePage => isHomeActive || activeTab.page.isHomePage;

  BrowserTab? _byId(String id) {
    for (final BrowserTab tab in _tabs) {
      if (tab.id == id) return tab;
    }
    return null;
  }

  /// 新建页签。返回 null 表示已达上限，调用方自行降级。
  BrowserTab? createTab({
    String? url,
    bool activate = true,
    bool background = false,
  }) {
    // 不带地址＝回起始页。起始页是常驻的那一个，别再复制一个空白页签出来，
    // 否则用户会看到两屏一模一样的内容，还分不清哪个关得掉。
    if (url == null || url.isEmpty) {
      activateTab(homeTabId);
      return homeTab;
    }
    // 起始页不占名额：它是浏览器的壳，不是用户开出来的窗口。
    final int webTabs = _tabs.where((BrowserTab t) => !t.pinned).length;
    if (webTabs >= maxTabs) {
      logWarn('Tabs', '页签数已达上限 $maxTabs，忽略新建');
      return null;
    }
    return _create(url: url, activate: activate, background: background);
  }

  /// 后台开一个页签，不切走当前页。页签开满时直接丢弃。
  ///
  /// 用来隔离「脚本发起的跨站跳转」：当前页原地不动，用户想看点提示切过去。
  /// 后台页签不进 `_live`，WebView 等激活时才创建，所以不占内存。
  BrowserTab? openInBackground(String url) {
    if (url.isEmpty) return null;
    final BrowserTab? tab = createTab(
      url: url,
      activate: false,
      background: true,
    );
    if (tab == null) {
      logWarn('Tabs', '页签已满，丢弃隔离页: $url');
      return null;
    }
    logInfo('Tabs', '隔离到后台页签: $url');
    return tab;
  }

  BrowserTab _create({
    String? url,
    bool activate = true,
    bool background = false,
    String? id,
    bool pinned = false,
  }) {
    final BrowserTab tab = BrowserTab(
      id: id ?? 'tab_${++_seq}',
      url: url ?? (pinned ? null : AppConstants.startupUrl),
      spawnedInBackground: background,
      pinned: pinned,
      sizeProbe: sizeProbe,
      minSizeBytes: minSizeBytes,
    );
    // 新页签首地址（搜索提交 / 新窗口打开 / 隔离跳转）走的是程序化加载，
    // 不放行会被导航守卫当成脚本跳转拦成白屏。
    if (url != null && !pinned) {
      tab.page.markTrustedNavigation();
    }
    _tabs.add(tab);
    if (activate || _activeId.isEmpty) {
      activateTab(tab.id);
    }
    return tab;
  }

  void activateTab(String id) {
    final BrowserTab? tab = _byId(id);
    if (tab == null) return;
    tab.lastActive = DateTime.now();
    // 已经在前台就只刷新活跃时间，不触发重建（否则点当前页签会白重建一次）。
    if (id == _activeId && _live.contains(id)) return;

    _activeId = id;
    _ensureLive(tab);
    _bindProgress(tab);
    notifyListeners();
  }

  /// 关闭页签。默认落到右边那个（或左边），系统返回关页签时落回前一个。
  void closeTab(String id, {bool preferPrevious = false}) {
    final BrowserTab? tab = _byId(id);
    if (tab == null) return;
    if (tab.pinned) {
      // 起始页是壳，关掉它就没有「空状态」可回了。
      logInfo('Tabs', '起始页不可关闭');
      return;
    }

    final bool wasActive = id == activeTab.id;
    final int index = _tabs.indexOf(tab);
    _tabs.removeAt(index);
    _live.remove(id);

    // 起始页永不删除，所以 _tabs 不会空；关光网页页签就落回起始页。
    if (wasActive) {
      final BrowserTab next = preferPrevious
          ? _tabs[index > 0 ? index - 1 : 0]
          : _tabs[index >= _tabs.length ? _tabs.length - 1 : index];
      activateTab(next.id);
    } else {
      notifyListeners();
    }
  }

  /// 关闭全部网页页签，落回起始页。常驻起始页不参与关闭。
  void closeAllTabs() {
    final List<BrowserTab> closable = _tabs
        .where((BrowserTab tab) => !tab.pinned)
        .toList();
    if (closable.isEmpty) return;
    for (final BrowserTab tab in closable) {
      _tabs.remove(tab);
      _live.remove(tab.id);
    }
    activateTab(homeTabId);
  }

  /// 地址栏 / 起始页输入框提交。
  ///
  /// 停在起始页时**新建一个页签**再去加载，而不是就地跳转 —— 否则起始页
  /// 会被这第一次导航吃掉，用户再也回不到那个「什么都不开」的状态。
  Future<void> navigate(String raw) async {
    if (isHomeActive) {
      final String url = BrowserController.normalize(raw, _searchEngine);
      if (url.isEmpty) return;
      createTab(url: url);
      return;
    }
    await activeTab.page.navigate(raw);
  }

  Future<void> reload() => activeTab.page.reload();

  Future<void> stopLoading() => activeTab.page.stopLoading();

  Future<void> goBack() => activeTab.page.goBack();

  Future<void> goForward() => activeTab.page.goForward();

  /// 系统返回手势。返回 true 表示已处理，不交给系统退出应用。
  ///
  /// - 当前是网页页签：先问网页有没有上一页，有就后退；
  /// - 退不动：关掉当前页签，回到它前面那个（前面没有就是起始页）；
  /// - 当前就是起始页：这里只拦住，双击退出由界面层处理（要弹提示）。
  Future<bool> handleBack() async {
    final BrowserTab tab = activeTab;
    if (tab.pinned) return true;

    if (await tab.page.goBackIfPossible()) return true;
    closeTab(tab.id, preferPrevious: true);
    return true;
  }

  /// 在新页签打开一个地址（`target=_blank` / `window.open` 转过来的）。
  Future<void> openInNewTab(String url) async {
    if (url.isEmpty) return;
    final BrowserTab? tab = createTab(url: url);
    if (tab == null) {
      // 页签开满了就降级在当前页打开，至少别让用户点了没反应。
      // 但当前是起始页时不能这么干 —— 那会把起始页就地变成网页。
      if (isHomeActive) {
        logWarn('Tabs', '页签已满，忽略新页签打开: $url');
        return;
      }
      await activeTab.page.navigate(url);
      return;
    }
    logInfo('Tabs', '新页签打开: $url');
  }

  void setSearchEngine(SearchEngine engine) {
    if (_searchEngine == engine) return;
    _searchEngine = engine;
    // 引擎是全局设置，但 normalizeInput 在各自的状态对象里，要一起同步。
    for (final BrowserTab tab in _tabs) {
      tab.page.setSearchEngine(engine);
    }
    notifyListeners();
  }

  void setBlockAutoRedirect(bool value) {
    if (_blockAutoRedirect == value) return;
    _blockAutoRedirect = value;
    logInfo('Tabs', value ? '已开启拦截自动跳转' : '已关闭拦截自动跳转');
    notifyListeners();
  }

  void attach(String tabId, InAppWebViewController web) {
    _byId(tabId)?.page.attach(web);
  }

  /// WebView 被销毁时解绑。休眠页签会先走一遍 [_sleep]，这里再调是安全的。
  void detachWeb(String tabId) {
    _byId(tabId)?.page.detach();
  }

  void handleLoadStart(String tabId, WebUri? url) {
    final BrowserTab? tab = _byId(tabId);
    if (tab == null) return;
    tab.page.handleLoadStart(url);
    if (tabId == activeTab.id) notifyListeners();
  }

  Future<void> handleLoadStop(String tabId, WebUri? url) async {
    final BrowserTab? tab = _byId(tabId);
    if (tab == null) return;
    await tab.page.handleLoadStop(url);
    if (tabId == activeTab.id) notifyListeners();
  }

  /// 记录页签的站点图标；变化时通知界面（页签切换器靠它刷新卡片图标）。
  void handleFavicon(String tabId, String url) {
    final BrowserTab? tab = _byId(tabId);
    if (tab == null || url.isEmpty || url == tab.page.faviconUrl) return;
    tab.page.setFavicon(url);
    notifyListeners();
  }

  /// SPA 路由变化（pushState）不触发 loadStart/Stop，顶栏的前进后退
  /// 可用态和地址栏要靠这里刷新。
  Future<void> handleVisitedHistory(String tabId, WebUri? url) async {
    final BrowserTab? tab = _byId(tabId);
    if (tab == null) return;
    await tab.page.handleVisitedHistory(url);
    if (tabId == activeTab.id) notifyListeners();
  }

  void handleProgress(String tabId, int value) {
    // 只更新该页签自己的 progress；转发到顶栏由 _bindProgress 负责。
    _byId(tabId)?.page.handleProgress(value);
  }

  /// 保证该页签有 WebView，超出上限时淘汰最久没被看过的那个。
  void _ensureLive(BrowserTab tab) {
    // 起始页是 Flutter 画的，底下连 WebView 都不需要建。
    if (tab.pinned) return;
    if (!_live.contains(tab.id)) _live.add(tab.id);
    while (_live.length > maxLive) {
      final List<String> others = _live
          .where((String id) => id != tab.id)
          .toList();
      if (others.isEmpty) break;
      others.sort((String a, String b) {
        final DateTime ta = _byId(a)?.lastActive ?? DateTime(0);
        final DateTime tb = _byId(b)?.lastActive ?? DateTime(0);
        return ta.compareTo(tb);
      });
      _sleep(others.first);
    }
  }

  void _sleep(String id) {
    final BrowserTab? tab = _byId(id);
    _live.remove(id);
    if (tab == null) return;
    // 记下现场：原生 WebView 马上被销毁，重新激活时用这个地址重建。
    final String url = tab.page.currentUrl;
    tab.pendingUrl = url.isEmpty ? null : url;
    tab.page.detach();
    logInfo('Tabs', '回收页签 ${tab.id} 的 WebView（${tab.displayTitle}）');
  }

  void _bindProgress(BrowserTab tab) {
    _progressSource?.page.progress.removeListener(_forwardProgress);
    _progressSource = tab;
    tab.page.progress.addListener(_forwardProgress);
    progress.value = tab.page.progress.value;
  }

  void _forwardProgress() {
    progress.value = _progressSource?.page.progress.value ?? 0;
  }

  @override
  void dispose() {
    _progressSource?.page.progress.removeListener(_forwardProgress);
    _progressSource = null;
    for (final BrowserTab tab in _tabs) {
      tab.page.dispose();
      tab.sniffer.dispose();
    }
    _tabs.clear();
    _live.clear();
    progress.dispose();
    super.dispose();
  }
}

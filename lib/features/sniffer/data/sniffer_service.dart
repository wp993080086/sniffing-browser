import 'dart:async';
import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/logging/app_log.dart';
import '../../../core/utils/hash_util.dart';
import '../domain/media_classifier.dart';
import '../domain/media_item.dart';
import '../domain/media_type.dart';
import 'resource_size_probe.dart';

/// 嗅探结果的持有者。
///
/// 两个回调的分工（这一点决定了整个嗅探层的结构）：
/// - `shouldInterceptRequest` 只用来**缓存请求头**，不用它做主嗅探。
///   它在请求路径上同步执行，做重活会直接拖慢页面加载。
/// - `onLoadResource` 用来**发现资源**，不阻塞渲染。
///
/// 缺了请求头，下载时几乎一定 403（尤其是 Referer 校验严格的图床和视频站）。
class SnifferService extends ChangeNotifier {
  SnifferService({this.sizeProbe, this.minSizeBytes});

  /// 异步探测条目大小。null / 阈值 getter 返回 0 表示不过滤，
  /// 走原来的「捕获即入列」路径（测试与未注入时都是这条）。
  final ResourceSizeProbe? sizeProbe;
  final int Function()? minSizeBytes;

  /// 正在探测中的 id。同一个 URL 在 HEAD 往返期间会被 CDP / WebView
  /// 重复报上来，用这个挡住重复请求和重复入列。
  final Set<String> _probing = <String>{};

  /// 页签被 clear / clearAll 时递增，让在途的探测结果失效 ——
  /// 否则切页后旧页面的资源会姗姗来迟，落到新页签的列表里。
  int _generation = 0;

  final LinkedHashMap<String, MediaItem> _items =
      LinkedHashMap<String, MediaItem>();

  /// URL -> 请求头。LRU 限制容量，长时间浏览不会无限膨胀。
  final LinkedHashMap<String, Map<String, String>> _headerCache =
      LinkedHashMap<String, Map<String, String>>();

  /// 当前页面地址，用于补 Referer 和展示来源。
  String? _currentPageUrl;

  /// 通知合并。CDP 下一个首页能推来几百个事件，逐个 notifyListeners
  /// 会让资源列表按事件频率重建，直接把主 isolate 拖满。
  Timer? _notifyTimer;

  /// 列表顺序：内部按「旧 → 新」追加，对外按「新 → 旧」返回。
  /// 这样新增是 O(1)；之前的写法每次插入都要复制整个列表（O(n)）。
  ///
  /// 疑似主清单的 HLS 稳定置顶：它含全部清晰度，是唯一「完整」的下载入口。
  /// 只在读出口重排，不动 [_items] 的插入顺序 —— 去重、计数、下载配对都
  /// 按 URL 匹配，不受展示顺序影响。组内仍是新→旧。
  List<MediaItem> get items {
    final List<MediaItem> newestFirst = _items.values
        .toList()
        .reversed
        .toList();
    final List<MediaItem> masters = newestFirst
        .where(
          (MediaItem item) =>
              item.type == MediaType.hls &&
              MediaClassifier.isLikelyMasterPlaylist(item.url),
        )
        .toList();
    final Set<String> masterIds = masters.map((MediaItem i) => i.id).toSet();
    return List<MediaItem>.unmodifiable(<MediaItem>[
      ...masters,
      ...newestFirst.where((MediaItem i) => !masterIds.contains(i.id)),
    ]);
  }

  String? get currentPageUrl => _currentPageUrl;

  int get count => _items.length;

  int countOf(MediaType type) =>
      _items.values.where((MediaItem item) => item.type == type).length;

  /// 记录当前页面地址。它同时是下载时的 Referer 兜底值，所以不能随便被覆盖。
  ///
  /// [trusted] 为 false 表示这次导航不是用户点的（广告弹窗、脚本强跳）。这类
  /// 页面不该成为后续资源的来源页：视频站的 popunder 会在播放时把当前页顶成
  /// 广告落地页，一旦记下来，之后抓到的 m3u8 都会带着广告站的 Referer 去下载，
  /// 服务端一校验就 403。
  void setCurrentPage(String? url, {bool trusted = true}) {
    if (!trusted) return;
    _currentPageUrl = url;
  }

  /// 记录请求头。只对“看起来像媒体”的 URL 缓存，避免把每个 JS/CSS 都存一遍。
  void cacheRequestHeaders(String url, Map<String, String> headers) {
    if (headers.isEmpty) return;
    if (MediaClassifier.isIgnorable(url)) return;
    if (MediaClassifier.classifyUrl(url) == MediaType.other) return;

    final String key = _normalize(url);

    // 已有的顺手更新，保持 LRU 顺序
    _headerCache.remove(key);
    _headerCache[key] = Map<String, String>.from(headers);

    while (_headerCache.length > AppConstants.maxHeaderCacheEntries) {
      _headerCache.remove(_headerCache.keys.first);
    }

    // 已经捕获过的资源，顺手把请求头补上。不 notify —— 列表展示不依赖请求头，
    // 为一个后台字段触发整列表重建不值得。
    final MediaItem? existing = _items[HashUtil.md5Short(key)];
    if (existing != null && existing.requestHeaders.isEmpty) {
      _items[existing.id] = existing.copyWith(
        requestHeaders: _headerCache[key],
      );
    }
  }

  Map<String, String> headersFor(String url) {
    return _headerCache[_normalize(url)] ?? const <String, String>{};
  }

  /// 发现一个资源。返回新加入的条目；被过滤或已存在则返回 null。
  MediaItem? capture({
    required String url,
    String? pageUrl,
    String? mimeType,
    Map<String, String>? headers,
  }) {
    // 壁纸站（netbian 等）的图片常被 WAF / 规则悄悄丢掉，只统计数量看不出
    // 断在哪一环。对图片逐条记判定结果，统一「图片诊断」前缀便于筛选；
    // 重名只在首次入列时记，避免 shouldIntercept + onLoadResource 双通道刷屏。
    final bool trace = MediaClassifier.classifyUrl(url) == MediaType.image;

    if (MediaClassifier.isIgnorable(url)) {
      if (trace) logDebug('Sniffer', '图片诊断 · 丢弃(忽略规则): $url');
      return null;
    }

    final MediaType type = MediaClassifier.classifyUrl(url, mimeType: mimeType);
    if (type == MediaType.other) {
      if (trace) {
        logDebug(
          'Sniffer',
          '图片诊断 · 丢弃(分类器判为其它, mime=$mimeType): $url',
        );
      }
      // 扩展名像媒体、服务器却回了网页 —— 多半是站点把 404 兜底成首页。
      // 这种地址下了也放不出来，所以不入列表，但留一条日志便于排查
      // （否则用户会问"页面上的视频怎么没抓到"）。
      if (mimeType != null &&
          mimeType.isNotEmpty &&
          MediaClassifier.hasMediaExtension(url) &&
          MediaClassifier.isTextualMime(mimeType)) {
        logWarn(
          'Sniffer',
          '跳过非媒体响应: $url —— 扩展名像媒体，但服务器返回 $mimeType'
              '（通常是 404 回退到首页）',
        );
      }
      return null;
    }

    final String key = _normalize(url);
    final String id = HashUtil.md5Short(key);

    if (headers != null && headers.isNotEmpty) {
      cacheRequestHeaders(url, headers);
    }

    final MediaItem? existing = _items[id];
    if (existing != null) {
      // 已有条目：只补空缺字段，不重复入列表。
      final Map<String, String> mergedHeaders = existing.requestHeaders.isEmpty
          ? headersFor(url)
          : existing.requestHeaders;
      if (existing.requestHeaders.isEmpty && mergedHeaders.isNotEmpty) {
        _items[id] = existing.copyWith(requestHeaders: mergedHeaders);
      }
      return null;
    }

    final MediaItem item = MediaItem(
      id: id,
      url: url,
      type: type,
      firstSeenAt: DateTime.now(),
      pageUrl: pageUrl ?? _currentPageUrl,
      fileName: MediaClassifier.guessFileName(url, type),
      mimeType: mimeType,
      requestHeaders: headersFor(url),
    );

    final int threshold = minSizeBytes?.call() ?? 0;
    if (sizeProbe != null &&
        threshold > 0 &&
        ResourceSizeProbe.isProbeable(type) &&
        _probing.add(id)) {
      // 先探测、后入列：小于阈值的结果永远不出现在列表里，
      // 用户看不到「先冒出来又消失」的闪烁。失败 / 无长度一律放行。
      if (trace) {
        logDebug('Sniffer', '图片诊断 · 待大小探测(阈值 $threshold): $url');
      }
      unawaited(_probeThenInsert(item, threshold, _generation));
      return null;
    }

    if (trace) logDebug('Sniffer', '图片诊断 · 入列: $url');
    _insert(item);
    return item;
  }

  Future<void> _probeThenInsert(
    MediaItem item,
    int threshold,
    int generation,
  ) async {
    int? size;
    try {
      size = await sizeProbe!.probe(item);
    } catch (e) {
      // 探测本身抛错（非网络失败，那些已转成 null）：绝不能因为辅助
      // 过滤让一条正常资源消失。按「拿不到大小」放行。
      logDebug('Sniffer', '大小探测异常，放行 ${item.url}: $e');
    } finally {
      _probing.remove(item.id);
    }
    if (generation != _generation) return;
    if (size != null && size < threshold) {
      AppLog.instance.bump('sniffer.filteredSmall');
      logInfo('Sniffer', '小资源已过滤 ${item.url}（$size B）');
      return;
    }
    _insert(item);
  }

  void _insert(MediaItem item) {
    // 在途探测结束后，同 URL 可能已经被别的路径入列（比如 MIME 后来才到）。
    if (_items.containsKey(item.id)) return;

    // 追加到末尾（`items` 会反转成最新在前），O(1)。
    _items[item.id] = item;

    // 超出上限时丢掉最旧的，也就是队首。
    while (_items.length > AppConstants.maxSniffedItems) {
      _items.remove(_items.keys.first);
    }

    AppLog.instance.bump('sniffer.captured');
    _notifySoon();
  }

  /// 合并通知：一次事件风暴只触发一次重建。
  void _notifySoon() {
    if (_notifyTimer != null) return;
    _notifyTimer = Timer(const Duration(milliseconds: 100), () {
      _notifyTimer = null;
      notifyListeners();
    });
  }

  @override
  void dispose() {
    _generation++;
    _probing.clear();
    _notifyTimer?.cancel();
    _notifyTimer = null;
    super.dispose();
  }

  void remove(String id) {
    if (_items.remove(id) != null) {
      _cancelPendingNotify();
      notifyListeners();
    }
  }

  /// 切换页面时清空。列表是按页面聚合的，不清会把上一个页面的资源带过来，
  /// 用户点下载时很容易下错东西。
  void clear() {
    _generation++;
    _probing.clear();
    if (_items.isEmpty) return;
    AppLog.instance.bump('sniffer.cleared', delta: _items.length);
    _items.clear();
    _cancelPendingNotify();
    notifyListeners();
  }

  void clearAll() {
    _generation++;
    _probing.clear();
    _items.clear();
    _headerCache.clear();
    _cancelPendingNotify();
    notifyListeners();
  }

  void _cancelPendingNotify() {
    _notifyTimer?.cancel();
    _notifyTimer = null;
  }

  /// 去掉 fragment；query 保留 —— 很多地址的签名参数在 query 里，去掉就 403 了。
  String _normalize(String url) {
    final Uri? uri = Uri.tryParse(url);
    if (uri == null) return url;
    return uri.replace(fragment: '').toString();
  }
}

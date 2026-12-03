import 'dart:async';
import 'dart:io';

import '../../../core/logging/app_log.dart';
import '../../../core/platform/browser_headers.dart';
import '../../../core/utils/serial_gate.dart';
import '../domain/media_item.dart';
import '../domain/media_type.dart';

/// 用 HEAD 请求补出嗅探条目的大小，供列表按阈值过滤。
///
/// 为什么单独一步：嗅探回调只拿得到 URL / 请求头，`Content-Length` 在响应里，
/// 而 `shouldInterceptRequest` 是请求前的回调，读不到。所以捕获之后异步补一次
/// HEAD，拿到就填进 [MediaItem.contentLength]，拿不到就放行（不过滤）。
///
/// 并发上限 3：一个视频页能捕获几百个资源，全并发出去会触发 CDN 限流，
/// 反而影响页面本身加载。用三条串行闸门轮转，等价于最多同时飞 3 个请求。
class ResourceSizeProbe {
  ResourceSizeProbe({
    this.maxConcurrent = 3,
    Future<int?> Function(MediaItem)? fetcher,
  }) : _fetcher = fetcher,
       _gates = <SerialGate>[
         for (int i = 0; i < maxConcurrent; i++) SerialGate(),
       ];

  /// 同时飞的请求数。超过这个数排队，不丢请求。
  final int maxConcurrent;

  /// 测试注入点：替换掉真实 HEAD，避免单测发网络请求。
  final Future<int?> Function(MediaItem)? _fetcher;

  static const Duration _timeout = Duration(seconds: 8);

  /// 与缩略图一致：这些头会和实际请求的语义冲突，不能照抄。
  static const Set<String> _blockedHeaders = <String>{
    'host',
    'content-length',
    'connection',
    'accept-encoding',
  };

  final List<SerialGate> _gates;
  int _nextGate = 0;

  /// 哪些类型需要探测。HLS / DASH 豁免：playlist 本身只有几 KB，
  /// 它的大小不代表视频大小，按它过滤会误杀。
  static bool isProbeable(MediaType type) =>
      type == MediaType.image ||
      type == MediaType.video ||
      type == MediaType.audio;

  /// 返回字节数；无 Content-Length / 非 2xx / 失败都返回 null（调用方放行）。
  Future<int?> probe(MediaItem item) {
    final Uri? uri = Uri.tryParse(item.url);
    if (uri == null || !uri.hasScheme) return Future<int?>.value(null);

    // 轮转取闸门：同一批请求均匀分布到 3 条队列，每条内部串行。
    final SerialGate gate = _gates[_nextGate % _gates.length];
    _nextGate++;
    return gate.run(() => _probeNow(uri, item));
  }

  Future<int?> _probeNow(Uri uri, MediaItem item) async {
    final Future<int?> Function(MediaItem)? fetcher = _fetcher;
    if (fetcher != null) return fetcher(item);

    final HttpClient client = HttpClient()
      ..connectionTimeout = _timeout
      ..autoUncompress = false;
    try {
      final HttpClientRequest request = await client
          .headUrl(uri)
          .timeout(_timeout);
      _headers(item).forEach((String key, String value) {
        try {
          request.headers.set(key, value);
        } catch (_) {
          // 少数头 HttpClient 不允许手工设置，跳过即可。
        }
      });

      final HttpClientResponse response = await request.close().timeout(
        _timeout,
      );
      if (response.statusCode < 200 || response.statusCode >= 300) {
        logDebug('SizeProbe', 'HEAD ${response.statusCode} ${item.url}');
        return null;
      }
      final int length = response.contentLength;
      if (length <= 0) {
        logDebug('SizeProbe', 'HEAD 无 Content-Length ${item.url}');
        return null;
      }
      return length;
    } catch (e, s) {
      logDebug('SizeProbe', 'HEAD 失败 ${item.url}: $e\n$s');
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// 带原站 Referer / Cookie 和浏览器该有的头，否则图床与视频站会 403。
  Map<String, String> _headers(MediaItem item) {
    final Map<String, String> result = <String, String>{};
    item.requestHeaders.forEach((String key, String value) {
      if (_blockedHeaders.contains(key.toLowerCase())) return;
      result[key] = value;
    });
    final bool hasReferer = result.keys.any(
      (String key) => key.toLowerCase() == 'referer',
    );
    if (!hasReferer && item.pageUrl != null) {
      result['Referer'] = item.pageUrl!;
    }
    return withBrowserHeaders(result, url: item.url);
  }
}

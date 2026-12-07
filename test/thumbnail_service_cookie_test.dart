import 'package:flutter_test/flutter_test.dart';
import 'package:sniffingbrowser/features/sniffer/data/thumbnail_service.dart';
import 'package:sniffingbrowser/features/sniffer/domain/media_item.dart';
import 'package:sniffingbrowser/features/sniffer/domain/media_type.dart';

MediaItem _item({Map<String, String> headers = const <String, String>{}}) =>
    MediaItem(
      id: 'a',
      url: 'https://img.example.com/a.jpg',
      type: MediaType.image,
      firstSeenAt: DateTime(2026, 1, 1),
      requestHeaders: headers,
    );

void main() {
  group('缩略图请求头合并 WebView Cookie', () {
    test('注入的 Cookie 写进请求头', () async {
      final Map<String, String> headers = await ThumbnailService.headersWithCookies(
        _item(),
        (String url) async => 'token=abc; sid=xyz',
      );

      expect(headers['Cookie'], 'token=abc; sid=xyz');
    });

    test('嗅探缓存里的同名 Cookie 优先于 WebView 的', () async {
      final Map<String, String> headers = await ThumbnailService.headersWithCookies(
        _item(headers: const <String, String>{'Cookie': 'token=page; only=1'}),
        (String url) async => 'token=jar; sid=xyz',
      );

      expect(headers['Cookie'], contains('token=page'));
      expect(headers['Cookie'], contains('only=1'));
      expect(headers['Cookie'], contains('sid=xyz'));
      expect(headers['Cookie'], isNot(contains('token=jar')));
    });

    test('取不到 Cookie 时按原样返回，不影响缩略图主流程', () async {
      final Map<String, String> headers = await ThumbnailService.headersWithCookies(
        _item(headers: const <String, String>{'Referer': 'https://example.com/'}),
        (String url) async => null,
      );

      expect(headers['Referer'], 'https://example.com/');
      expect(headers.containsKey('Cookie'), isFalse);
    });

    test('取 Cookie 抛错被吞掉，原请求头照常返回', () async {
      final Map<String, String> headers = await ThumbnailService.headersWithCookies(
        _item(),
        (String url) => throw StateError('cookie manager gone'),
      );

      expect(headers, isNotEmpty);
      expect(headers.containsKey('Cookie'), isFalse);
    });
  });
}

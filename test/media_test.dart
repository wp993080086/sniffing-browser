import 'package:flutter_test/flutter_test.dart';
import 'package:sniffingbrowser/features/downloader/data/hls/m3u8_models.dart';
import 'package:sniffingbrowser/features/downloader/data/hls/m3u8_parser.dart';
import 'package:sniffingbrowser/features/sniffer/data/sniffer_service.dart';
import 'package:sniffingbrowser/features/sniffer/domain/media_classifier.dart';
import 'package:sniffingbrowser/features/sniffer/domain/media_item.dart';
import 'package:sniffingbrowser/features/sniffer/domain/media_type.dart';
import 'package:sniffingbrowser/features/transcoder/domain/transcode_job.dart';

void main() {
  group('MediaClassifier', () {
    test('按扩展名识别类型', () {
      expect(
        MediaClassifier.classifyUrl('https://a.com/x.jpg'),
        MediaType.image,
      );
      expect(
        MediaClassifier.classifyUrl('https://a.com/x.mp3'),
        MediaType.audio,
      );
      expect(
        MediaClassifier.classifyUrl('https://a.com/x.m3u8'),
        MediaType.hls,
      );
      expect(
        MediaClassifier.classifyUrl('https://a.com/x.mpd'),
        MediaType.dash,
      );
      expect(
        MediaClassifier.classifyUrl('https://a.com/x.mp4'),
        MediaType.video,
      );
    });

    test('query 参数不干扰扩展名判断', () {
      expect(
        MediaClassifier.classifyUrl('https://a.com/x.m3u8?token=abc&t=1'),
        MediaType.hls,
      );
    });

    test('按文件名猜 HLS 主清单', () {
      // 常见主清单命名。
      for (final String url in <String>[
        'https://a.com/master.m3u8',
        'https://a.com/v/master.m3u8?token=abc',
        'https://a.com/main.m3u8',
        'https://a.com/index.m3u8',
        'https://a.com/playlist.m3u8',
        'https://a.com/vod/playlist.m3u8',
      ]) {
        expect(
          MediaClassifier.isLikelyMasterPlaylist(url),
          isTrue,
          reason: url,
        );
      }
      // 变体带分辨率 / 码率字样，或文件名不含主清单关键词。
      for (final String url in <String>[
        'https://a.com/1080p.m3u8',
        'https://a.com/index_1920x1080.m3u8',
        'https://a.com/master_4m.m3u8',
        'https://a.com/video.m3u8',
        'https://a.com/',
      ]) {
        expect(
          MediaClassifier.isLikelyMasterPlaylist(url),
          isFalse,
          reason: url,
        );
      }
    });

    test('blob 与统计域名被忽略', () {
      expect(MediaClassifier.isIgnorable('blob:https://a.com/123'), isTrue);
      expect(
        MediaClassifier.isIgnorable('https://www.google-analytics.com/collect'),
        isTrue,
      );
    });

    test('无扩展名且无 MIME 时归为 other', () {
      expect(
        MediaClassifier.classifyUrl('https://a.com/api/list'),
        MediaType.other,
      );
    });
  });

  group('SnifferService', () {
    test('新捕获的排在首位，重复 URL 不重复入列', () {
      final SnifferService sniffer = SnifferService();
      sniffer.capture(url: 'https://a.com/1.jpg');
      sniffer.capture(url: 'https://a.com/2.png');
      // 同一个地址再报一次（CDP 会为重定向、缓存命中重复推送）
      sniffer.capture(url: 'https://a.com/1.jpg');

      expect(sniffer.count, 2);
      expect(sniffer.items.first.url, 'https://a.com/2.png');
      expect(sniffer.items.last.url, 'https://a.com/1.jpg');

      sniffer.dispose();
    });

    test('非媒体地址不进入列表', () {
      final SnifferService sniffer = SnifferService();
      expect(sniffer.capture(url: 'https://a.com/app.js'), isNull);
      expect(sniffer.capture(url: 'https://a.com/style.css'), isNull);
      expect(
        sniffer.capture(url: 'https://www.google-analytics.com/collect'),
        isNull,
      );
      expect(sniffer.count, 0);

      sniffer.dispose();
    });

    test('清空后列表长度为 0', () {
      final SnifferService sniffer = SnifferService();
      sniffer.capture(url: 'https://a.com/1.jpg');
      expect(sniffer.count, 1);
      sniffer.clear();
      expect(sniffer.count, 0);

      sniffer.dispose();
    });

    test('疑似主清单的 HLS 稳定置顶，其余保持新→旧', () {
      final SnifferService sniffer = SnifferService();
      // 先入一条普通 HLS 变体和一张图片，最后才入 master。
      sniffer.capture(url: 'https://a.com/index_1080p.m3u8');
      sniffer.capture(url: 'https://a.com/1.jpg');
      sniffer.capture(url: 'https://a.com/master.m3u8');
      sniffer.capture(url: 'https://a.com/2.png');

      expect(sniffer.items.map((MediaItem i) => i.url).toList(), <String>[
        'https://a.com/master.m3u8',
        'https://a.com/2.png',
        'https://a.com/1.jpg',
        'https://a.com/index_1080p.m3u8',
      ]);

      sniffer.dispose();
    });
  });

  group('DASH 的 .m4s（B 站分片）', () {
    test('靠 MIME 区分音轨和视频轨', () {
      expect(
        MediaClassifier.classifyUrl(
          'https://xy1x2x3x4x5.mcdn.bilivideo.cn/42977332133-1-30016.m4s',
          mimeType: 'video/mp4',
        ),
        MediaType.video,
      );
      expect(
        MediaClassifier.classifyUrl(
          'https://xy1x2x3x4x5.mcdn.bilivideo.cn/42977332133-1-30280.m4s',
          mimeType: 'audio/mp4',
        ),
        MediaType.audio,
      );
    });

    test('拿不到 MIME 时按视频轨处理，不漏抓', () {
      expect(
        MediaClassifier.classifyUrl('https://cdn.a.com/xxx-1-30016.m4s'),
        MediaType.video,
      );
    });

    test('文件名换成真实容器扩展名', () {
      expect(
        MediaClassifier.guessFileName(
          'https://cdn.a.com/42977332133-1-30016.m4s',
          MediaType.video,
        ),
        '42977332133-1-30016.mp4',
      );
      expect(
        MediaClassifier.guessFileName(
          'https://cdn.a.com/42977332133-1-30280.m4s',
          MediaType.audio,
        ),
        '42977332133-1-30280.m4a',
      );
    });

    test('视频轨可流拷贝成 MP4，音轨可转 MP3', () {
      expect(
        TranscodeKind.tsToMp4.appliesTo(MediaType.video, '/x/a.m4s'),
        isTrue,
      );
      expect(
        TranscodeKind.audioToMp3.appliesTo(MediaType.audio, '/x/a.m4s'),
        isTrue,
      );
      // 纯视频轨不该出现「转 MP3」入口（里面根本没有音轨）
      expect(
        TranscodeKind.audioToMp3.appliesTo(MediaType.video, '/x/a.m4s'),
        isFalse,
      );
    });

    test('合并后的 mp4 可以抽 MP3，纯视频轨的 mp4 不行', () {
      // 合并产物：mergedAudio == true，是唯一确定带音轨的来源
      expect(
        TranscodeKind.audioToMp3.appliesTo(
          MediaType.video,
          '/x/a.mp4',
          hasAudio: true,
        ),
        isTrue,
      );
      // 配对失败 / 单轨下载：mergedAudio == false，点了必然报「没有音轨」
      expect(
        TranscodeKind.audioToMp3.appliesTo(
          MediaType.video,
          '/x/a.mp4',
          hasAudio: false,
        ),
        isFalse,
      );
      // 普通下载的 mp4 没探测过（null）：放行，绝大多数自带音轨
      expect(
        TranscodeKind.audioToMp3.appliesTo(
          MediaType.video,
          '/x/a.mp4',
          hasAudio: null,
        ),
        isTrue,
      );
      // 原始 .m4s 分片后缀分不出音视频轨，只有确认带音轨才给入口
      expect(
        TranscodeKind.audioToMp3.appliesTo(
          MediaType.video,
          '/x/a.m4s',
          hasAudio: null,
        ),
        isFalse,
      );
      // mp3 本身不该再出现「转为 MP3」
      expect(
        TranscodeKind.audioToMp3.appliesTo(
          MediaType.audio,
          '/x/a.mp3',
          hasAudio: true,
        ),
        isFalse,
      );
    });
  });

  group('M3u8Parser', () {
    const M3u8Parser parser = M3u8Parser();

    test('相对路径基于 playlist 地址解析', () {
      final M3u8Playlist playlist = parser.parse(
        '#EXTM3U\n#EXT-X-TARGETDURATION:10\n#EXTINF:10,\nseg1.ts\n'
        '#EXTINF:10,\nseg2.ts\n#EXT-X-ENDLIST',
        Uri.parse('https://cdn.a.com/hls/720p/index.m3u8'),
      );

      expect(playlist.segments.length, 2);
      expect(
        playlist.segments.first.uri.toString(),
        'https://cdn.a.com/hls/720p/seg1.ts',
      );
      expect(playlist.isFmp4, isFalse);
      expect(playlist.containerExtension, 'ts');
    });

    test('master playlist 选出最高分辨率', () {
      final M3u8Playlist master = parser.parse(
        '#EXTM3U\n'
        '#EXT-X-STREAM-INF:BANDWIDTH=800000,RESOLUTION=640x360\nlow/index.m3u8\n'
        '#EXT-X-STREAM-INF:BANDWIDTH=4000000,RESOLUTION=1920x1080\nhigh/index.m3u8\n',
        Uri.parse('https://cdn.a.com/master.m3u8'),
      );

      expect(master.isMaster, isTrue);
      final M3u8Variant best = parser.pickBestVariant(master);
      expect(best.resolution, '1920x1080');
      expect(best.uri.toString(), 'https://cdn.a.com/high/index.m3u8');
    });

    test('EXT-X-MAP 被识别为 fMP4 初始化段', () {
      final M3u8Playlist playlist = parser.parse(
        '#EXTM3U\n'
        '#EXT-X-MAP:URI="init.mp4"\n'
        '#EXTINF:4,\nseg1.m4s\n'
        '#EXT-X-ENDLIST',
        Uri.parse('https://cdn.a.com/v/index.m3u8'),
      );

      expect(playlist.isFmp4, isTrue);
      expect(playlist.initSegmentUrl, 'https://cdn.a.com/v/init.mp4');
      expect(playlist.containerExtension, 'mp4');
    });

    test('AES-128 的 KEY 作用于其后所有分片', () {
      final M3u8Playlist playlist = parser.parse(
        '#EXTM3U\n'
        '#EXT-X-KEY:METHOD=AES-128,URI="key.bin",IV=0x0123456789ABCDEF0123456789ABCDEF\n'
        '#EXTINF:4,\nseg1.ts\n'
        '#EXTINF:4,\nseg2.ts\n'
        '#EXT-X-ENDLIST',
        Uri.parse('https://cdn.a.com/v/index.m3u8'),
      );

      expect(playlist.segments.length, 2);
      for (final M3u8Segment segment in playlist.segments) {
        expect(segment.key, isNotNull);
        expect(segment.key!.isAes128, isTrue);
        expect(segment.key!.iv!.length, 16);
        expect(segment.key!.uri.toString(), 'https://cdn.a.com/v/key.bin');
      }
    });

    test('媒体序列号从 EXT-X-MEDIA-SEQUENCE 起算', () {
      final M3u8Playlist playlist = parser.parse(
        '#EXTM3U\n#EXT-X-MEDIA-SEQUENCE:100\n#EXTINF:4,\nseg1.ts\n#EXT-X-ENDLIST',
        Uri.parse('https://cdn.a.com/v/index.m3u8'),
      );
      expect(playlist.segments.first.sequence, 100);
    });
  });
}

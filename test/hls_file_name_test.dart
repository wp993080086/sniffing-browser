import 'package:flutter_test/flutter_test.dart';
import 'package:sniffingbrowser/features/downloader/data/download_queue.dart';
import 'package:sniffingbrowser/features/sniffer/domain/media_type.dart';

void main() {
  group('HLS 文件名带来源页标题', () {
    test('HLS 拼上标题，扩展名仍在最后', () {
      expect(
        DownloadQueue.fileNameWithPageTitle(
          'playlist.m3u8',
          MediaType.hls,
          '某某视频 - 某某网',
        ),
        'playlist_某某视频 - 某某网.m3u8',
      );
    });

    test('标题为空或全空白时不改动', () {
      expect(
        DownloadQueue.fileNameWithPageTitle('playlist.m3u8', MediaType.hls, ''),
        'playlist.m3u8',
      );
      expect(
        DownloadQueue.fileNameWithPageTitle(
          'playlist.m3u8',
          MediaType.hls,
          '   ',
        ),
        'playlist.m3u8',
      );
      expect(
        DownloadQueue.fileNameWithPageTitle(
          'playlist.m3u8',
          MediaType.hls,
          null,
        ),
        'playlist.m3u8',
      );
    });

    test('标题里的非法字符被清洗，不会产出坏路径', () {
      expect(
        DownloadQueue.fileNameWithPageTitle(
          'index.m3u8',
          MediaType.hls,
          'a/b:c*d?e"f',
        ),
        'index_a_b_c_d_e_f.m3u8',
      );
    });

    test('超长标题最多保留 20 个字符，但保留 m3u8 扩展名', () {
      final String result = DownloadQueue.fileNameWithPageTitle(
        'playlist.m3u8',
        MediaType.hls,
        '标' * 200,
      );
      expect(result, 'playlist_${'标' * 20}.m3u8');
    });

    test('截断按字符计数，emoji 不会被切成半个', () {
      final String result = DownloadQueue.fileNameWithPageTitle(
        'playlist.m3u8',
        MediaType.hls,
        '🎬' * 30,
      );
      expect(result, 'playlist_${'🎬' * 20}.m3u8');
    });

    test('普通视频 / 音频加标题前缀，最多取前 6 个字', () {
      expect(
        DownloadQueue.fileNameWithPageTitle(
          'clip.mp4',
          MediaType.video,
          '哔哩哔哩',
        ),
        '哔哩哔哩_clip.mp4',
      );
      expect(
        DownloadQueue.fileNameWithPageTitle(
          'clip.mp4',
          MediaType.video,
          '这是一个超过六个字的标题',
        ),
        '这是一个超过_clip.mp4',
      );
      expect(
        DownloadQueue.fileNameWithPageTitle(
          'song.mp3',
          MediaType.audio,
          '某某音乐',
        ),
        '某某音乐_song.mp3',
      );
      expect(
        DownloadQueue.fileNameWithPageTitle('clip.mp4', MediaType.video, ''),
        'clip.mp4',
      );
    });

    test('图片等一眼能认出的类型不加标题', () {
      for (final MediaType type in <MediaType>[
        MediaType.image,
        MediaType.other,
      ]) {
        expect(
          DownloadQueue.fileNameWithPageTitle('clip.mp4', type, '某某视频'),
          'clip.mp4',
        );
      }
    });

    test('DASH 清单同样带来源页标题，且标题不超过 20 个字符', () {
      expect(
        DownloadQueue.fileNameWithPageTitle(
          'manifest.mpd',
          MediaType.dash,
          '某某视频',
        ),
        'manifest_某某视频.mpd',
      );
      expect(
        DownloadQueue.fileNameWithPageTitle(
          'manifest.mpd',
          MediaType.dash,
          '这是一个超过二十个字符的网页标题并且后面还有很多很多字',
        ),
        'manifest_这是一个超过二十个字符的网页标题并且后面.mpd',
      );
    });
  });
}

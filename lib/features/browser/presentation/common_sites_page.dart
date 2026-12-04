import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../app/providers.dart';
import '../../../core/theme/app_bar.dart';
import '../../../core/theme/app_card.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/pressable.dart';
import 'design_icon.dart';

/// 常用网址清单。写死在代码里，不提供增删入口；要改直接改这里。
class _Site {
  const _Site(this.name, this.url);

  final String name;
  final String url;
}

class _Group {
  const _Group(this.title, this.iconName, this.sites);

  final String title;

  /// 相对 `assets/icons/` 的彩色分组图标路径，带 `.svg` 后缀。
  final String iconName;
  final List<_Site> sites;
}

const List<_Group> _groups = <_Group>[
  _Group('搜索', 'sites/anchor-search.svg', <_Site>[
    _Site('百度', 'https://www.baidu.com'),
    _Site('必应国际版', 'https://www.bing.com'),
    _Site('Google', 'https://www.google.com'),
    _Site('yandex', 'https://yandex.com'),
  ]),
  _Group('知识 & 学习', 'sites/anchor-knowledge.svg', <_Site>[
    _Site('知乎', 'https://www.zhihu.com'),
    _Site('中国大学 MOOC', 'https://www.icourse163.org'),
    _Site('维基百科（中文）', 'https://zh.wikipedia.org'),
    _Site('Coursera', 'https://www.coursera.org'),
    _Site('小红书', 'https://www.xiaohongshu.com'),
    _Site('懂车帝', 'https://www.dongchedi.com'),
    _Site('汽车之家', 'https://www.autohome.com.cn'),
    _Site('推特', 'https://x.com'),
    _Site('脸书', 'https://www.facebook.com'),
    _Site('Twitch', 'https://www.twitch.tv/'),
    _Site('Kickstarter', 'https://www.kickstarter.com/'),
    _Site('Tumblr', 'https://www.tumblr.com/'),
    _Site('z-lib.by', 'https://z-lib.by/'),
    _Site('Reddit', 'https://www.reddit.com/t/software_and_apps/'),
    _Site('iFixit', 'https://zh.ifixit.com/'),
  ]),
  _Group('资讯', 'sites/anchor-news.svg', <_Site>[
    _Site('央视新闻', 'https://news.cctv.com'),
    _Site('澎湃新闻', 'https://www.thepaper.cn'),
    _Site('今日头条', 'https://www.toutiao.com'),
    _Site('腾讯新闻', 'https://news.qq.com'),
    _Site('路透社', 'https://www.reuters.com'),
    _Site('BBC', 'https://www.bbc.com'),
  ]),
  _Group('邮箱', 'sites/anchor-mail.svg', <_Site>[
    _Site('QQ 邮箱', 'https://mail.qq.com'),
    _Site('163 邮箱', 'https://mail.163.com'),
    _Site('Gmail', 'https://mail.google.com'),
    _Site('Outlook', 'https://outlook.live.com'),
  ]),
  _Group('购物', 'sites/anchor-shopping.svg', <_Site>[
    _Site('淘宝', 'https://www.taobao.com'),
    _Site('京东', 'https://www.jd.com'),
    _Site('拼多多', 'https://www.pinduoduo.com'),
    _Site('天猫', 'https://www.tmall.com'),
    _Site('咸鱼', 'https://www.goofish.com'),
    _Site('1688', 'https://www.1688.com'),
    _Site('Amazon', 'https://www.amazon.com'),
  ]),
  _Group('开发工具 & 技术', 'sites/anchor-dev.svg', <_Site>[
    _Site('GitHub', 'https://github.com'),
    _Site('Gitee', 'https://gitee.com'),
    _Site('MDN 开发者文档', 'https://developer.mozilla.org'),
    _Site('npm', 'https://www.npmjs.com'),
    _Site('华为开发者论坛', 'https://developer.huawei.com'),
    _Site('掘金', 'https://juejin.cn'),
    _Site('csdn', 'https://www.csdn.net'),
    _Site('阿里云开发者社区', 'https://developer.aliyun.com'),
    _Site('专利检索', 'http://epub.cnipa.gov.cn/'),
    _Site('商标网上检索', 'https://sbj.cnipa.gov.cn/sbj/sbcx/'),
  ]),
  _Group('云盘 & 文档', 'sites/anchor-cloud.svg', <_Site>[
    _Site('百度网盘', 'https://pan.baidu.com'),
    _Site('腾讯文档', 'https://docs.qq.com'),
    _Site('语雀', 'https://www.yuque.com'),
    _Site('Google Drive', 'https://drive.google.com'),
    _Site('Notion', 'https://www.notion.so'),
  ]),
  _Group('视频音乐', 'sites/anchor-video.svg', <_Site>[
    _Site('网易云音乐', 'https://music.163.com'),
    _Site('腾讯视频', 'https://v.qq.com'),
    _Site('优酷', 'https://www.youku.com'),
    _Site('爱奇艺', 'https://www.iqiyi.com'),
    _Site('芒果视频', 'https://www.mgtv.com'),
    _Site('YouTube', 'https://www.youtube.com'),
    _Site('Spotify', 'https://www.spotify.com'),
    _Site('Pornhub', 'https://cn.pornhub.com/'),
    _Site('A站', 'https://www.acfun.cn'),
    _Site('B 站', 'https://www.bilibili.com'),
  ]),
];

/// 写死的常用网址列表。条目点击后关掉本页，在新页签打开网站。
class CommonSitesPage extends ConsumerStatefulWidget {
  const CommonSitesPage({super.key});

  @override
  ConsumerState<CommonSitesPage> createState() => _CommonSitesPageState();
}

class _CommonSitesPageState extends ConsumerState<CommonSitesPage> {
  // 一次性铺开所有分组，锚点靠这些 key 找到目标标题。
  final List<GlobalKey> _groupKeys = List<GlobalKey>.generate(
    _groups.length,
    (_) => GlobalKey(),
  );

  void _jumpToGroup(int index) {
    final BuildContext? target = _groupKeys[index].currentContext;
    if (target == null) return;
    Scrollable.ensureVisible(
      target,
      alignment: 0,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppAppBar(titleText: '常用网址'),
      body: Stack(
        children: <Widget>[
          // 右侧给锚点条留位，避免卡片文字被压住。
          SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 6, 44, 90),
            child: Column(
              spacing: 8,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (int i = 0; i < _groups.length; i++) ...<Widget>[
                  _GroupHeader(
                    key: _groupKeys[i],
                    title: _groups[i].title,
                    iconName: _groups[i].iconName,
                  ),
                  for (final _Site site in _groups[i].sites)
                    _SiteTile(site: site),
                ],
              ],
            ),
          ),
          Positioned(
            right: 2,
            top: 0,
            bottom: 0,
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  for (int i = 0; i < _groups.length; i++)
                    _GroupAnchor(
                      iconName: _groups[i].iconName,
                      onTap: () => _jumpToGroup(i),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 右侧通讯录式锚点：显示分组图标，点击滚到该组标题（第一行入口）。
class _GroupAnchor extends StatelessWidget {
  const _GroupAnchor({required this.iconName, required this.onTap});

  final String iconName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 36,
      height: 34,
      child: PressableScale(
        scale: 0.8,
        onTap: onTap,
        child: Center(
          child: SvgPicture.asset(
            'assets/icons/$iconName',
            width: 18,
            height: 18,
          ),
        ),
      ),
    );
  }
}

class _GroupHeader extends StatelessWidget {
  const _GroupHeader({super.key, required this.title, required this.iconName});

  final String title;
  final String iconName;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Row(
        spacing: 6,
        children: <Widget>[
          SvgPicture.asset('assets/icons/$iconName', width: 16, height: 16),
          Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Theme.of(context).brightness == Brightness.dark
                  ? scheme.primary
                  : AppColors.brand6,
            ),
          ),
        ],
      ),
    );
  }
}

/// 单行紧凑卡片：小地球图标 + 站名，不再显示网址。
class _SiteTile extends ConsumerWidget {
  const _SiteTile({required this.site});

  final _Site site;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color desc = isDark ? scheme.onSurfaceVariant : AppColors.text3;

    return PressableScale(
      scale: 0.98,
      onTap: () {
        Navigator.of(context).pop();
        ref.read(tabManagerProvider).createTab(url: site.url);
      },
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          spacing: 10,
          children: <Widget>[
            DesignIcon('common/globe', size: 16, color: desc),
            Expanded(
              child: Text(
                site.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: isDark ? scheme.onSurface : AppColors.text1,
                ),
              ),
            ),
            DesignIcon('common/chevron-right', size: 14, color: desc),
          ],
        ),
      ),
    );
  }
}

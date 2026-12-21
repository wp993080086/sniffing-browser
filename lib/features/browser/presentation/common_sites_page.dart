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
  const _Site(this.name, this.url, this.overseas);

  final String name;
  final String url;

  /// 境外站点，卡片上显示「海外」标签。
  final bool overseas;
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
    _Site('百度', 'https://www.baidu.com', false),
    _Site('必应国际版', 'https://www.bing.com', true),
    _Site('Google', 'https://www.google.com', true),
    _Site('Yandex', 'https://yandex.com', true),
  ]),
  _Group('资讯', 'sites/anchor-news.svg', <_Site>[
    _Site('央视新闻', 'https://news.cctv.com', false),
    _Site('澎湃新闻', 'https://www.thepaper.cn', false),
    _Site('今日头条', 'https://www.toutiao.com', false),
    _Site('腾讯新闻', 'https://news.qq.com', false),
    _Site('路透社', 'https://www.reuters.com', true),
    _Site('BBC', 'https://www.bbc.com', true),
    _Site('懂车帝', 'https://www.dongchedi.com', false),
    _Site('汽车之家', 'https://www.autohome.com.cn', false),
  ]),
  _Group('邮箱', 'sites/anchor-mail.svg', <_Site>[
    _Site('QQ 邮箱', 'https://mail.qq.com', false),
    _Site('163 邮箱', 'https://mail.163.com', false),
    _Site('Gmail - 邮箱', 'https://mail.google.com', true),
    _Site('Outlook - 邮箱', 'https://outlook.live.com', true),
  ]),
  _Group('购物', 'sites/anchor-shopping.svg', <_Site>[
    _Site('淘宝', 'https://www.taobao.com', false),
    _Site('京东', 'https://www.jd.com', false),
    _Site('拼多多', 'https://www.pinduoduo.com', false),
    _Site('天猫', 'https://www.tmall.com', false),
    _Site('咸鱼', 'https://www.goofish.com', false),
    _Site('1688', 'https://www.1688.com', false),
    _Site('Amazon - 亚马逊', 'https://www.amazon.com', true),
  ]),
  _Group('社区平台', 'sites/anchor-community.svg', <_Site>[
    _Site('知乎', 'https://www.zhihu.com', false),
    _Site('小红书', 'https://www.xiaohongshu.com', false),
    _Site('Twitter - 推特', 'https://x.com', true),
    _Site('FaceBook - 脸书', 'https://www.facebook.com', true),
    _Site('Twitch - 直播', 'https://www.twitch.tv/', true),
    _Site('Kickstarter - 众筹平台', 'https://www.kickstarter.com/', true),
    _Site('Tumblr - 海外微博', 'https://www.tumblr.com/', true),
    _Site('Reddit - 海外知乎', 'https://www.reddit.com/', true),
    _Site('CSDN 博客', 'https://mp.csdn.net/', false),
    _Site('头条号', 'https://mp.toutiao.com/', false),
    _Site('微信公众平台', 'https://mp.weixin.qq.com/', false),
    _Site('抖音', 'https://douyin.com/', false),
    _Site('贴吧', 'https://tieba.baidu.com/', false),
  ]),
  _Group('知识 & 学习', 'sites/anchor-knowledge.svg', <_Site>[
    _Site('中国大学 MOOC', 'https://www.icourse163.org', false),
    _Site('维基百科（中文）', 'https://zh.wikipedia.org', false),
    _Site('Coursera - 课程', 'https://www.coursera.org', true),
    _Site('z-lib.by - 电子书库', 'https://z-lib.by/', true),
    _Site('iFixit - 维修手册', 'https://zh.ifixit.com/', true),
    _Site('八零奇书网', 'https://80qishu.com/', false),
    _Site('SaltyLeo搜书', 'https://book.tstrs.me/', false),
    _Site('Kmoe漫画', 'https://kxo.moe/', false),
    _Site('雅书', 'https://yabook.org/', false),
  ]),
  _Group('开发 & 技术', 'sites/anchor-dev.svg', <_Site>[
    _Site('GitHub', 'https://github.com', true),
    _Site('Gitee', 'https://gitee.com', false),
    _Site('MDN 开发者文档', 'https://developer.mozilla.org', true),
    _Site('NPM', 'https://www.npmjs.com', true),
    _Site('华为开发者论坛', 'https://developer.huawei.com', false),
    _Site('掘金', 'https://juejin.cn', true),
    _Site('CSDN 官网', 'https://www.csdn.net', false),
    _Site('阿里云开发者社区', 'https://developer.aliyun.com', false),
    _Site('腾讯云', 'https://cloud.tencent.com/', false),
  ]),
  _Group('壁纸 & 摄影', 'sites/anchor-wallpaper.svg', <_Site>[
    _Site('极简壁纸 - 壁纸', 'https://bz.zzzmh.cn', false),
    _Site('ROSI - 私房写真', 'https://www.rosipic.com', false),
    _Site('彼岸桌面 - 壁纸', 'http://www.netbian.com', false),
    _Site('故宫壁纸 - 国风壁纸', 'https://www.dpm.org.cn/lights/royal.html', false),
    _Site('喵喵图库 - 壁纸', 'https://www.mmpic.com', false),
    _Site('360 壁纸官网 - 动态壁纸', 'https://bizhi.360.cn', false),
    _Site('图虫 - 摄影社区', 'https://tuchong.com', false),
    _Site('米拍 - 人像写真', 'https://www.mipai.com.cn', false),
    _Site('CNU视觉联盟 - 艺术人像', 'https://www.cnu.cc', false),
    _Site('LOFTER - 氛围写真', 'https://www.lofter.com', false),
    _Site('500px中国 - 专业摄影', 'https://500px.com.cn', false),
    _Site('Galleryee 光场 - 摄影作品集', 'https://galleryee.cn', false),
    _Site('蜂鸟网影像 - 摄影门户', 'https://image.fengniao.com', false),
    _Site('Pixabay - 免费素材图库', 'https://pixabay.com/zh/', true),
    _Site('Pexels - 免费商用摄影', 'https://www.pexels.com/zh-cn/', true),
    _Site('Unsplash - 氛围摄影图库', 'https://unsplash.com', true),
    _Site('Wallpaper - 动漫游戏壁纸', 'https://wall.alphacoders.com', true),
    _Site('Behance - 商业作品集', 'https://www.behance.net', true),
    _Site('1x.com - 艺术人像', 'https://1x.com/gallery', true),
    _Site('Pixieset - 人像婚纱', 'https://pixieset.com/example/', true),
    _Site('Flickr - 海外图片社区', 'https://www.flickr.com', true),
    _Site('GIPHY - GIF动图库', 'https://giphy.com/', true),
    _Site('花瓣网', 'https://huaban.com/', false),
    _Site('Galleryee - 摄影作品集', 'https://galleryee.cn/photographers', true),
  ]),
  _Group('影音娱乐', 'sites/anchor-video.svg', <_Site>[
    _Site('网易云音乐', 'https://music.163.com', false),
    _Site('腾讯视频', 'https://v.qq.com', false),
    _Site('优酷', 'https://www.youku.com', false),
    _Site('爱奇艺', 'https://www.iqiyi.com', false),
    _Site('芒果视频', 'https://www.mgtv.com', false),
    _Site('YouTube - 视频平台', 'https://www.youtube.com', true),
    _Site('Spotify - 音乐平台', 'https://www.spotify.com', true),
    _Site('Pornhub - P站', 'https://cn.pornhub.com/', true),
    _Site('TikTok - 抖音海外', 'https://www.tiktok.com/foryou', true),
    _Site('A站', 'https://www.acfun.cn', false),
    _Site('MissAV', 'https://missav.live', true),
    _Site('哔哩哔哩', 'https://www.bilibili.com', false),
    _Site('厂长资源', 'https://cz01.vip/', false),
    _Site('歌曲宝找歌', 'https://gequbao.com/', false),
    _Site('可可影视', 'https://kekys.com/', false),
    _Site('555电影', 'https://o8tv.com/', false),
    _Site('小蜜蜂影院', 'https://xmfyy.com/', false),
    _Site('下次一定 - 电影大全', 'https://iiice.cn/', false),
    _Site('懂片帝', 'https://dongpian.ai/', false),
  ]),
  _Group('云盘 & 文档', 'sites/anchor-cloud.svg', <_Site>[
    _Site('百度网盘', 'https://pan.baidu.com', false),
    _Site('阿里云盘', 'https://aliyundrive.com/', false),
    _Site('腾讯文档', 'https://docs.qq.com', false),
    _Site('Google Drive - 云盘', 'https://drive.google.com', true),
    _Site('Notion - 文档平台', 'https://www.notion.so', true),
  ]),
  _Group('杂物', 'sites/anchor-misc.svg', <_Site>[
    _Site('有趣网址之家', 'https://youquhome.com/', false),
    _Site('新趣集', 'https://xinquji.com/', false),
    _Site('Token 调用量排行', 'https://arktoken.net/', false),
    _Site('AI 能力分析', 'https://artificialanalysis.ai/', true),
    _Site('AI 评测竞技场', 'https://arena.ai/leaderboard', true),
    _Site('AI OpenRouter 排行', 'https://openrouter.ai/', true),
    _Site('公安部网站备案', 'https://beian.gov.cn/', false),
    _Site('Emoji大全', 'https://emojiall.com/', false),
    _Site('道路机动车辆产品公示', 'https://miit.gov.cn/', false),
    _Site('ITDOG - 在线工具集', 'https://itdog.cn/', false),
    _Site('网站地图', 'https://sitemap.zhetao.com/', false),
    _Site('中国专利公布', 'http://epub.cnipa.gov.cn/', false),
    _Site('商标查询', 'https://sbj.cnipa.gov.cn/sbj/sbcx/', false),
    _Site('IP 地址查询', 'https://ipaddress.com/', true),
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
                spacing: 6,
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
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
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
            if (site.overseas)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: isDark
                      ? scheme.surfaceContainerHighest
                      : AppColors.infoBg,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  '海外',
                  style: TextStyle(
                    fontSize: 10,
                    color: isDark ? AppColors.darkInfo : AppColors.info,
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

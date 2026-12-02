import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../sniffer/presentation/sniff_fab.dart';
import '../providers/browser_tab.dart';
import '../providers/tab_manager.dart';
import 'browser_header.dart';
import 'home_page.dart';
import 'webview_host.dart';

class BrowserPage extends ConsumerWidget {
  const BrowserPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final TabManager tabs = ref.watch(tabManagerProvider);
    final List<BrowserTab> live = tabs.liveTabs;
    final int index = live.indexWhere(
      (BrowserTab tab) => tab.id == tabs.activeId,
    );
    // 二级页（收藏 / 历史 / 视频 / 设置等）盖上来时 WebView 完全被遮住。
    // 平台视图在转场动画期间会从转场层底下闪出来一瞬（已开多页签时尤其
    // 明显），转场中先把页签栈挂起绘制，返回时恢复——state 不丢。
    //
    // isCurrent 要等转场第一帧才翻 false，push 后那一帧 WebView 还会被
    // 画出来（「首页按钮点击闪现已打开页面」）；打开点在 push 前置位的
    // routeOverlayPending 补上这个空窗。
    final bool routeIsCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    final bool webviewHidden =
        !routeIsCurrent || tabs.routeOverlayPending;

    // 系统返回手势原来直接退应用：WebView 明明还有历史，页面却被整个关掉。
    // 这里先问网页能不能后退，退不动才把控制权交还系统。
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? result) async {
        if (didPop) return;
        final bool handled = await ref.read(tabManagerProvider).handleBack();
        if (handled || !context.mounted) return;
        await SystemNavigator.pop();
      },
      child: Scaffold(
        // 顶栏自绘（两层），不用 AppBar：一层的 52px 放不下导航 + 输入 + 功能入口。
        body: GestureDetector(
          // 点顶栏空白、首页、面板都收键盘。网页区域是 platform view，
          // Flutter 收不到那里的点击，由页面脚本回报（见 webview_host）。
          behavior: HitTestBehavior.translucent,
          onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
          child: Column(
            children: <Widget>[
              BrowserHeader(
                onNavigate: (String value) =>
                    ref.read(tabManagerProvider).navigate(value),
              ),
              // 所有存活页签同时挂在树上，切换只是换显示的那个：
              // WebView 不重建，滚动位置、播放进度、表单内容都留着。
              //
              // 嗅探按钮也放在这一层：它只能盖住网页区域，拖不到顶栏上去。
              Expanded(
                child: Stack(
                  children: <Widget>[
                    // Positioned.fill 必须有：Offstage 隐藏时尺寸是 0
                    // （sizedByParent → constraints.smallest），它一旦成为
                    // Stack 唯一的非定位子级，整个 Stack 会塌成 0×0，
                    // Positioned.fill 的首页跟着被压扁，提示文字逐字竖排。
                    Positioned.fill(
                      child: Offstage(
                        offstage: webviewHidden,
                        child: IndexedStack(
                          index: index < 0 ? 0 : index,
                          children: <Widget>[
                            for (final BrowserTab tab in live)
                              WebViewHost(
                                key: ValueKey<String>(tab.id),
                                tab: tab,
                                // IndexedStack 只是不绘制：不告诉 WebView 自己已经
                                // 在后台，它照样渲染、照样播视频、照样跑轮播。
                                active: tab.id == tabs.activeId,
                              ),
                          ],
                        ),
                      ),
                    ),
                    // 起始页是常驻页签，不占 WebView 槽位，直接盖在整个栈上面。
                    if (tabs.isHomeActive)
                      const Positioned.fill(child: HomePage()),
                    const SniffFab(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

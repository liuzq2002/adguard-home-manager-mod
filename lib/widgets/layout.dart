import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:adguard_home_manager/l10n/app_localizations.dart';

import 'package:adguard_home_manager/widgets/system_ui_overlay_style.dart';
import 'package:adguard_home_manager/widgets/glass_nav_bar.dart';
import 'package:adguard_home_manager/providers/app_config_provider.dart';
import 'package:adguard_home_manager/config/app_screens.dart';
import 'package:adguard_home_manager/providers/servers_provider.dart';
import 'package:adguard_home_manager/widgets/wallpaper_background.dart';

class Layout extends StatefulWidget {
  const Layout({super.key});

  @override
  State<Layout> createState() => _LayoutState();
}

class _LayoutState extends State<Layout> {
  PageController? _pageController;
  int _index = 0;
  int _screenCount = 0;
  List<Widget> _pages = const [];

  @override
  void dispose() {
    _pageController?.dispose();
    super.dispose();
  }

  void _ensureController(int index) {
    if (_pageController == null) {
      _pageController = PageController(initialPage: index);
      _index = index;
      return;
    }
    if (_index != index) {
      _index = index;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final controller = _pageController;
        if (controller != null && controller.hasClients) {
          controller.animateToPage(
            index,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOutCubic,
          );
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final serversProvider = Provider.of<ServersProvider>(context);
    // 只订阅 selectedScreen，避免壁纸/图表等无关通知触发整页重建
    final selectedScreen = context.select<AppConfigProvider, int>(
      (provider) => provider.selectedScreen,
    );
    final appConfigProvider =
        Provider.of<AppConfigProvider>(context, listen: false);
    final l10n = AppLocalizations.of(context)!;

    final screens = serversProvider.selectedServer != null &&
            serversProvider.apiClient2 != null
        ? screensServerConnected
        : screensSelectServer;

    if (screens.length != _screenCount) {
      _screenCount = screens.length;
      _pageController?.dispose();
      _pageController = null;
      // 只在页数变化时重建页面列表，切页时复用同一批 widget，避免整棵子树重建
      _pages = [
        for (final screen in screens)
          // 访问过的页面保活：切回时零重建；没访问过的页面不占内存
          _KeepAlivePage(child: RepaintBoundary(child: screen.child)),
      ];
    }

    final currentIndex =
        selectedScreen < screens.length ? selectedScreen : 0;
    _ensureController(currentIndex);

    String translatedName(String key) {
      switch (key) {
        case 'home':
          return l10n.home;
        case 'settings':
          return l10n.settings;
        case 'logs':
          return l10n.logs;
        case 'filters':
          return l10n.filters;
        default:
          return '';
      }
    }

    // 悬浮底栏会盖住页面底部，这里统一给内容补一段底部内边距。
    final mediaQuery = MediaQuery.of(context);
    final bottomInset = mediaQuery.padding.bottom +
        GlassNavBar.height +
        GlassNavBar.margin * 2;

    // 所有玻璃层共享同一份背景快照，避免每个胶囊/按钮各抓一次屏
    return OverlayStyle(
      child: BackdropGroup(
        child: Scaffold(
          backgroundColor: wallpaperScaffoldColor(context),
        extendBody: true,
        body: MediaQuery(
          data: mediaQuery.copyWith(
            padding: mediaQuery.padding.copyWith(bottom: bottomInset),
          ),
          child: PageView(
            controller: _pageController,
            // 贴手的原生手感：clamping + 页面吸附
            physics: const PageScrollPhysics(
              parent: ClampingScrollPhysics(),
            ),
            allowImplicitScrolling: true,
            onPageChanged: (index) {
              _index = index;
              appConfigProvider.setSelectedScreen(index);
            },
            children: _pages,
          ),
        ),
        bottomNavigationBar: RepaintBoundary(
          child: GlassNavBar(
          items: [
            for (final entry in screens.asMap().entries)
              GlassNavItem(
                icon: entry.value.icon,
                label: translatedName(entry.value.name),
                selected: currentIndex == entry.key,
                onTap: () {
                  appConfigProvider.setSelectedScreen(entry.key);
                  _index = entry.key;
                  final controller = _pageController;
                  if (controller != null && controller.hasClients) {
                    controller.animateToPage(
                      entry.key,
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                    );
                  }
                },
              ),
          ],
          ),
        ),
        ),
      ),
    );
  }
}

/// 让 PageView 中的页面在被访问过后保留状态，避免来回切换时反复重建。
/// 只对访问过的页面生效，因此不会像全量常驻那样一次性吃满内存。
class _KeepAlivePage extends StatefulWidget {
  final Widget child;

  const _KeepAlivePage({required this.child});

  @override
  State<_KeepAlivePage> createState() => _KeepAlivePageState();
}

class _KeepAlivePageState extends State<_KeepAlivePage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}

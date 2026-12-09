import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:adguard_home_manager/l10n/app_localizations.dart';

import 'package:adguard_home_manager/widgets/system_ui_overlay_style.dart';
import 'package:adguard_home_manager/widgets/glass_nav_bar.dart';
import 'package:adguard_home_manager/providers/app_config_provider.dart';
import 'package:adguard_home_manager/config/app_screens.dart';
import 'package:adguard_home_manager/providers/servers_provider.dart';

class Layout extends StatefulWidget {
  const Layout({super.key});

  @override
  State<Layout> createState() => _LayoutState();
}

class _LayoutState extends State<Layout> {
  PageController? _pageController;
  int _index = 0;
  int _screenCount = 0;
  final ValueNotifier<bool> _scrolling = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _pageController?.dispose();
    _scrolling.dispose();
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
      final controller = _pageController!;
      if (controller.hasClients) {
        controller.animateToPage(
          index,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final serversProvider = Provider.of<ServersProvider>(context);
    final appConfigProvider = Provider.of<AppConfigProvider>(context);
    final l10n = AppLocalizations.of(context)!;

    final screens = serversProvider.selectedServer != null &&
            serversProvider.apiClient2 != null
        ? screensServerConnected
        : screensSelectServer;

    if (screens.length != _screenCount) {
      _screenCount = screens.length;
      _pageController?.dispose();
      _pageController = null;
    }

    final currentIndex = appConfigProvider.selectedScreen < screens.length
        ? appConfigProvider.selectedScreen
        : 0;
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

    return OverlayStyle(
      child: Scaffold(
        extendBody: true,
        body: MediaQuery(
          data: mediaQuery.copyWith(
            padding: mediaQuery.padding.copyWith(bottom: bottomInset),
          ),
          child: NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (notification is ScrollStartNotification) {
                _scrolling.value = true;
              } else if (notification is ScrollEndNotification) {
                _scrolling.value = false;
              }
              return false;
            },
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
            children: [
              for (final screen in screens)
                RepaintBoundary(child: screen.child),
            ],
          ),
          ),
        ),
        bottomNavigationBar: RepaintBoundary(
          child: ValueListenableBuilder<bool>(
            valueListenable: _scrolling,
            builder: (context, scrolling, _) => GlassNavBar(
          enableBlur: !scrolling,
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
                      duration: const Duration(milliseconds: 260),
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

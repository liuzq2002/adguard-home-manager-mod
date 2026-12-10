import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:adguard_home_manager/l10n/app_localizations.dart';

import 'package:adguard_home_manager/widgets/system_ui_overlay_style.dart';
import 'package:adguard_home_manager/widgets/glass_nav_bar.dart';
import 'package:adguard_home_manager/widgets/swipe_pager.dart';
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
  int _screenCount = 0;
  List<Widget> _pages = const [];

  @override
  Widget build(BuildContext context) {
    final serversProvider = Provider.of<ServersProvider>(context);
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
      // 页面列表只构建一次，切换时复用同一批 widget
      _pages = [
        for (final screen in screens) screen.child,
      ];
    }

    final currentIndex =
        selectedScreen < screens.length ? selectedScreen : 0;

    final mediaQuery = MediaQuery.of(context);
    final bottomInset = mediaQuery.padding.bottom +
        GlassNavBar.height +
        GlassNavBar.margin * 2;

    return OverlayStyle(
      child: BackdropGroup(
        child: Scaffold(
          backgroundColor: wallpaperScaffoldColor(context),
          extendBody: true,
          body: MediaQuery(
            data: mediaQuery.copyWith(
              padding: mediaQuery.padding.copyWith(bottom: bottomInset),
            ),
            child: SwipePager(
              children: _pages,
              index: currentIndex,
              onIndexChanged: (index) =>
                  appConfigProvider.setSelectedScreen(index),
            ),
          ),
          bottomNavigationBar: RepaintBoundary(
            child: GlassNavBar(
              items: [
                for (final entry in screens.asMap().entries)
                  GlassNavItem(
                    icon: entry.value.icon,
                    label: _label(entry.value.name, l10n),
                    selected: currentIndex == entry.key,
                    onTap: () =>
                        appConfigProvider.setSelectedScreen(entry.key),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

String _label(String name, AppLocalizations l10n) {
  switch (name) {
    case 'home':
      return l10n.home;
    case 'logs':
      return l10n.logs;
    case 'filters':
      return l10n.filters;
    case 'settings':
      return l10n.settings;
    default:
      return name;
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:adguard_home_manager/l10n/app_localizations.dart';

import 'package:adguard_home_manager/widgets/system_ui_overlay_style.dart';
import 'package:adguard_home_manager/widgets/glass_nav_bar.dart';
import 'package:adguard_home_manager/providers/app_config_provider.dart';
import 'package:adguard_home_manager/config/app_screens.dart';
import 'package:adguard_home_manager/providers/servers_provider.dart';

class Layout extends StatelessWidget {
  const Layout({super.key});

  @override
  Widget build(BuildContext context) {
    final serversProvider = Provider.of<ServersProvider>(context);
    final appConfigProvider = Provider.of<AppConfigProvider>(context);
    final l10n = AppLocalizations.of(context)!;

    final screens = serversProvider.selectedServer != null &&
            serversProvider.apiClient2 != null
        ? screensServerConnected
        : screensSelectServer;

    final currentIndex = appConfigProvider.selectedScreen < screens.length
        ? appConfigProvider.selectedScreen
        : 0;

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
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) {
              final offset = Tween<Offset>(
                begin: const Offset(0, 0.02),
                end: Offset.zero,
              ).animate(animation);
              return FadeTransition(
                opacity: animation,
                child: SlideTransition(position: offset, child: child),
              );
            },
            layoutBuilder: (current, previous) => Stack(
              fit: StackFit.expand,
              children: [...previous, if (current != null) current],
            ),
            child: KeyedSubtree(
              key: ValueKey<int>(currentIndex),
              child: screens[currentIndex].child,
            ),
          ),
        ),
        bottomNavigationBar: GlassNavBar(
          items: [
            for (final entry in screens.asMap().entries)
              GlassNavItem(
                icon: entry.value.icon,
                label: translatedName(entry.value.name),
                selected: currentIndex == entry.key,
                onTap: () => appConfigProvider.setSelectedScreen(entry.key),
              ),
          ],
        ),
      ),
    );
  }
}

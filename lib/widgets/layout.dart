import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:adguard_home_manager/l10n/app_localizations.dart';

import 'package:adguard_home_manager/widgets/system_ui_overlay_style.dart';
import 'package:adguard_home_manager/widgets/glass_nav_bar.dart';
import 'package:adguard_home_manager/providers/app_config_provider.dart';
import 'package:adguard_home_manager/config/app_screens.dart';
import 'package:adguard_home_manager/providers/servers_provider.dart';
import 'package:adguard_home_manager/providers/logs_provider.dart';
import 'package:adguard_home_manager/providers/filtering_provider.dart';
import 'package:adguard_home_manager/widgets/wallpaper_background.dart';
import 'package:adguard_home_manager/services/update_service.dart';
import 'package:adguard_home_manager/widgets/update_dialog.dart';

class Layout extends StatefulWidget {
  const Layout({super.key});

  @override
  State<Layout> createState() => _LayoutState();
}

class _LayoutState extends State<Layout> {
  PageController? _pageController;
  int _index = 0;
  int _screenCount = 0;

  @override
  void initState() {
    super.initState();
    _checkUpdateOnLaunch();
  }

  /// 启动 3 秒后检查更新，有新版本就自动弹出提示
  void _checkUpdateOnLaunch() {
    Future<void>.delayed(const Duration(seconds: 3), () async {
      if (!mounted) return;
      final service = UpdateService();
      if (!await service.isCheckEnabled()) return;
      final result = await service.checkForUpdate();
      final info = result.info;
      if (info == null || !mounted) return;
      final ignored = await service.ignoredVersion();
      if (info.latest == ignored || !mounted) return;
      availableUpdate.value = info;
      await showUpdateDialog(context, info);
    });
  }

  List<Widget> _pages = const [];

  bool _warmedUp = false;

  /// 首帧后延迟预热其它页签的数据：页面本身仍按需构建，
  /// 只把网络请求提前，首次切过去时数据已经在了。
  void _warmUpOtherTabs() {
    if (_warmedUp) return;
    _warmedUp = true;
    Future<void>.delayed(const Duration(milliseconds: 1200), () {
      if (!mounted) return;
      try {
        Provider.of<LogsProvider>(context, listen: false).fetchLogs();
        Provider.of<FilteringProvider>(
          context,
          listen: false,
        ).fetchFilters(showLoading: false);
      } catch (_) {
        // 未登录/无服务器时忽略
      }
    });
  }

  @override
  void dispose() {
    _pageController?.dispose();
    super.dispose();
  }

  void _ensureController(int index) {
    final controller = _pageController;
    if (controller == null) {
      _pageController = PageController(initialPage: index);
      _index = index;
      return;
    }
    if (_index == index) return;

    _index = index;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          controller != _pageController ||
          _index != index ||
          !controller.hasClients) {
        return;
      }
      controller.animateToPage(
        index,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    });
  }

  bool _onPageScrollEnd(ScrollEndNotification notification) {
    final metrics = notification.metrics;
    final controller = _pageController;
    if (notification.depth != 0 ||
        metrics is! PageMetrics ||
        metrics.outOfRange ||
        controller == null) {
      return false;
    }

    final position = metrics.page;
    if (position == null) return false;
    final page = position.round();
    if (page == _index || (position - page).abs() > 0.001) return false;

    final config = context.read<AppConfigProvider>();
    final requestedPage = config.selectedScreen;
    // Scroll notifications can be dispatched during layout.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          controller != _pageController ||
          !controller.hasClients ||
          controller.position.isScrollingNotifier.value ||
          controller.page?.round() != page ||
          config.selectedScreen != requestedPage) {
        return;
      }
      _index = page;
      config.setSelectedScreen(page);
    });
    WidgetsBinding.instance.ensureVisualUpdate();
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final serversProvider = Provider.of<ServersProvider>(context);
    final selectedScreen = context.select<AppConfigProvider, int>(
      (provider) => provider.selectedScreen,
    );
    final appConfigProvider = context.read<AppConfigProvider>();
    final l10n = AppLocalizations.of(context)!;

    final screens = serversProvider.selectedServer != null &&
            serversProvider.apiClient2 != null
        ? screensServerConnected
        : screensSelectServer;

    if (screens.length != _screenCount) {
      _screenCount = screens.length;
      _pageController?.dispose();
      _pageController = null;
      _pages = [
        for (final screen in screens) _KeepAlivePage(child: screen.child),
      ];
    }

    final currentIndex = selectedScreen < screens.length ? selectedScreen : 0;
    _ensureController(currentIndex);
    if (!_warmedUp) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _warmUpOtherTabs());
    }

    final mediaQuery = MediaQuery.of(context);
    final bottomInset =
        mediaQuery.padding.bottom + GlassNavBar.height + GlassNavBar.margin * 2;

    return OverlayStyle(
      child: BackdropGroup(
        child: Scaffold(
          backgroundColor: wallpaperScaffoldColor(context),
          extendBody: true,
          body: MediaQuery(
            data: mediaQuery.copyWith(
              padding: mediaQuery.padding.copyWith(bottom: bottomInset),
            ),
            child: NotificationListener<ScrollEndNotification>(
              onNotification: _onPageScrollEnd,
              child: PageView(
                key: ObjectKey(_pageController),
                controller: _pageController,
                physics: const BouncingScrollPhysics(),
                allowImplicitScrolling: true,
                children: _pages,
              ),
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
                    onTap: () => appConfigProvider.setSelectedScreen(entry.key),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 访问过的页面保活，切回时不重建。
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

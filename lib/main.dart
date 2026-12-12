import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:adguard_home_manager/l10n/app_localizations.dart';

import 'package:adguard_home_manager/widgets/layout.dart';
import 'package:adguard_home_manager/widgets/miuix_theme_scope.dart';
import 'package:adguard_home_manager/widgets/wallpaper_background.dart';

import 'package:adguard_home_manager/providers/logs_provider.dart';
import 'package:adguard_home_manager/providers/app_config_provider.dart';
import 'package:adguard_home_manager/providers/dns_provider.dart';
import 'package:adguard_home_manager/providers/filtering_provider.dart';
import 'package:adguard_home_manager/providers/status_provider.dart';
import 'package:adguard_home_manager/providers/servers_provider.dart';
import 'package:adguard_home_manager/constants/colors.dart';
import 'package:adguard_home_manager/config/globals.dart';
import 'package:adguard_home_manager/config/theme.dart';

import 'package:adguard_home_manager/services/module_config_service.dart';

class ManagerScrollBehavior extends MaterialScrollBehavior {
  const ManagerScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    final platformPhysics = super.getScrollPhysics(context);
    final widget = context.widget;
    if (widget is Scrollable && widget.axis == Axis.vertical) {
      return const BouncingScrollPhysics().applyTo(platformPhysics);
    }
    return platformPhysics;
  }

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  final sharedPreferences = await SharedPreferences.getInstance();

  final AppConfigProvider appConfigProvider =
      AppConfigProvider(sharedPreferencesInstance: sharedPreferences);
  final ServersProvider serversProvider = ServersProvider();
  final StatusProvider statusProvider = StatusProvider();
  final FilteringProvider filtersProvider = FilteringProvider();
  final DnsProvider dnsProvider = DnsProvider();
  final LogsProvider logsProvider = LogsProvider();
  final ModuleConfigService moduleConfigService = ModuleConfigService();

  appConfigProvider.saveFromSharedPreferences();
  unawaited(appConfigProvider.syncLanguageWithSystem());

  if (Platform.isAndroid) {
    final cachedAddr = appConfigProvider.moduleHttpAddress;
    if (cachedAddr.isNotEmpty) {
      await serversProvider.autoConnectModule(cachedAddr);
      unawaited(
        moduleConfigService.readHttpAddress().then((yamlAddress) async {
          if (yamlAddress != null &&
              yamlAddress.isNotEmpty &&
              yamlAddress != cachedAddr) {
            appConfigProvider.setModuleHttpAddress(yamlAddress);
            await serversProvider.autoConnectModule(yamlAddress);
            await statusProvider.getServerStatus(withLoadingIndicator: false);
          }
        }),
      );
    } else {
      final yamlAddress = await moduleConfigService.readHttpAddress();
      if (yamlAddress != null && yamlAddress.isNotEmpty) {
        appConfigProvider.setModuleHttpAddress(yamlAddress);
        await serversProvider.autoConnectModule(yamlAddress);
      } else {
        await serversProvider.autoConnectModule('127.0.0.1:3000');
      }
    }
  }

  runApp(MultiProvider(
    providers: [
      ChangeNotifierProvider(create: ((context) => serversProvider)),
      ChangeNotifierProvider(create: ((context) => appConfigProvider)),
      ChangeNotifierProxyProvider<ServersProvider, StatusProvider>(
        create: (context) => statusProvider,
        update: (context, servers, status) => status!..update(servers),
      ),
      ChangeNotifierProxyProvider2<ServersProvider, StatusProvider,
          FilteringProvider>(
        create: (context) => filtersProvider,
        update: (context, servers, status, filtering) =>
            filtering!..update(servers, status),
      ),
      ChangeNotifierProxyProvider<ServersProvider, LogsProvider>(
        create: (context) => logsProvider,
        update: (context, servers, logs) => logs!..update(servers),
      ),
      ChangeNotifierProxyProvider<ServersProvider, DnsProvider>(
        create: (context) => dnsProvider,
        update: (context, servers, dns) => dns!..update(servers),
      ),
    ],
    child: const Main(),
  ));
}

class Main extends StatelessWidget {
  const Main({super.key});

  @override
  Widget build(BuildContext context) {
    final (themeMode, wallpaperMode, locale) = context.select(
      (AppConfigProvider config) =>
          (config.selectedTheme, config.wallpaperMode, config.selectedLocale),
    );
    final brightness = switch (themeMode) {
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
      ThemeMode.system => MediaQuery.platformBrightnessOf(context),
    };
    final seedColor = colors[0];

    return MiuixThemeScope(
      lightSeed: seedColor,
      darkSeed: seedColor,
      brightness: brightness,
      builder: (context, lightColors, darkColors) {
        final lightTheme = miuixThemeData(lightColors, Brightness.light);
        final darkTheme = miuixThemeData(darkColors, Brightness.dark);
        return MaterialApp(
        title: 'AdGuard Home Manager',
        theme: wallpaperMode != 'none'
            ? lightTheme.copyWith(scaffoldBackgroundColor: Colors.transparent)
            : lightTheme,
        darkTheme: wallpaperMode != 'none'
            ? darkTheme.copyWith(scaffoldBackgroundColor: Colors.transparent)
            : darkTheme,
        themeMode: themeMode,
        locale: locale,
        debugShowCheckedModeBanner: false,
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          AppLocalizations.delegate,
        ],
        supportedLocales: const [
          Locale('en', ''),
          Locale('zh', ''),
        ],
        scaffoldMessengerKey: scaffoldMessengerKey,
        navigatorKey: globalNavigatorKey,
        scrollBehavior: const ManagerScrollBehavior(),
        builder: (context, child) => WallpaperBackground(
          child: child ?? const SizedBox.shrink(),
        ),
        home: const Layout(),
      );

      },
    );
  }
}

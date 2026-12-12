import 'package:adguard_home_manager/constants/enums.dart';
import 'package:adguard_home_manager/l10n/app_localizations.dart';
import 'package:adguard_home_manager/main.dart' show ManagerScrollBehavior;
import 'package:adguard_home_manager/providers/app_config_provider.dart';
import 'package:adguard_home_manager/providers/filtering_provider.dart';
import 'package:adguard_home_manager/providers/logs_provider.dart';
import 'package:adguard_home_manager/providers/servers_provider.dart';
import 'package:adguard_home_manager/providers/status_provider.dart';
import 'package:adguard_home_manager/screens/settings/settings.dart';
import 'package:adguard_home_manager/services/api_client.dart';
import 'package:adguard_home_manager/widgets/glass_nav_bar.dart';
import 'package:adguard_home_manager/widgets/layout.dart';
import 'package:adguard_home_manager/widgets/tab_content_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _OfflineApi extends ApiClientV2 {
  _OfflineApi({required super.server});

  static const _response = ApiResponse(successful: false);

  @override
  Future<ApiResponse> getServerStatus() async => _response;

  @override
  Future<ApiResponse> getFiltering() async => _response;

  String? lastReason;
  String? lastStatus;

  @override
  Future<ApiResponse> getLogs({
    int? count,
    int? offset,
    DateTime? olderThan,
    String? responseStatus,
    String? reason,
    String? search,
  }) async {
    lastReason = reason;
    lastStatus = responseStatus;
    return _response;
  }
}

Future<AppConfigProvider> _showLayout(
  WidgetTester tester, {
  int initialPage = 0,
  int initialFilterTab = 0,
}) async {
  SharedPreferences.setMockInitialValues({'update_check_enabled': false});
  final config = AppConfigProvider(
    sharedPreferencesInstance: await SharedPreferences.getInstance(),
  )
    ..setSelectedScreen(initialPage)
    ..setSelectedFiltersTab(initialFilterTab);
  final servers = ServersProvider();
  await servers.autoConnectModule('127.0.0.1:3000');
  servers.setApiClient2(_OfflineApi(server: servers.selectedServer!));
  final status = StatusProvider()..update(servers);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => config),
        ChangeNotifierProvider(create: (_) => servers),
        ChangeNotifierProvider(create: (_) => status),
        ChangeNotifierProvider(create: (_) => LogsProvider()..update(servers)),
        ChangeNotifierProvider(
          create: (_) => FilteringProvider()..update(servers, status),
        ),
      ],
      child: const MaterialApp(
        scrollBehavior: ManagerScrollBehavior(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Layout(),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return config;
}

PageController _mainPager(WidgetTester tester) =>
    tester.widgetList<PageView>(find.byType(PageView)).first.controller!;

Future<TestGesture> _pullEdge(WidgetTester tester, double distance) async {
  final gesture = await tester.startGesture(const Offset(400, 300));
  await gesture.moveBy(Offset(distance.sign * 30, 0));
  await gesture.moveBy(Offset(distance, 0));
  await tester.pump(const Duration(milliseconds: 100));
  return gesture;
}

void main() {
  test('SNI requests use reason instead of response_status', () async {
    final servers = ServersProvider();
    await servers.autoConnectModule('127.0.0.1:3000');
    final api = _OfflineApi(server: servers.selectedServer!);
    servers.setApiClient2(api);
    final logs = LogsProvider()..update(servers);
    await logs.fetchLogs(responseStatus: 'sni_blocked');
    expect((api.lastReason, api.lastStatus), ('FilteredSNI', null));
    await logs.fetchLogs(responseStatus: 'sni_processed');
    expect((api.lastReason, api.lastStatus), ('NotFilteredSNI', null));
    await logs.fetchLogs(responseStatus: 'blocked');
    expect((api.lastReason, api.lastStatus), (null, 'blocked'));
  });

  testWidgets('the glass drop follows the pointer before selecting on release',
      (tester) async {
    final config = await _showLayout(tester);
    final bar = find.byType(GlassNavBar);
    final items = tester.widget<GlassNavBar>(bar).items;
    Offset tabCenter(int index) => tester.getCenter(find.descendant(
          of: bar,
          matching: find.text(items[index].label),
        ));

    final start = tabCenter(0);
    final target = tabCenter(2);
    final finger = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 150));
    await finger.moveBy(const Offset(40, 0));
    await finger.moveTo(target);
    await tester.pump();
    final lighting = find.byKey(const ValueKey('glass-drop-light'));
    final dynamic painter = tester.widget<CustomPaint>(lighting).painter;
    final drop = painter.drop as Rect;
    expect(
        tester.getTopLeft(lighting).dx + drop.center.dx, closeTo(target.dx, 1));
    expect(config.selectedScreen, 0);
    await finger.up();
    await tester.pumpAndSettle();
    expect(config.selectedScreen, 2);
    expect(_mainPager(tester).page, 2);
    await tester.pump(const Duration(seconds: 3));
  });

  for (final earlyRelease in [false, true]) {
    testWidgets(
        'remote tab drag crosses the bar without jumping, early release: $earlyRelease',
        (tester) async {
      final config = await _showLayout(tester, initialPage: 3);
      final bar = find.byType(GlassNavBar);
      final items = tester.widget<GlassNavBar>(bar).items;
      Offset center(int i) => tester.getCenter(
          find.descendant(of: bar, matching: find.text(items[i].label)));
      final light = find.byKey(const ValueKey('glass-drop-light'));
      double dropX() {
        final dynamic painter = tester.widget<CustomPaint>(light).painter;
        return tester.getTopLeft(light).dx + (painter.drop as Rect).center.dx;
      }

      final finger = await tester.startGesture(center(0));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 600));
      final right = dropX();
      expect(right, greaterThan(center(2).dx));
      await finger.moveBy(const Offset(36, 0));
      await tester.pump();
      expect(dropX(), closeTo(right, 1));
      await finger.moveTo(center(1));
      await tester.pump(const Duration(milliseconds: 64));
      expect(dropX(), inExclusiveRange(center(1).dx, right));
      if (!earlyRelease) {
        await tester.pump(const Duration(milliseconds: 220));
        expect(dropX(), closeTo(center(1).dx, 1));
        await finger.moveTo(center(2));
        await tester.pump();
        expect(dropX(), closeTo(center(2).dx, 1));
      }
      expect(config.selectedScreen, 3);
      await finger.up();
      await tester.pumpAndSettle();
      expect(config.selectedScreen, earlyRelease ? 1 : 2);
      await tester.pump(const Duration(seconds: 3));
    });
  }

  for (final hz in [60, 120]) {
    testWidgets('drop stretches during continuous drag and rebounds at $hz Hz',
        (tester) async {
      await _showLayout(tester);
      final bar = find.byType(GlassNavBar);
      final items = tester.widget<GlassNavBar>(bar).items;
      Offset center(int index) => tester.getCenter(
          find.descendant(of: bar, matching: find.text(items[index].label)));
      final light = find.byKey(const ValueKey('glass-drop-light'));
      Rect drop() {
        final dynamic painter = tester.widget<CustomPaint>(light).painter;
        return painter.drop as Rect;
      }

      final finger = await tester.startGesture(center(0));
      await tester.pumpAndSettle();
      final resting = drop().width;
      await finger.moveTo(center(1));
      await tester.pump();
      final frame = Duration(microseconds: (1e6 / hz).round());
      final frames = hz ~/ 6;
      for (var i = 1; i <= frames; i++) {
        final point = Offset.lerp(center(1), center(2), i / frames)!;
        await finger.moveTo(point);
        await tester.pump(frame);
        expect(tester.getTopLeft(light).dx + drop().center.dx,
            closeTo(point.dx, 1));
      }
      expect(drop().width, greaterThan(resting * 1.07));
      for (var i = 0; i < hz ~/ 10; i++) {
        await tester.pump(frame);
      }
      expect(drop().width, lessThan(resting));
      await tester.pumpAndSettle();
      expect(drop().width, closeTo(resting, 0.1));
      await finger.up();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 3));
    });
  }

  testWidgets('settings rebounds at the top and bottom without changing pages',
      (tester) async {
    final config = await _showLayout(tester, initialPage: 3);
    final settingsScrollable = find
        .descendant(
          of: find.byType(Settings),
          matching: find.byWidgetPredicate(
            (widget) => widget is Scrollable && widget.axis == Axis.vertical,
          ),
        )
        .first;
    final position = tester.state<ScrollableState>(settingsScrollable).position;

    final topPull = await tester.startGesture(const Offset(400, 300));
    await topPull.moveBy(const Offset(0, 40));
    await topPull.moveBy(const Offset(0, 60));
    await tester.pump();
    expect(position.pixels, lessThan(position.minScrollExtent));
    await topPull.up();
    await tester.pumpAndSettle();
    expect(position.pixels, position.minScrollExtent);

    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    final bottomPull = await tester.startGesture(const Offset(400, 300));
    await bottomPull.moveBy(const Offset(0, -40));
    await bottomPull.moveBy(const Offset(0, -60));
    await tester.pump();
    expect(position.pixels, greaterThan(position.maxScrollExtent));
    await bottomPull.up();
    await tester.pumpAndSettle();
    expect(position.pixels, position.maxScrollExtent);
    expect(config.selectedScreen, 3);
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('an empty filter list bounces and still supports pull to refresh',
      (tester) async {
    var refreshes = 0;
    await tester.pumpWidget(MaterialApp(
      scrollBehavior: const ManagerScrollBehavior(),
      home: Scaffold(
        body: CustomTabContentList(
          loadStatus: LoadStatus.loaded,
          itemsCount: 0,
          noData: const Center(child: Text('No rules')),
          loadingGenerator: () => const SizedBox.shrink(),
          errorGenerator: () => const SizedBox.shrink(),
          contentWidget: (_) => const SizedBox.shrink(),
          onRefresh: () async {
            refreshes++;
          },
        ),
      ),
    ));
    final position =
        tester.state<ScrollableState>(find.byType(Scrollable)).position;
    expect(position.maxScrollExtent, 0);

    final shortPull = await tester.startGesture(const Offset(400, 200));
    await shortPull.moveBy(const Offset(0, 30));
    await shortPull.moveBy(const Offset(0, 25));
    await tester.pump();
    expect(position.pixels, lessThan(0));
    await shortPull.up();
    await tester.pumpAndSettle();
    expect(position.pixels, 0);
    expect(refreshes, 0);

    await tester.dragFrom(const Offset(400, 150), const Offset(0, 420));
    await tester.pumpAndSettle();
    expect(position.pixels, 0);
    expect(refreshes, 1);
  });

  testWidgets(
    'main pager rebounds at both ends and settles on a selected page',
    (tester) async {
      final config = await _showLayout(tester);
      final pager = _mainPager(tester);
      final selections = <int>[];
      config.addListener(() => selections.add(config.selectedScreen));

      final firstEdge = await _pullEdge(tester, 80);
      expect(pager.position.pixels, lessThan(pager.position.minScrollExtent));
      await firstEdge.up();
      await tester.pumpAndSettle();
      expect(pager.page, 0);
      expect(config.selectedScreen, 0);

      await tester.dragFrom(const Offset(650, 300), const Offset(-520, 0));
      await tester.pumpAndSettle();
      expect(pager.page, 1);
      expect(config.selectedScreen, 1);

      final bottomBar = tester.widget<GlassNavBar>(find.byType(GlassNavBar));
      await tester.tap(
        find.descendant(
          of: find.byType(GlassNavBar),
          matching: find.text(bottomBar.items.last.label),
        ),
      );
      await tester.pumpAndSettle();
      expect(pager.page, 3);
      expect(config.selectedScreen, 3);

      final lastEdge = await _pullEdge(tester, -80);
      expect(
        pager.position.pixels,
        greaterThan(pager.position.maxScrollExtent),
      );
      await lastEdge.up();
      await tester.pumpAndSettle();
      expect(pager.page, 3);
      expect(config.selectedScreen, 3);
      expect(selections, [1, 3]);
      await tester.pump(const Duration(seconds: 3));
    },
  );

  testWidgets('filter tabs bounce on short pulls and hand off longer pulls', (
    tester,
  ) async {
    final config = await _showLayout(
      tester,
      initialPage: 2,
      initialFilterTab: 2,
    );
    final innerPager = tester
        .widget<PageView>(
          find.descendant(
            of: find.byType(TabBarView),
            matching: find.byType(PageView),
          ),
        )
        .controller!;

    final shortPull = await _pullEdge(tester, -12);
    expect(innerPager.position.outOfRange, isTrue);
    await shortPull.up();
    await tester.pumpAndSettle();
    expect(innerPager.page, 2);
    expect(config.selectedScreen, 2);

    final longPull = await _pullEdge(tester, -90);
    expect(innerPager.position.outOfRange, isTrue);
    expect(config.selectedScreen, 2);
    await longPull.up();
    await tester.pumpAndSettle();
    expect(config.selectedScreen, 3);
    expect(_mainPager(tester).page, 3);
    await tester.pump(const Duration(seconds: 3));
  });
}

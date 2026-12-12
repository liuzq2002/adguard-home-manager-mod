import 'package:adguard_home_manager/constants/enums.dart';
import 'package:adguard_home_manager/l10n/app_localizations.dart';
import 'package:adguard_home_manager/models/filtering.dart';
import 'package:adguard_home_manager/providers/app_config_provider.dart';
import 'package:adguard_home_manager/providers/filtering_provider.dart';
import 'package:adguard_home_manager/screens/filters/custom_rules_list.dart';
import 'package:adguard_home_manager/screens/filters/filters_list.dart';
import 'package:adguard_home_manager/widgets/glass_fab.dart';
import 'package:adguard_home_manager/widgets/glass_nav_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final type in ['blacklist', 'whitelist', 'custom']) {
    testWidgets('$type buttons leave the viewport and return on reverse scroll',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      final config = AppConfigProvider(
          sharedPreferencesInstance: await SharedPreferences.getInstance());
      final inset = GlassNavBar.height +
          2 * GlassNavBar.margin +
          (type == 'blacklist' ? 0 : 32);
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => config),
          ChangeNotifierProvider(create: (_) => FilteringProvider()),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
              body: MediaQuery(
            data: MediaQueryData(
                padding: EdgeInsets.only(bottom: inset),
                size: const Size(800, 600)),
            child: type == 'custom'
                ? CustomRulesList(
                    loadStatus: LoadStatus.loaded,
                    data: List.generate(60, (i) => 'rule$i.test'),
                    onRemoveCustomRule: (_) {})
                : FiltersList(
                    loadStatus: LoadStatus.loaded,
                    type: type,
                    data: List.generate(
                        60,
                        (i) => Filter(
                            id: i,
                            url: 'https://example.org/$i',
                            name: 'List $i',
                            lastUpdated: null,
                            rulesCount: 5,
                            enabled: true)),
                    onOpenDetailsScreen: (_, __) {}),
          )),
        ),
      ));
      await tester.pumpAndSettle();
      final buttons = find.byType(GlassFab);
      expect(buttons, findsNWidgets(type == 'custom' ? 3 : 1));
      final bottom = tester.getBottomLeft(find.byType(Scaffold)).dy;
      final shown = tester.getBottomLeft(buttons.last).dy;
      expect(shown, closeTo(bottom - inset - 20, 0.1));
      await tester.dragFrom(const Offset(300, 400), const Offset(0, -250));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(buttons.first).dy, greaterThanOrEqualTo(bottom));
      config.setShowingSnackbar(true);
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(buttons.first).dy, greaterThanOrEqualTo(bottom));
      await tester.dragFrom(const Offset(300, 150), const Offset(0, 90));
      await tester.pumpAndSettle();
      expect(tester.getBottomLeft(buttons.last).dy, closeTo(shown - 70, 0.1));
      config.setShowingSnackbar(false);
      await tester.pumpAndSettle();
      expect(tester.getBottomLeft(buttons.last).dy, closeTo(shown, 0.1));
    });
  }
}

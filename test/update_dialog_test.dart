import 'package:adguard_home_manager/services/update_service.dart';
import 'package:adguard_home_manager/widgets/update_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('compare stable tags against beta and build suffixes', () {
    const beta = '2.24.5-beta1+189';
    expect(UpdateService.isNewerRelease('2.24.4', beta), isFalse);
    expect(UpdateService.isNewerRelease('2.24.5', beta), isTrue);
    expect(UpdateService.isNewerRelease('2.24.6', beta), isTrue);
    expect(UpdateService.isNewerRelease('2.24.5', '2.24.5+190'), isFalse);
    expect(UpdateService.isNewerRelease('2.24.6-rc.1', beta), isFalse);
  });

  test('release notes match the requested tag', () {
    const raw =
        '## 简介\r\n说明\r\n## 正式版 v2.24.6\r\n其他\r\n## 正式版 v2.24.5\r\n### 修复\r\n- **显示**\r\n## 预发布 v2.24.4-rc.1\r\n旧版';
    expect(releaseNotes(raw, '2.24.5'), '修复\n• 显示');
    expect(releaseNotes(raw, '2.24.7'), isEmpty);
  });

  for (final size in [
    const Size(320, 560),
    const Size(640, 320),
    const Size(360, 780)
  ]) {
    testWidgets('Chinese update dialogs at $size', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(MaterialApp(
        locale: const Locale('zh'),
        supportedLocales: const [Locale('zh')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (ctx, child) => MediaQuery(
            data: MediaQuery.of(ctx).copyWith(
                textScaler: TextScaler.linear(size.width == 320 ? 1.6 : 1)),
            child: child!),
        home: const Scaffold(body: Text('settings')),
      ));
      await tester.pumpAndSettle();
      final ctx = tester.element(find.text('settings'));
      for (final failed in [false, true]) {
        showUpdateStatus(ctx, failed: failed);
        await tester.pumpAndSettle();
        expect(find.text('当前版本 v$kAppVersion'), findsOneWidget);
        expect(find.text(failed ? '检查失败，请检查网络后重试。' : '暂无可用更新'), findsOneWidget);
        expect(find.byType(Dialog), findsOneWidget);
        await tester.ensureVisible(find.byType(TextButton));
        await tester.tap(find.byType(TextButton));
        await tester.pumpAndSettle();
      }
      showUpdateDialog(
          ctx,
          UpdateInfo(
              latest: '2.24.5',
              current: '2.24.4',
              url: '',
              notes: '## 正式版 v2.24.5\n${'修复文字显示\n' * 40}'));
      await tester.pumpAndSettle();
      expect(find.text('最新版本 v2.24.5'), findsOneWidget);
      expect(find.text('当前版本 v2.24.4'), findsOneWidget);
      expect(find.byType(Dialog), findsOneWidget);
      await tester.ensureVisible(find.text('稍后'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('稍后'));
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:adguard_home_manager/l10n/app_localizations.dart';

import 'package:adguard_home_manager/screens/settings/dns/dns.dart';
import 'package:adguard_home_manager/services/update_service.dart';
import 'package:adguard_home_manager/widgets/update_dialog.dart';
import 'package:adguard_home_manager/widgets/glass_dialog.dart';
import 'package:adguard_home_manager/widgets/section_label.dart';
import 'package:adguard_home_manager/widgets/custom_list_tile.dart';
import 'package:adguard_home_manager/functions/snackbar.dart';
import 'package:adguard_home_manager/models/filtering_status.dart';
import 'package:adguard_home_manager/providers/filtering_provider.dart';
import 'package:adguard_home_manager/providers/status_provider.dart';
import 'package:adguard_home_manager/providers/servers_provider.dart';
import 'package:adguard_home_manager/providers/app_config_provider.dart';
import 'package:adguard_home_manager/services/module_config_service.dart';
import 'package:adguard_home_manager/services/wallpaper_service.dart';
import 'package:adguard_home_manager/widgets/glass_app_bar.dart';
import 'package:adguard_home_manager/widgets/glass_dialog.dart';
import 'package:adguard_home_manager/widgets/wallpaper_background.dart';

class Settings extends StatefulWidget {
  const Settings({super.key});

  @override
  State<Settings> createState() => _SettingsWidgetState();
}

class _SettingsWidgetState extends State<Settings> {
  final _proxyUrlController = TextEditingController();

  bool _proxyUrlLoading = true;
  bool _proxyUrlSaving = false;
  bool _diagLoading = true;
  bool _cleaningAdCache = false;
  bool _checkingUpdate = false;
  bool _updateCheckEnabled = true;

  Future<void> _setUpdateCheckEnabled(bool enabled) async {
    setState(() => _updateCheckEnabled = enabled);
    await UpdateService().setCheckEnabled(enabled);
  }

  Future<void> _handleCheckUpdate(bool isZh) async {
    if (_checkingUpdate) return;
    setState(() => _checkingUpdate = true);
    final result = await UpdateService().checkForUpdate();
    if (!mounted) return;
    setState(() => _checkingUpdate = false);

    if (result.failed) {
      showGlassDialogBox(
        context: context,
        builder: (ctx) => glassAlertDialog(
          title: Text(isZh ? '检查更新' : 'Check for updates'),
          content: Text(
            isZh ? '检查失败，请检查网络后重试' : 'Check failed, please retry',
            style: const TextStyle(fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(MaterialLocalizations.of(ctx).okButtonLabel),
            ),
          ],
        ),
      );
      return;
    }
    final info = result.info;
    if (info == null) {
      showGlassDialogBox(
        context: context,
        builder: (ctx) => glassAlertDialog(
          title: Text(isZh ? '检查更新' : 'Check for updates'),
          content: Text(
            isZh
                ? '当前已是最新版本（v$kAppVersion）'
                : 'You are on the latest version (v$kAppVersion)',
            style: const TextStyle(fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(MaterialLocalizations.of(ctx).okButtonLabel),
            ),
          ],
        ),
      );
      return;
    }
    await showUpdateDialog(context, info);
  }
}

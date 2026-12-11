import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:adguard_home_manager/l10n/app_localizations.dart';

import 'package:adguard_home_manager/screens/settings/dns/dns.dart';
import 'package:adguard_home_manager/services/update_service.dart';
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
    final info = await UpdateService().checkForUpdate();
    if (!mounted) return;
    setState(() => _checkingUpdate = false);

    final service = UpdateService();
    showGlassDialogBox(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => glassAlertDialog(
        title: Text(isZh ? '检查更新' : 'Check for updates'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              info == null
                  ? (isZh
                      ? '当前已是最新版本（v$kAppVersion）'
                      : 'You are on the latest version (v$kAppVersion)')
                  : (isZh
                      ? '发现新版本 v${info.latest}（当前 v$kAppVersion）'
                      : 'New version v${info.latest} available (current v$kAppVersion)'),
            ),
            if (info != null && info.notes.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                isZh ? '更新日志' : 'Changelog',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 220),
                child: SingleChildScrollView(
                  child: Text(
                    info.notes.trim(),
                    style: const TextStyle(fontSize: 12, height: 1.45),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    isZh ? '启动时自动检测更新' : 'Auto-check on launch',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
                Switch(
                  value: _updateCheckEnabled,
                  onChanged: (value) async {
                    await service.setCheckEnabled(value);
                    if (!mounted) return;
                    setState(() => _updateCheckEnabled = value);
                    setDialogState(() {});
                  },
                ),
              ],
            ),
          ],
        ),
        actions: [
          if (info != null)
            TextButton(
              onPressed: () async {
                await service.ignoreVersion(info.latest);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: Text(isZh ? '不再提醒' : 'Skip this version'),
            ),
          if (info != null)
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                service.openUrl(info.url);
              },
              child: Text(isZh ? '前往下载' : 'Download'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
          ),
        ],
      ),
      ),
    );
  }
  bool _restoringRules = false;
  Map<String, dynamic> _diag = {
    'running': false,
    'pid': '',
    'dnsPort': '',
    'natOk': false,
    'sniOk': false,
    'vpnMode': 'off',
    'rssMb': '',
    'allowlistCount': 0,
  };

  @override
  void initState() {
    super.initState();
    _loadProxyUrl();
    _loadDiagnostics();
    UpdateService().isCheckEnabled().then((enabled) {
      if (!mounted) return;
      setState(() => _updateCheckEnabled = enabled);
    });
  }

  @override
  void dispose() {
    _proxyUrlController.dispose();
    super.dispose();
  }

  Future<void> _loadProxyUrl() async {
    final url = await ModuleConfigService().readProxyUrl();
    if (!mounted) return;
    setState(() {
      _proxyUrlController.text = url;
      _proxyUrlLoading = false;
    });
  }

  Future<void> _loadDiagnostics({bool forceRefresh = false}) async {
    final diag = await ModuleConfigService()
        .getModuleDiagnostics(forceRefresh: forceRefresh);
    if (!mounted) return;
    setState(() {
      _diag = diag;
      _diagLoading = false;
    });
  }

  String _buildDiagSummary(String moduleAddr, bool isZh) {
    if (_diagLoading) return isZh ? '正在检测…' : 'Checking status…';
    final running = _diag['running'] == true;
    final natOk = _diag['natOk'] == true;
    final sniOk = _diag['sniOk'] == true;
    final vpnMode = (_diag['vpnMode'] ?? 'off').toString();
    final rssMb = (_diag['rssMb'] ?? '').toString();
    final addrSuffix = moduleAddr.isNotEmpty ? ' · $moduleAddr' : '';
    if (!running) {
      return isZh
          ? '未运行（点击查看日志或修复）$addrSuffix'
          : 'Stopped (tap to view logs or fix)$addrSuffix';
    }
    var vpnText = '';
    if (vpnMode == 'takeover') {
      vpnText = isZh ? ' · VPN 接管去广告' : ' · VPN DNS Takeover';
    } else if (vpnMode == 'bypass') {
      vpnText = isZh ? ' · VPN 兼容防环路' : ' · VPN Loop-Safe';
    }
    final memText = rssMb.isNotEmpty ? ' · $rssMb' : '';
    if (natOk && sniOk) {
      return isZh
          ? '运行中 · 转发正常$memText$vpnText$addrSuffix'
          : 'Running · Forwarding OK$memText$vpnText$addrSuffix';
    }
    final issues = <String>[
      if (!natOk) isZh ? 'DNS 未接管' : 'DNS NAT off',
      if (!sniOk) isZh ? 'SNI 未生效' : 'SNI filter off',
    ].join(' / ');
    return isZh
        ? '运行中 · $issues$memText$vpnText$addrSuffix'
        : 'Running · $issues$memText$vpnText$addrSuffix';
  }

  Future<void> _showLogsAndDiagModal(bool isZh) async {
    final service = ModuleConfigService();
    final appConfigProvider =
        Provider.of<AppConfigProvider>(context, listen: false);
    String logs = await service.readModuleLogs(maxLines: 150);
    await _loadDiagnostics(forceRefresh: true);
    if (!mounted) return;

    showDialog(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.symmetric(horizontal: 36, vertical: 80),
        child: GlassDialogFrame(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 12),
              child: StatefulBuilder(
                builder: (ctx, setModalState) {
                  final colorScheme = Theme.of(ctx).colorScheme;
                  final healthy = _diag['running'] == true && _diag['natOk'] == true;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isZh ? '模块自检与运行日志' : 'Module Diagnostics',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _buildDiagSummary(
                          appConfigProvider.moduleHttpAddress,
                          isZh,
                        ),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: healthy ? Colors.green : Colors.orange,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        height: 150,
                        width: double.maxFinite,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: colorScheme.surfaceContainerHighest
                              .withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: SingleChildScrollView(
                          reverse: true,
                          child: SelectableText(
                            logs.isEmpty
                                ? (isZh ? '暂无日志' : 'No logs')
                                : logs,
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 11.5,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        alignment: WrapAlignment.end,
                        spacing: 4,
                        children: [
                          TextButton(
                            onPressed: () async {
                              final ok = await service.reloadFirewallRules();
                              await Future.delayed(const Duration(seconds: 2));
                              await _loadDiagnostics(forceRefresh: true);
                              logs = await service.readModuleLogs(maxLines: 150);
                              setModalState(() {});
                              if (mounted) {
                                showSnackbar(
                                  appConfigProvider: appConfigProvider,
                                  label: ok
                                      ? (isZh ? '已重载防火墙规则' : 'Rules reloaded')
                                      : (isZh ? '重载失败' : 'Reload failed'),
                                  color: ok ? Colors.green : Colors.red,
                                );
                              }
                            },
                            child: Text(isZh ? '重载规则' : 'Reload'),
                          ),
                          TextButton(
                            onPressed: () async {
                              await service.clearModuleLogs();
                              logs = '';
                              setModalState(() {});
                            },
                            child: Text(isZh ? '清空' : 'Clear'),
                          ),
                          TextButton(
                            onPressed: () async {
                              await _loadDiagnostics(forceRefresh: true);
                              logs = await service.readModuleLogs(maxLines: 150);
                              setModalState(() {});
                            },
                            child: Text(isZh ? '刷新' : 'Refresh'),
                          ),
                        ],
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: Text(isZh ? '关闭' : 'Close'),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showWallpaperSheet(bool isZh) async {
    final appConfigProvider =
        Provider.of<AppConfigProvider>(context, listen: false);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: wallpaperScaffoldColor(context),
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (ctx) => SafeArea(
        child: Container(
          margin: const EdgeInsets.all(12),
          child: GlassDialogFrame(
          radius: 22,
          opacity: 0.86,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 6),
              ListTile(
                leading: const Icon(Icons.format_color_reset_rounded),
                title: Text(isZh ? '不使用壁纸' : 'No wallpaper'),
                onTap: () => Navigator.pop(ctx, 'none'),
              ),
              ListTile(
                leading: const Icon(Icons.smartphone_rounded),
                title: Text(isZh ? '跟随桌面壁纸' : 'Use desktop wallpaper'),
                subtitle: Text(
                  isZh ? '读取系统当前壁纸作为背景' : 'Read the system wallpaper',
                  style: const TextStyle(fontSize: 11.5),
                ),
                onTap: () => Navigator.pop(ctx, 'system'),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_rounded),
                title: Text(isZh ? '从相册选择图片' : 'Pick an image'),
                subtitle: Text(
                  isZh ? '支持任意尺寸，自动铺满并压暗' : 'Any size, cover + dimmed',
                  style: const TextStyle(fontSize: 11.5),
                ),
                onTap: () => Navigator.pop(ctx, 'custom'),
              ),
              const SizedBox(height: 6),
            ],
          ),
          ),
        ),
      ),
    );

    if (!mounted || choice == null) return;

    if (choice == 'none') {
      await appConfigProvider.setWallpaper(mode: 'none');
      return;
    }

    String? path;
    if (choice == 'system') {
      path = await WallpaperService.loadSystemWallpaper();
    } else {
      path = await WallpaperService.pickFromGallery();
    }

    if (!mounted) return;
    if (path == null) {
      showSnackbar(
        appConfigProvider: appConfigProvider,
        label: choice == 'system'
            ? (isZh
                ? '读不到桌面壁纸：${WallpaperService.lastError ?? '未知原因'}'
                : 'Wallpaper read failed: ${WallpaperService.lastError ?? 'unknown'}')
            : (isZh ? '没有取到可用图片' : 'No usable image'),
        color: Colors.red,
      );
      return;
    }

    await appConfigProvider.setWallpaper(mode: choice, path: path);
    if (!mounted) return;
    showSnackbar(
      appConfigProvider: appConfigProvider,
      label: isZh ? '壁纸已更新' : 'Wallpaper updated',
      color: Colors.green,
    );
    // isDark 仅用于保持主题感知，避免未使用变量
    assert(isDark || !isDark);
  }

  Future<void> _showWallpaperTuningSheet(bool isZh) async {
    final appConfigProvider =
        Provider.of<AppConfigProvider>(context, listen: false);

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: wallpaperScaffoldColor(context),
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final blur = appConfigProvider.wallpaperBlur;
          final dim = appConfigProvider.wallpaperDim;
          return SafeArea(
            child: Container(
              margin: const EdgeInsets.all(12),
              child: GlassDialogFrame(
              radius: 22,
              opacity: 0.86,
              child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isZh ? '背景模糊与压暗' : 'Background blur & dim',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isZh ? '模糊 ${blur.toStringAsFixed(0)}' : 'Blur ${blur.toStringAsFixed(0)}',
                    style: const TextStyle(fontSize: 12),
                  ),
                  Slider(
                    value: blur.clamp(0, 24),
                    max: 24,
                    divisions: 24,
                    onChanged: (v) {
                      appConfigProvider.setWallpaperTuning(blur: v);
                      setSheetState(() {});
                    },
                  ),
                  Text(
                    isZh
                        ? '压暗 ${(dim * 100).toStringAsFixed(0)}%'
                        : 'Dim ${(dim * 100).toStringAsFixed(0)}%',
                    style: const TextStyle(fontSize: 12),
                  ),
                  Slider(
                    value: dim.clamp(0, 0.9),
                    max: 0.9,
                    divisions: 18,
                    onChanged: (v) {
                      appConfigProvider.setWallpaperTuning(dim: v);
                      setSheetState(() {});
                    },
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      TextButton(
                        onPressed: () {
                          appConfigProvider.setWallpaperTuning(blur: 5, dim: 0.30);
                          setSheetState(() {});
                        },
                        child: Text(isZh ? '恢复默认' : 'Reset'),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: Text(isZh ? '完成' : 'Done'),
                      ),
                    ],
                  ),
                ],
              ),
              ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _showProxyUrlModal(bool isZh) async {
    final editController = TextEditingController(text: _proxyUrlController.text);
    final result = await showGlassDialogBox<String>(
      context: context,
      builder: (ctx) {
        final colorScheme = Theme.of(ctx).colorScheme;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isZh ? '代理订阅链接 (PROXY_URL)' : 'Proxy Subscription (PROXY_URL)',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: editController,
              autofocus: true,
              decoration: InputDecoration(
                hintText: isZh
                    ? '填写代理订阅链接，留空则关闭模块内置代理'
                    : 'Enter subscription URL (leave blank to disable)',
                suffixIcon: IconButton(
                  icon: const Icon(Icons.clear_rounded),
                  tooltip: isZh ? '清空' : 'Clear',
                  onPressed: () => editController.clear(),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              isZh
                  ? '• 平时使用独立 VPN 客户端（Clash / FlClash / v2rayNG 等）时无需填写。\n'
                      '• 保存后立即生效，无需重启手机。'
                  : '• Leave blank if you use a standalone VPN app.\n'
                      '• Takes effect immediately after saving.',
              style: TextStyle(
                fontSize: 12,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: Text(isZh ? '取消' : 'Cancel'),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () =>
                      Navigator.of(ctx).pop(editController.text.trim()),
                  child: Text(isZh ? '保存并应用' : 'Save & Apply'),
                ),
              ],
            ),
          ],
        );
      },
    );
    if (result == null || !mounted) return;
    _proxyUrlController.text = result;
    await _saveProxyUrl(isZh);
  }

  Future<void> _handleCleanAdCaches(bool isZh) async {
    if (_cleaningAdCache) return;
    final appConfigProvider =
        Provider.of<AppConfigProvider>(context, listen: false);
    setState(() => _cleaningAdCache = true);
    final ok = await ModuleConfigService().cleanAppAdCaches();
    if (!mounted) return;
    setState(() => _cleaningAdCache = false);
    showSnackbar(
      appConfigProvider: appConfigProvider,
      label: ok
          ? (isZh
              ? '已清理国内外应用开屏及广告 SDK 缓存'
              : 'Cleaned app splash & ad SDK caches')
          : (isZh ? '清理失败，请检查 Root 权限' : 'Clean failed, check Root access'),
      color: ok ? Colors.green : Colors.red,
    );
  }

  Future<void> _handleRestoreFactoryRules(bool isZh) async {
    if (_restoringRules) return;
    final mode = await showGlassDialogBox<String>(
      context: context,
      builder: (ctx) {
        final colorScheme = Theme.of(ctx).colorScheme;
        TextButton action(String label, String? value) => TextButton(
              onPressed: () => Navigator.of(ctx).pop(value),
              child: Text(label),
            );
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isZh ? '恢复默认自定义规则' : 'Restore Default Rules',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            Text(
              isZh
                  ? '智能补全：保留你手动添加的规则，仅补回被误删的默认规则。\n'
                      '完全重置：清除所有手动改动，恢复出厂默认。'
                  : 'Smart merge keeps your own rules and restores missing defaults.\n'
                      'Full reset removes all manual changes.',
              style: TextStyle(
                fontSize: 12.5,
                height: 1.5,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                action(isZh ? '取消' : 'Cancel', null),
                action(isZh ? '完全重置' : 'Full Reset', 'reset'),
                const SizedBox(width: 6),
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop('merge'),
                  child: Text(isZh ? '智能补全' : 'Smart Merge'),
                ),
              ],
            ),
          ],
        );
      },
    );
    if (mode == null || !mounted) return;

    final appConfigProvider =
        Provider.of<AppConfigProvider>(context, listen: false);
    final serversProvider =
        Provider.of<ServersProvider>(context, listen: false);
    final filteringProvider =
        Provider.of<FilteringProvider>(context, listen: false);

    if (serversProvider.apiClient2 == null) {
      showSnackbar(
        appConfigProvider: appConfigProvider,
        label: isZh
            ? '未连接到本地 AdGuard Home 服务'
            : 'Not connected to local AdGuard Home service',
        color: Colors.red,
      );
      return;
    }

    setState(() => _restoringRules = true);
    final factoryRules = await ModuleConfigService().readFactoryUserRules();
    if (factoryRules.isEmpty) {
      if (!mounted) return;
      setState(() => _restoringRules = false);
      showSnackbar(
        appConfigProvider: appConfigProvider,
        label: isZh ? '未能读取到模块默认规则备份' : 'Factory rules backup not found',
        color: Colors.red,
      );
      return;
    }

    final List<String> targetRules = List<String>.from(factoryRules);
    if (mode == 'merge') {
      final currentRes = await serversProvider.apiClient2!.getFilteringRules();
      if (currentRes.successful == true) {
        final existing = (currentRes.content as FilteringStatus).userRules;
        final factorySet = factoryRules.map((e) => e.trim()).toSet();
        for (final r in existing) {
          final trimmed = r.trim();
          if (trimmed.isNotEmpty &&
              !factorySet.contains(trimmed) &&
              !ModuleConfigService.deprecatedFactoryRules.contains(trimmed)) {
            targetRules.add(r);
          }
        }
      }
    }

    final postRes = await serversProvider.apiClient2!
        .postFilteringRules(data: {'rules': targetRules});
    if (postRes.successful == true) {
      await serversProvider.apiClient2!.resetDnsCache();
      await ModuleConfigService().flushSystemDnsCache();
      await filteringProvider.fetchFilters();
    }
    if (!mounted) return;
    setState(() => _restoringRules = false);
    showSnackbar(
      appConfigProvider: appConfigProvider,
      label: postRes.successful == true
          ? (mode == 'merge'
              ? (isZh ? '已智能补全模块默认自定义规则' : 'Default rules merged')
              : (isZh ? '已完全重置为模块出厂默认规则' : 'Factory rules restored'))
          : (isZh ? '恢复规则失败，请稍后重试' : 'Failed to restore rules'),
      color: postRes.successful == true ? Colors.green : Colors.red,
    );
  }

  Future<void> _saveProxyUrl(bool isZh) async {
    final appConfigProvider =
        Provider.of<AppConfigProvider>(context, listen: false);
    final value = _proxyUrlController.text.trim();
    setState(() => _proxyUrlSaving = true);
    final ok = await ModuleConfigService().saveProxyUrl(value);
    if (!mounted) return;
    setState(() => _proxyUrlSaving = false);
    showSnackbar(
      appConfigProvider: appConfigProvider,
      label: ok
          ? (isZh ? '订阅链接已保存并立即生效' : 'Proxy URL saved and applied')
          : (isZh ? '保存失败，请检查 Root 权限' : 'Save failed, check Root access'),
      color: ok ? Colors.green : Colors.red,
    );
  }

  @override
  Widget build(BuildContext context) {
    final serversProvider = Provider.of<ServersProvider>(context);
    final statusProvider = Provider.of<StatusProvider>(context);
    final appConfigProvider = Provider.of<AppConfigProvider>(context);
    final l10n = AppLocalizations.of(context)!;
    final isZh = Localizations.localeOf(context).languageCode.startsWith('zh');

    return Scaffold(
      backgroundColor: wallpaperScaffoldColor(context),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        flexibleSpace: const GlassBarBackdrop(),
        centerTitle: false,
        title: Text(l10n.settings),
      ),
      body: ListView(
        children: [
          SectionLabel(label: isZh ? '外观' : 'Appearance'),
          CustomListTile(
            icon: Icons.wallpaper_rounded,
            title: isZh ? '壁纸' : 'Wallpaper',
            subtitle: switch (appConfigProvider.wallpaperMode) {
              'custom' => isZh ? '自定义图片' : 'Custom image',
              'system' => isZh ? '跟随桌面壁纸' : 'Desktop wallpaper',
              _ => isZh ? '未设置（纯色背景）' : 'None (solid background)',
            },
            onTap: () => _showWallpaperSheet(isZh),
            trailing: const Icon(Icons.chevron_right_rounded),
          ),
          if (appConfigProvider.wallpaperMode != 'none')
            CustomListTile(
              icon: Icons.blur_on_rounded,
              title: isZh ? '背景模糊与压暗' : 'Background blur & dim',
              subtitle: isZh
                  ? '模糊 ${appConfigProvider.wallpaperBlur.toStringAsFixed(0)} · 压暗 ${(appConfigProvider.wallpaperDim * 100).toStringAsFixed(0)}%'
                  : 'Blur ${appConfigProvider.wallpaperBlur.toStringAsFixed(0)} · Dim ${(appConfigProvider.wallpaperDim * 100).toStringAsFixed(0)}%',
              onTap: () => _showWallpaperTuningSheet(isZh),
              trailing: const Icon(Icons.chevron_right_rounded),
            ),
          SectionLabel(label: isZh ? '模块与核心' : 'Module & Core'),
          CustomListTile(
            icon: Icons.health_and_safety_rounded,
            title: isZh ? '模块运行状态与自检' : 'Module Status & Logs',
            subtitle:
                _buildDiagSummary(appConfigProvider.moduleHttpAddress, isZh),
            onTap: () => _showLogsAndDiagModal(isZh),
            trailing: const Icon(Icons.chevron_right_rounded),
          ),
          CustomListTile(
            icon: Icons.vpn_key_rounded,
            title: isZh
                ? '代理订阅链接 (PROXY_URL)'
                : 'Proxy Subscription (PROXY_URL)',
            subtitle: _proxyUrlLoading
                ? (isZh ? '正在读取配置…' : 'Loading…')
                : (_proxyUrlController.text.trim().isEmpty
                    ? (isZh
                        ? '未启用（独立 VPN 自动兼容）'
                        : 'Disabled (Standalone VPN auto-compatible)')
                    : (isZh
                        ? '已配置: ${_proxyUrlController.text.trim()}'
                        : 'Configured: ${_proxyUrlController.text.trim()}')),
            onTap: _proxyUrlSaving ? null : () => _showProxyUrlModal(isZh),
            trailing: _proxyUrlSaving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.chevron_right_rounded),
          ),
          CustomListTile(
            icon: Icons.cleaning_services_rounded,
            title: isZh ? '清理广告与 SDK 缓存' : 'Clean Ad & SDK Caches',
            subtitle: _cleaningAdCache
                ? (isZh ? '正在清理…' : 'Cleaning…')
                : (isZh
                    ? '清理国内外应用开屏与广告 SDK 离线缓存'
                    : 'Purge app splash & ad SDK offline caches'),
            onTap: _cleaningAdCache ? null : () => _handleCleanAdCaches(isZh),
            trailing: _cleaningAdCache
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.chevron_right_rounded),
          ),
          CustomListTile(
            icon: Icons.restore_rounded,
            title: isZh ? '恢复默认规则' : 'Restore Default Rules',
            subtitle: _restoringRules
                ? (isZh ? '正在恢复…' : 'Restoring…')
                : (isZh
                    ? '智能补全或重置模块预置规则'
                    : 'Smart merge or reset factory rules'),
            onTap:
                _restoringRules ? null : () => _handleRestoreFactoryRules(isZh),
            trailing: _restoringRules
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.chevron_right_rounded),
          ),
          CustomListTile(
            icon: Icons.system_update_rounded,
            title: isZh ? '检查更新' : 'Check for updates',
            subtitle: _checkingUpdate
                ? (isZh ? '正在检查…' : 'Checking…')
                : (isZh
                    ? '当前版本 v$kAppVersion'
                    : 'Current version v$kAppVersion'),
            onTap: _checkingUpdate ? null : () => _handleCheckUpdate(isZh),
            trailing: _checkingUpdate
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : ValueListenableBuilder<UpdateInfo?>(
                    valueListenable: availableUpdate,
                    builder: (context, info, _) {
                      if (info == null) {
                        return const Icon(Icons.chevron_right_rounded);
                      }
                      return Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.error,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Icon(Icons.chevron_right_rounded),
                        ],
                      );
                    },
                  ),
          ),
          if (serversProvider.selectedServer != null &&
              statusProvider.serverStatus != null &&
              serversProvider.apiClient2 != null) ...[
            SectionLabel(label: isZh ? 'DNS 参数' : 'DNS Configuration'),
            CustomListTile(
              icon: Icons.dns_rounded,
              title: l10n.dnsSettings,
              subtitle: l10n.dnsSettingsDescription,
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const DnsSettings()),
              ),
            ),
          ],
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
            child: Center(
              child: Text(
                'AdGuard Home Manager v${AppConfigProvider.appVersion}',
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context)
                      .colorScheme
                      .onSurfaceVariant
                      .withValues(alpha: 0.6),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

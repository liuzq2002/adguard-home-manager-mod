import 'package:flutter/material.dart';

import 'package:adguard_home_manager/services/update_service.dart';
import 'package:adguard_home_manager/widgets/glass_dialog.dart';

/// 更新提示弹窗：版本说明 + 更新日志 + 自动检测开关。
Future<void> showUpdateDialog(BuildContext context, UpdateInfo info) async {
  final isZh =
      Localizations.localeOf(context).languageCode.toLowerCase() == 'zh';
  final service = UpdateService();
  final prefsEnabled = await service.isCheckEnabled();

  if (!context.mounted) return;

  await showGlassDialogBox(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => glassAlertDialog(
        title: Text(isZh ? '发现新版本' : 'Update available'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isZh
                  ? 'v${info.latest}（当前 v$kAppVersion）'
                  : 'v${info.latest} (current v$kAppVersion)',
              style: const TextStyle(fontSize: 13),
            ),
            if (info.notes.trim().isNotEmpty) ...[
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
                constraints: const BoxConstraints(maxHeight: 200),
                child: SingleChildScrollView(
                  child: Text(
                    info.notes.trim(),
                    style: const TextStyle(fontSize: 12, height: 1.45),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    isZh ? '启动时自动检测更新' : 'Auto-check on launch',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                ),
                Switch(
                  value: prefsEnabled,
                  onChanged: (value) async {
                    await service.setCheckEnabled(value);
                    setLocal(() {});
                  },
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () async {
              await service.ignoreVersion(info.latest);
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: Text(isZh ? '不再提醒' : 'Skip'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              service.openUrl(info.url);
            },
            child: Text(isZh ? '前往下载' : 'Download'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(isZh ? '稍后' : 'Later'),
          ),
        ],
      ),
    ),
  );
}

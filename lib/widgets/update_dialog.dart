import 'package:flutter/material.dart';

import 'package:adguard_home_manager/services/update_service.dart';
import 'package:adguard_home_manager/widgets/glass_dialog.dart';

/// 把 Release 正文转成纯文本，只保留最新版本那一段。
String _plainNotes(String raw) {
  var text = raw.trim();

  final matches = RegExp(r'##\s*正式版').allMatches(text).toList();
  if (matches.isNotEmpty) {
    final start = matches.first.start;
    final end = matches.length > 1 ? matches[1].start : text.length;
    text = text.substring(start, end);
  } else if (text.length > 800) {
    text = '${text.substring(0, 800)}…';
  }

  final out = <String>[];
  for (final line in text.split('\n')) {
    var value = line.trimRight();
    value = value.replaceFirst(RegExp(r'^#+\s*'), '');
    value = value.replaceFirst(RegExp(r'^[-*]\s*'), '· ');
    out.add(value);
  }
  return out.join('\n').trim();
}

/// 更新提示弹窗：版本说明 + 更新日志 + 自动检测开关。
Future<void> showUpdateDialog(BuildContext context, UpdateInfo info) async {
  final isZh =
      Localizations.localeOf(context).languageCode.toLowerCase() == 'zh';
  final service = UpdateService();
  var switchValue = await service.isCheckEnabled();
  // AlertDialog 的 content 在固有宽度下会被压窄，这里直接按屏幕宽度给足
  final contentWidth = MediaQuery.sizeOf(context).width - 104;

  if (!context.mounted) return;

  await showGlassDialogBox(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => glassAlertDialog(
        title: Text(isZh ? '发现新版本' : 'Update available'),
        contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
        content: SizedBox(
          width: contentWidth,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                isZh
                    ? 'v${info.latest}（当前 v${info.current}）'
                    : 'v${info.latest} (current v${info.current})',
                style: const TextStyle(fontSize: 16, height: 1.4),
              ),
              if (info.notes.trim().isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  isZh ? '更新日志' : 'Changelog',
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 240),
                  child: SingleChildScrollView(
                    child: Text(
                      _plainNotes(info.notes),
                      style: const TextStyle(fontSize: 14, height: 1.6),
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
                      style: const TextStyle(fontSize: 14),
                    ),
                  ),
                  Switch(
                    value: switchValue,
                    onChanged: (value) async {
                      switchValue = value;
                      await service.setCheckEnabled(value);
                      setLocal(() {});
                    },
                  ),
                ],
              ),
            ],
          ),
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

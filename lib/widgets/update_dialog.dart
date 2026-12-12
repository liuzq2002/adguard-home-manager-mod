import 'package:flutter/material.dart';

import 'package:adguard_home_manager/services/update_service.dart';
import 'package:adguard_home_manager/widgets/glass_dialog.dart';

/// The repository publishes several releases in a single Markdown document.
String releaseNotes(String raw, String version) {
  var text = raw.replaceAll('\r\n', '\n').trim();
  final headings = RegExp(
    r'^##[ \t]+(?:(?:正式版|预发布)[ \t]*)?[vV]?(\d+\.\d+\.\d+(?:-[\w.-]+)?)(?=[ \t（(]|$)',
    multiLine: true,
  ).allMatches(text);
  if (headings.isNotEmpty) {
    final match =
        headings.where((h) => h[1] == version.split('+').first).firstOrNull;
    if (match == null) return '';
    text = text
        .substring(match.end)
        .split(RegExp(r'^##[ \t]', multiLine: true))
        .first;
  }
  return text
      .split('\n')
      .map((line) => line
          .trim()
          .replaceFirst(RegExp(r'^#+\s+'), '')
          .replaceFirst(RegExp(r'^[-*]\s+'), '• ')
          .replaceAllMapped(RegExp(r'\[([^\]]+)\]\([^)]+\)'), (m) => m[1]!)
          .replaceAll('**', '')
          .replaceAll('`', ''))
      .join('\n')
      .trim();
}

bool _isZh(BuildContext context) =>
    Localizations.localeOf(context).languageCode == 'zh';

Widget _updatePanel(BuildContext context, String title, List<Widget> body,
    List<Widget> actions) {
  final style = Theme.of(context).textTheme;
  final content = Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(title, style: style.titleLarge),
      const SizedBox(height: 12),
      ...body,
    ],
  );
  final buttons =
      Wrap(alignment: WrapAlignment.end, spacing: 4, children: actions);
  // The glass frame already supplies a Dialog and its insets.
  return LayoutBuilder(builder: (ctx, bounds) {
    if (bounds.maxHeight < 260 || MediaQuery.textScalerOf(ctx).scale(14) > 20) {
      return SingleChildScrollView(
          child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [content, const SizedBox(height: 12), buttons],
      ));
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(child: SingleChildScrollView(child: content)),
        const SizedBox(height: 12),
        buttons,
      ],
    );
  });
}

Future<void> showUpdateStatus(BuildContext context,
    {required bool failed}) async {
  final zh = _isZh(context);
  await showGlassDialogBox<void>(
    context: context,
    builder: (ctx) => _updatePanel(ctx, zh ? '检查更新' : 'Check for updates', [
      Text(failed
          ? (zh ? '检查失败，请检查网络后重试。' : 'Check failed. Please try again.')
          : (zh ? '暂无可用更新' : 'No updates available')),
      const SizedBox(height: 6),
      Text(zh ? '当前版本 v$kAppVersion' : 'Current version v$kAppVersion'),
    ], [
      TextButton(
        onPressed: () => Navigator.pop(ctx),
        child: Text(MaterialLocalizations.of(ctx).okButtonLabel),
      ),
    ]),
  );
}

Future<void> showUpdateDialog(BuildContext context, UpdateInfo info) async {
  final zh = _isZh(context);
  final service = UpdateService();
  var enabled = await service.isCheckEnabled();
  if (!context.mounted) return;
  final notes = releaseNotes(info.notes, info.latest);
  await showGlassDialogBox<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) =>
          _updatePanel(ctx, zh ? '发现新版本' : 'Update available', [
        Text(zh ? '最新版本 v${info.latest}' : 'Latest version v${info.latest}',
            style: Theme.of(ctx).textTheme.titleMedium),
        Text(zh ? '当前版本 v${info.current}' : 'Current version v${info.current}'),
        if (notes.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(zh ? '更新日志' : 'Changelog',
              style: Theme.of(ctx).textTheme.titleSmall),
          const SizedBox(height: 6),
          Text(notes, style: const TextStyle(fontSize: 14, height: 1.55)),
        ],
        const SizedBox(height: 12),
        Row(children: [
          Expanded(child: Text(zh ? '启动时自动检测更新' : 'Auto-check on launch')),
          Switch(
            value: enabled,
            onChanged: (value) {
              setLocal(() => enabled = value);
              service.setCheckEnabled(value);
            },
          ),
        ]),
      ], [
        TextButton(
          onPressed: () async {
            await service.ignoreVersion(info.latest);
            if (ctx.mounted) Navigator.pop(ctx);
          },
          child: Text(zh ? '跳过此版' : 'Skip'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text(zh ? '稍后' : 'Later'),
        ),
        TextButton(
          onPressed: () {
            Navigator.pop(ctx);
            service.openUrl(info.url);
          },
          child: Text(zh ? '前往下载' : 'Download'),
        ),
      ]),
    ),
  );
}

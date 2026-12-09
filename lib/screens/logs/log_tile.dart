// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:adguard_home_manager/l10n/app_localizations.dart';

import 'package:adguard_home_manager/widgets/options_menu.dart';
import 'package:adguard_home_manager/providers/status_provider.dart';
import 'package:adguard_home_manager/classes/process_modal.dart';
import 'package:adguard_home_manager/functions/snackbar.dart';
import 'package:adguard_home_manager/functions/copy_clipboard.dart';
import 'package:adguard_home_manager/models/menu_option.dart';
import 'package:adguard_home_manager/providers/app_config_provider.dart';
import 'package:adguard_home_manager/functions/get_filtered_status.dart';
import 'package:adguard_home_manager/models/logs.dart';
import 'package:adguard_home_manager/functions/format_time.dart';
import 'package:adguard_home_manager/widgets/frosted_surface.dart';

class LogTile extends StatelessWidget {
  final Log log;

  const LogTile({
    super.key,
    required this.log,
  });

  @override
  Widget build(BuildContext context) {
    final appConfigProvider =
        Provider.of<AppConfigProvider>(context, listen: false);
    final statusProvider = Provider.of<StatusProvider>(context, listen: false);
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;

    final filter =
        getFilteredStatus(context, appConfigProvider, log.reason, false);
    final domainBlocked = isDomainBlocked(log.reason);
    final isSniLog = log.reason == 'FilteredSNI' ||
        log.reason == 'NotFilteredSNI' ||
        log.question.type.toUpperCase() == 'SNI' ||
        (log.clientProto?.toLowerCase().contains('sni') ?? false);

    final badgeColor = isSniLog ? Colors.purple : Colors.blue;
    final badgeLabel = isSniLog
        ? 'SNI'
        : (log.question.type.isNotEmpty ? log.question.type : 'DNS');
    final ruleHint = log.rules.isNotEmpty ? log.rules.first.text : '';
    String? elapsedText;
    if (log.elapsedMs.isNotEmpty) {
      final parsed = double.tryParse(log.elapsedMs);
      if (parsed != null) {
        elapsedText =
            '${parsed < 10 ? parsed.toStringAsFixed(1) : parsed.toStringAsFixed(0)} ms';
      }
    }

    Future<void> blockUnblock({
      required String domain,
      required String newStatus,
    }) async {
      if (!context.mounted) return;
      final processModal = ProcessModal();
      processModal.open(l10n.savingUserFilters);

      final ok = await statusProvider.blockUnblockDomain(
        domain: domain,
        newStatus: newStatus,
      );

      processModal.close();
      if (!context.mounted) return;
      showSnackbar(
        appConfigProvider: appConfigProvider,
        label: ok
            ? l10n.userFilteringRulesUpdated
            : l10n.userFilteringRulesNotUpdated,
        color: ok ? Colors.green : Colors.red,
      );
    }

    final domain = log.question.name;
    final menuOptions = <MenuOption>[
      if (domain != null)
        MenuOption(
          title: domainBlocked ? l10n.unblockDomain : l10n.blockDomain,
          icon: domainBlocked ? Icons.check_rounded : Icons.block_rounded,
          action: () => blockUnblock(
            domain: domain,
            newStatus: domainBlocked ? 'unblock' : 'block',
          ),
        ),
      if (domain != null)
        MenuOption(
          title: l10n.copyClipboard,
          icon: Icons.copy_rounded,
          action: () => copyToClipboard(
            value: domain,
            successMessage: l10n.copiedClipboard,
          ),
        ),
    ];

    return Material(
      color: Colors.transparent,
      child: OptionsMenu(
        options: (_) => menuOptions,
        onTap: (_) {
          if (domain == null) return;
          showGeneralDialog(
            context: context,
            barrierDismissible: true,
            barrierLabel: 'log-detail',
            barrierColor: Colors.black.withValues(alpha: 0.32),
            transitionDuration: const Duration(milliseconds: 220),
            pageBuilder: (dialogContext, _, __) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: FrostedSurface(
                    radius: 24,
                    child: Material(
                      color: Colors.transparent,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              domain,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 12),
                            _DetailRow(label: '类型', value: badgeLabel),
                            _DetailRow(label: '状态', value: '${filter['label']}'),
                            _DetailRow(
                              label: '时间',
                              value: convertTimestampLocalTimezone(
                                log.time,
                                'yyyy-MM-dd HH:mm:ss',
                              ),
                            ),
                            _DetailRow(label: '客户端', value: log.client),
                            if (log.clientProto != null &&
                                log.clientProto!.isNotEmpty)
                              _DetailRow(label: '协议', value: log.clientProto!),
                            if (elapsedText != null)
                              _DetailRow(label: '耗时', value: elapsedText),
                            if (ruleHint.isNotEmpty)
                              _DetailRow(
                                label: '命中规则',
                                value: ruleHint,
                                mono: true,
                              ),
                            if (log.upstream != null &&
                                log.upstream!.isNotEmpty)
                              _DetailRow(label: '上游', value: log.upstream!),
                            if (log.destination != null &&
                                log.destination!.isNotEmpty)
                              _DetailRow(
                                label: '目标地址',
                                value: log.destination!,
                              ),
                            if (log.answer.isNotEmpty)
                              _DetailRow(
                                label: '应答',
                                value:
                                    '${log.answer.length} 条 · ${log.answer.first.type} ${log.answer.first.value}',
                                mono: true,
                              ),
                            const SizedBox(height: 6),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                TextButton(
                                  onPressed: () {
                                    Navigator.pop(dialogContext);
                                    copyToClipboard(
                                      value: domain,
                                      successMessage: l10n.copiedClipboard,
                                    );
                                  },
                                  child: Text(l10n.copyClipboard),
                                ),
                                const SizedBox(width: 4),
                                FilledButton.icon(
                                  onPressed: () {
                                    Navigator.pop(dialogContext);
                                    blockUnblock(
                                      domain: domain,
                                      newStatus:
                                          domainBlocked ? 'unblock' : 'block',
                                    );
                                  },
                                  icon: Icon(
                                    domainBlocked
                                        ? Icons.check_rounded
                                        : Icons.block_rounded,
                                    size: 18,
                                  ),
                                  label: Text(
                                    domainBlocked
                                        ? l10n.unblockDomain
                                        : l10n.blockDomain,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
            transitionBuilder: (context, animation, _, child) {
              final curved = CurvedAnimation(
                parent: animation,
                curve: Curves.easeOutCubic,
                reverseCurve: Curves.easeInCubic,
              );
              return FadeTransition(
                opacity: curved,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.96, end: 1).animate(curved),
                  child: child,
                ),
              );
            },
          );
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      domain ?? 'N/A',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.3,
                        fontWeight: FontWeight.w500,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(
                              color: badgeColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              badgeLabel,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.bold,
                                color: badgeColor,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            convertTimestampLocalTimezone(log.time, 'HH:mm:ss'),
                            style: TextStyle(
                              color: colorScheme.onSurfaceVariant,
                              fontSize: 12,
                            ),
                          ),
                          if (elapsedText != null) ...[
                            const SizedBox(width: 8),
                            Text(
                              '· $elapsedText',
                              style: TextStyle(
                                color: colorScheme.onSurfaceVariant,
                                fontSize: 12,
                              ),
                            ),
                          ],
                          if (ruleHint.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '· $ruleHint',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: colorScheme.onSurfaceVariant,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                width: 72,
                child: Column(
                  children: [
                    Icon(
                      filter['icon'],
                      color: filter['color'],
                      size: 14,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      filter['label'],
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: filter['color'],
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  final bool mono;

  const _DetailRow({
    required this.label,
    required this.value,
    this.mono = false,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 64,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12.5,
                fontFamily: mono ? 'monospace' : null,
                color: colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

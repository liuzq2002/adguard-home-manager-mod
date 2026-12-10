import 'dart:io';

import 'package:flutter/material.dart';
import 'package:adguard_home_manager/l10n/app_localizations.dart';

import 'package:adguard_home_manager/widgets/custom_list_tile_dialog.dart';

import 'package:adguard_home_manager/models/menu_option.dart';
import 'package:adguard_home_manager/widgets/glass_dialog.dart';

class OptionsMenu extends StatelessWidget {
  final Widget child;
  final List<MenuOption> Function(dynamic) options;
  final dynamic value;
  final BorderRadius? borderRadius;
  final void Function(dynamic)? onTap;

  const OptionsMenu({
    super.key,
    required this.child,
    required this.options,
    this.value,
    this.borderRadius,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    void openOptionsModal() {
      showDialog(
        context: context, 
        builder: (context) => _OptionsModal(
          options: options,
          value: value
        )
      );
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap != null ? () => onTap!(value) : null,
        onLongPress: (Platform.isAndroid || Platform.isIOS)
            ? () => openOptionsModal()
            : null,
        borderRadius: borderRadius,
        child: child,
      ),
    );
  }
}

class _OptionsModal extends StatelessWidget {
  final List<MenuOption> Function(dynamic) options;
  final dynamic value;

  const _OptionsModal({
    required this.options,
    this.value,
  });

  @override
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 36, vertical: 80),
      child: GlassDialogFrame(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 300),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Icon(
                    Icons.more_horiz,
                    size: 22,
                    color: Theme.of(context).listTileTheme.iconColor,
                  ),
                ),
                const SizedBox(height: 6),
                Center(
                  child: Text(
                    l10n.options,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                for (final opt in options(value))
                  CustomListTileDialog(
                    title: opt.title,
                    icon: opt.icon,
                    onTap: () {
                      Navigator.pop(context);
                      opt.action();
                    },
                  ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(l10n.cancel),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

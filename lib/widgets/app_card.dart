import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:adguard_home_manager/providers/app_config_provider.dart';

/// 全应用统一的卡片底色。
///
/// 有壁纸时用半透明容器色（叠在壁纸上），没有壁纸时用一级容器色；
/// 集中在一处定义，避免每个卡片各写一套导致深浅不一致。
Color appCardColor(BuildContext context) {
  final colorScheme = Theme.of(context).colorScheme;
  final hasWallpaper = Provider.of<AppConfigProvider>(
        context,
        listen: false,
      ).wallpaperMode !=
      'none';
  return hasWallpaper
      ? colorScheme.surface.withValues(alpha: 0.62)
      : colorScheme.surfaceContainerHigh;
}

/// 统一卡片容器：底色、圆角、内边距都走同一套参数。
class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final BorderRadius borderRadius;
  final VoidCallback? onTap;
  final Color? color;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = const BorderRadius.all(Radius.circular(18)),
    this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final body = Padding(padding: padding, child: child);
    return Material(
      color: color ?? appCardColor(context),
      borderRadius: borderRadius,
      child: onTap == null
          ? body
          : InkWell(
              borderRadius: borderRadius,
              onTap: onTap,
              child: body,
            ),
    );
  }
}

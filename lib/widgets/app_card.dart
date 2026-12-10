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
      : colorScheme.surfaceContainerHighest.withValues(alpha: 0.6);
}

import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:adguard_home_manager/providers/app_config_provider.dart';
import 'package:adguard_home_manager/widgets/app_card.dart';

/// HyperOS 风格的毛玻璃容器。
///
/// 只在「小面积、覆盖在内容之上」的地方使用（底栏、对话框），
/// 模糊区域小、合成开销可控，低端机也能保持流畅。
class FrostedSurface extends StatelessWidget {
  final Widget child;
  final double blur;
  final double opacity;
  final double radius;
  final bool enabled;

  const FrostedSurface({
    super.key,
    required this.child,
    this.blur = 16,
    this.opacity = 0.78,
    this.radius = 22,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    // 没有壁纸时不做透明处理，改用一级容器色，卡片才有层次
    final hasWallpaper =
        Provider.of<AppConfigProvider>(context).wallpaperMode != 'none';

    if (!enabled || !hasWallpaper) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: appCardColor(context),
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(
            color: colorScheme.outlineVariant.withValues(alpha: 0.35),
          ),
        ),
        child: child,
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter.grouped(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colorScheme.surface.withValues(alpha: opacity),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: colorScheme.outlineVariant.withValues(alpha: 0.35),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

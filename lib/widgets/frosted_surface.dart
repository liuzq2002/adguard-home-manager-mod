import 'dart:ui';

import 'package:flutter/material.dart';

/// 轻量毛玻璃容器。
///
/// 只在「小面积、覆盖在内容之上」的地方使用（对话框、弹层），
/// 这样 BackdropFilter 只处理一小块区域，低端机也能保持流畅。
/// 系统开启「减少动态效果」时自动退回纯色，避免额外合成开销。
class FrostedSurface extends StatelessWidget {
  final Widget child;
  final double blur;
  final double opacity;
  final double radius;

  const FrostedSurface({
    super.key,
    required this.child,
    this.blur = 18,
    this.opacity = 0.82,
    this.radius = 22,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final reducedMotion = MediaQuery.of(context).disableAnimations;

    final content = child;

    if (reducedMotion) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: colorScheme.surface.withValues(alpha: 0.98),
          borderRadius: BorderRadius.circular(radius),
        ),
        child: content,
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colorScheme.surface.withValues(alpha: opacity),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: colorScheme.outlineVariant.withValues(alpha: 0.35),
            ),
          ),
          child: content,
        ),
      ),
    );
  }
}

import 'dart:ui';

import 'package:flutter/material.dart';

/// 悬浮操作按钮的玻璃版本：和底栏、卡片同一套材质。
class GlassFab extends StatelessWidget {
  final Widget child;
  final VoidCallback onPressed;
  final double size;

  const GlassFab({
    super.key,
    required this.child,
    required this.onPressed,
    this.size = 52,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;

    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.38),
      child: BackdropFilter.grouped(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Material(
          color: (dark ? colorScheme.surface : Colors.white)
              .withValues(alpha: dark ? 0.42 : 0.55),
          child: InkWell(
            onTap: onPressed,
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(size * 0.38),
                border: Border.all(
                  color: Colors.white.withValues(alpha: dark ? 0.16 : 0.65),
                  width: 0.9,
                ),
              ),
              child: Center(
                child: IconTheme(
                  data: IconThemeData(
                    color: colorScheme.onSurface,
                    size: size * 0.46,
                  ),
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'dart:ui';

import 'package:flutter/material.dart';

/// 顶栏玻璃背板：放在 `AppBar.flexibleSpace` 里，配合
/// `backgroundColor: Colors.transparent` 使用，让顶栏和底栏、卡片同一套材质。
///
/// 只在 AppBar 高度范围内模糊，开销固定；用 RepaintBoundary 隔开，滚动时不重算。
class GlassBarBackdrop extends StatelessWidget {
  final double blur;
  final double opacity;

  const GlassBarBackdrop({super.key, this.blur = 16, this.opacity = 0.62});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return RepaintBoundary(
      child: ClipRect(
        child: BackdropFilter.grouped(
          filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: (dark ? colorScheme.surface : Colors.white)
                  .withValues(alpha: opacity),
              border: Border(
                bottom: BorderSide(
                  color: colorScheme.outlineVariant.withValues(alpha: 0.30),
                  width: 0.6,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

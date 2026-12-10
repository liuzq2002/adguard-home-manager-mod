import 'dart:ui';

import 'package:flutter/material.dart';

class GlassNavItem {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const GlassNavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });
}

/// 浮动胶囊底栏：模糊 + 半透明底，选中项主色高亮。
class GlassNavBar extends StatelessWidget {
  final List<GlassNavItem> items;

  const GlassNavBar({super.key, required this.items});

  static const double height = 64;
  static const double margin = 12;
  static const double radius = 22;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(margin, 0, margin, margin),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: dark ? 0.28 : 0.08),
                blurRadius: 18,
                spreadRadius: -4,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 34, sigmaY: 34),
              child: ColorFiltered(
                colorFilter: const ColorFilter.matrix(<double>[
                  1.32, -0.20, -0.12, 0, 0,
                  -0.12, 1.30, -0.18, 0, 0,
                  -0.16, -0.24, 1.40, 0, 0,
                  0, 0, 0, 1, 0,
                ]),
                child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(radius),
                  border: Border.all(
                    color: colorScheme.outlineVariant
                        .withValues(alpha: dark ? 0.45 : 0.55),
                    width: 0.8,
                  ),
                  color: dark
                      ? colorScheme.surface.withValues(alpha: 0.18)
                      : Colors.white.withValues(alpha: 0.12),
                ),
                child: SizedBox(
                  height: height,
                  child: Row(
                    children: [
                      for (final item in items)
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(18),
                            onTap: item.onTap,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  item.icon,
                                  size: 21,
                                  color: item.selected
                                      ? colorScheme.primary
                                      : colorScheme.onSurfaceVariant,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  item.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    fontWeight: item.selected
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                    color: item.selected
                                        ? colorScheme.primary
                                        : colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import 'package:adguard_home_manager/widgets/frosted_surface.dart';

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

/// HyperOS 风格的悬浮毛玻璃底栏。
///
/// 优化思路参考小米的做法：
/// - 只在底栏这一条窄区域做 BackdropFilter，模糊面积小，合成开销可控；
/// - 底栏是悬浮胶囊而不是整条通栏，露出的内容更少，掉帧更不明显；
/// - 系统开启「减少动态效果」时退回纯色，彻底不做模糊。
class GlassNavBar extends StatelessWidget {
  final List<GlassNavItem> items;

  const GlassNavBar({super.key, required this.items});

  static const double height = 64;
  static const double margin = 12;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(margin, 0, margin, margin),
        child: FrostedSurface(
          radius: 22,
          blur: 14,
          opacity: 0.78,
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
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            curve: Curves.easeOut,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: item.selected
                                  ? colorScheme.primary.withValues(alpha: 0.14)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              item.icon,
                              size: 22,
                              color: item.selected
                                  ? colorScheme.primary
                                  : colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 3),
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
    );
  }
}

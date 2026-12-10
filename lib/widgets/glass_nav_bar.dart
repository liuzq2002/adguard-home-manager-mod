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

/// 液态玻璃底栏：整条胶囊就是一个大透镜（背景放大 + 模糊 + 流动高光）。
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

    final content = SizedBox(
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
                        fontWeight:
                            item.selected ? FontWeight.w600 : FontWeight.w400,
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
    );

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(margin, 0, margin, margin),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: dark ? 0.22 : 0.06),
                blurRadius: 18,
                spreadRadius: -4,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final itemWidth = constraints.maxWidth / items.length;
                final selectedIndex =
                    items.indexWhere((i) => i.selected).clamp(0, items.length - 1);
                const lensSize = 54.0;
                return Stack(
                  children: [
                    Positioned.fill(
                      child: _GlassLayer(dark: dark, radius: radius),
                    ),
                    // 透镜跟随页签移动（与页面切换同一时长，视觉同步）
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                      left: itemWidth * (selectedIndex + 0.5) - lensSize / 2,
                      top: (height - lensSize) / 2,
                      width: lensSize,
                      height: lensSize,
                      child: const IgnorePointer(child: _NavLens()),
                    ),
                    content,
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// 整条底栏的玻璃底：背景放大 + 模糊 + 缓慢流动的镜面高光。
class _GlassLayer extends StatefulWidget {
  final bool dark;
  final double radius;

  const _GlassLayer({required this.dark, required this.radius});

  @override
  State<_GlassLayer> createState() => _GlassLayerState();
}

class _GlassLayerState extends State<_GlassLayer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 9),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = widget.dark;
    final radius = widget.radius;
    final colorScheme = Theme.of(context).colorScheme;

    return RepaintBoundary(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: LayoutBuilder(
          builder: (context, constraints) {
            const sx = 1.10;
            const sy = 1.22;
            final zoom = Matrix4.identity()
              ..translate(
                -(sx - 1) * constraints.maxWidth / 2,
                -(sy - 1) * constraints.maxHeight / 2,
              )
              ..scale(sx, sy);
            return BackdropFilter(
              filter: ImageFilter.compose(
                outer: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
                inner: ImageFilter.matrix(zoom.storage),
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: dark
                        ? [
                            colorScheme.surface.withValues(alpha: 0.22),
                            colorScheme.surface.withValues(alpha: 0.10),
                          ]
                        : [
                            Colors.white.withValues(alpha: 0.20),
                            Colors.white.withValues(alpha: 0.08),
                          ],
                  ),
                ),
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) => CustomPaint(
                    painter: _SpecularPainter(
                      dark: dark,
                      radius: radius,
                      progress: _controller.value,
                    ),
                    child: const SizedBox.expand(),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _SpecularPainter extends CustomPainter {
  final bool dark;
  final double radius;
  final double progress;

  _SpecularPainter({
    required this.dark,
    required this.radius,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Radius.circular(radius),
    );

    canvas.save();
    canvas.clipRRect(rect);

    // 流动的斜向高光
    final shift = progress * 2 - 0.5;
    final specular = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: dark ? 0.10 : 0.30),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(
        Rect.fromLTWH(-size.width * shift, 0, size.width, size.height),
      );
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), specular);

    // 左上角环境光
    final ambient = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.85, -0.9),
        radius: 1.1,
        colors: [
          const Color(0xFF7FB2FF).withValues(alpha: dark ? 0.10 : 0.18),
          Colors.transparent,
        ],
      ).createShader(rect.outerRect);
    canvas.drawRect(rect.outerRect, ambient);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SpecularPainter old) =>
      old.progress != progress || old.dark != dark;
}

/// 页签上的凸透镜：放大 + 轻微模糊，无彩色描边。
class _NavLens extends StatelessWidget {
  const _NavLens();

  @override
  Widget build(BuildContext context) {
    return ClipOval(
      child: BackdropFilter(
        filter: ImageFilter.compose(
          outer: ImageFilter.blur(sigmaX: 4, sigmaY: 4),
          inner: ImageFilter.matrix(
            (Matrix4.identity()..scale(1.30, 1.30)).storage,
          ),
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: 0.05),
          ),
        ),
      ),
    );
  }
}

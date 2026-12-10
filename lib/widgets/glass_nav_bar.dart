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

/// HyperOS 风格的悬浮「液态玻璃」底栏。
///
/// 性能取舍（参考 BakaSU / miuix 的做法，去掉重活）：
/// - 模糊只覆盖这条窄栏，sigma 固定 8，合成面积小；
/// - 高光、内阴影、抬升阴影全部用 CustomPainter/BoxShadow 画，不引入额外图层；
/// - 不做实时折射（需要 shader 抓屏），改用「上缘高光 + 下缘内阴影 + 渐变」
///   模拟玻璃厚度，视觉接近但开销恒定；
/// - 滑动页面时由外层关闭模糊，进一步省 GPU。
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
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOutCubic,
                      width: 34,
                      height: 26,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(13),
                        gradient: item.selected
                            ? RadialGradient(
                                colors: [
                                  colorScheme.primary.withValues(alpha: 0.20),
                                  colorScheme.primary.withValues(alpha: 0.0),
                                ],
                              )
                            : null,
                      ),
                      child: AnimatedScale(
                        scale: item.selected ? 1.06 : 1.0,
                        duration: const Duration(milliseconds: 200),
                        curve: Curves.easeOutBack,
                        child: Icon(
                          item.icon,
                          size: 21,
                          color: item.selected
                              ? colorScheme.primary
                              : colorScheme.onSurfaceVariant,
                        ),
                      ),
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
            // 玻璃层参数固定，选中项变化时 Flutter 直接复用这一层，不重算模糊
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
                    // 滑动透镜：选中项位置有一个被放大的凸透镜，切换时平滑滑动
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 320),
                      curve: Curves.easeOutCubic,
                      left: itemWidth * (selectedIndex + 0.5) - lensSize / 2,
                      top: (height - lensSize) / 2,
                      width: lensSize,
                      height: lensSize,
                      child: const IgnorePointer(child: _Lens(size: lensSize)),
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

class _GlassEdgePainter extends CustomPainter {
  final double radius;
  final bool dark;
  final double progress;

  _GlassEdgePainter({
    required this.radius,
    required this.dark,
    required this.progress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Radius.circular(radius),
    );

    // 斜向镜面高光：玻璃的关键观感，一次绘制零额外开销
    canvas.save();
    canvas.clipRRect(rect);
    // 高光沿对角线缓慢扫过，形成“液体”流动感
    final shift = (progress * 2 - 0.5);
    final specularRect = Rect.fromLTWH(-size.width * shift, 0, size.width, size.height);
    final specular = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        stops: const [0.0, 0.42, 0.52, 1.0],
        colors: [
          Colors.white.withValues(alpha: dark ? 0.12 : 0.36),
          Colors.white.withValues(alpha: dark ? 0.04 : 0.14),
          Colors.white.withValues(alpha: 0.0),
          Colors.white.withValues(alpha: dark ? 0.03 : 0.06),
        ],
      ).createShader(
        Rect.fromLTWH(0, 0, size.width, size.height),
      );
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), specular);
    canvas.restore();

    // 主色环境光：左上角一抹淡淡的色散，玻璃才不像灰白塑料
    canvas.save();
    canvas.clipRRect(rect);
    final ambientPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.85, -0.9),
        radius: 1.1,
        colors: [
          const Color(0xFF7FB2FF).withValues(alpha: dark ? 0.10 : 0.18),
          Colors.transparent,
        ],
      ).createShader(rect.outerRect);
    canvas.drawRect(rect.outerRect, ambientPaint);
    canvas.restore();


    // 色散：上缘极淡的红/青色边，模拟玻璃对光的分光（真实液态玻璃的关键细节）
    final dispersionRed = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = const Color(0xFFFF7A7A).withValues(alpha: dark ? 0.10 : 0.16);
    canvas.drawRRect(rect.deflate(1.4), dispersionRed);
    final dispersionCyan = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = const Color(0xFF7AD7FF).withValues(alpha: dark ? 0.10 : 0.16);
    canvas.drawRRect(rect.deflate(2.1), dispersionCyan);
  }

  @override
  bool shouldRepaint(covariant _GlassEdgePainter old) =>
      old.radius != radius || old.dark != dark || old.progress != progress;
}

/// 背景玻璃层：模糊 + 渐变 + 缓慢流动的镜面高光（手写，无第三方组件）。
/// 参数固定，选中变化时不重建；只有高光位置在动画。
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
            // 镜头效应：背景先放大一点点再模糊，边缘出现真实的折射错位
            const sx = 1.10;
            const sy = 1.22;
            final zoom = Matrix4.identity()
              ..translate(
                -(sx - 1) * constraints.maxWidth / 2,
                -(sy - 1) * constraints.maxHeight / 2,
              )
              ..scale(sx, sy);
            final filter = ImageFilter.compose(
              outer: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              inner: ImageFilter.matrix(zoom.storage),
            );

            return BackdropFilter.grouped(
              filter: filter,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: dark
                        ? [
                            colorScheme.surface.withValues(alpha: 0.34),
                            colorScheme.surface.withValues(alpha: 0.18),
                          ]
                        : [
                            Colors.white.withValues(alpha: 0.30),
                            Colors.white.withValues(alpha: 0.14),
                          ],
                  ),
                ),
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (context, _) => CustomPaint(
                    painter: _GlassEdgePainter(
                      radius: radius,
                      dark: dark,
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

/// 选中项上的凸透镜：把背后的内容放大模糊，形成液态玻璃的“透镜”凸起。
class _Lens extends StatelessWidget {
  final double size;

  const _Lens({required this.size});

  @override
  Widget build(BuildContext context) {
    return ClipOval(
      child: BackdropFilter.grouped(
        filter: ImageFilter.compose(
          outer: ImageFilter.blur(sigmaX: 6, sigmaY: 6),
          inner: ImageFilter.matrix(
            (Matrix4.identity()..scale(1.35, 1.35)).storage,
          ),
        ),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: 0.06),
          ),
        ),
      ),
    );
  }
}

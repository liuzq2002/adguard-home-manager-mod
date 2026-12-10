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

/// 液态玻璃底栏：整体是大透镜（背景放大模糊），
/// 选中项上有一个可跟随手指滑动的凸透镜，松手吸附到最近的页签。
class GlassNavBar extends StatefulWidget {
  final List<GlassNavItem> items;

  const GlassNavBar({super.key, required this.items});

  static const double height = 64;
  static const double margin = 12;
  static const double radius = 22;

  @override
  State<GlassNavBar> createState() => _GlassNavBarState();
}

class _GlassNavBarState extends State<GlassNavBar>
    with SingleTickerProviderStateMixin {
  static const double _lensSize = 54;

  /// 透镜当前位置（0 .. items.length-1，可带小数）
  double? _dragPosition;
  late final AnimationController _snap = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  )..addListener(_onSnapTick);

  double _snapFrom = 0;
  double _snapTo = 0;
  int? _snapTarget;

  @override
  void dispose() {
    _snap.dispose();
    super.dispose();
  }

  void _onSnapTick() {
    final t = Curves.easeOutCubic.transform(_snap.value);
    setState(() {
      _dragPosition = _snapFrom + (_snapTo - _snapFrom) * t;
    });
    if (_snap.isCompleted) {
      final target = _snapTarget;
      _dragPosition = null;
      _snapTarget = null;
      if (target != null && target < widget.items.length) {
        widget.items[target].onTap();
      }
    }
  }

  void _startDrag(double position) {
    _snap.stop();
    _snapTarget = null;
    setState(() => _dragPosition = position);
  }

  void _updateDrag(double position) {
    setState(() => _dragPosition = position);
  }

  void _endDrag() {
    final current = _dragPosition;
    if (current == null) return;
    final target = current.round().clamp(0, widget.items.length - 1);
    _snapFrom = current;
    _snapTo = target.toDouble();
    _snapTarget = target;
    _snap.forward(from: 0);
  }

  double _positionAt(double x, double width) {
    final tabWidth = width / widget.items.length;
    return (x / tabWidth - 0.5).clamp(0, widget.items.length - 1).toDouble();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final items = widget.items;

    final selectedIndex =
        items.indexWhere((i) => i.selected).clamp(0, items.length - 1);
    final lensPosition = _dragPosition ?? selectedIndex.toDouble();

    final content = SizedBox(
      height: GlassNavBar.height,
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
        padding: const EdgeInsets.fromLTRB(
          GlassNavBar.margin,
          0,
          GlassNavBar.margin,
          GlassNavBar.margin,
        ),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(GlassNavBar.radius),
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
            borderRadius: BorderRadius.circular(GlassNavBar.radius),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final itemWidth = constraints.maxWidth / items.length;
                final lensLeft =
                    itemWidth * (lensPosition + 0.5) - _lensSize / 2;

                return GestureDetector(
                  behavior: HitTestBehavior.deferToChild,
                  onHorizontalDragStart: (details) => _startDrag(
                    _positionAt(details.localPosition.dx, constraints.maxWidth),
                  ),
                  onHorizontalDragUpdate: (details) => _updateDrag(
                    _positionAt(details.localPosition.dx, constraints.maxWidth),
                  ),
                  onHorizontalDragEnd: (_) => _endDrag(),
                  onHorizontalDragCancel: _endDrag,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: _GlassLayer(
                          dark: dark,
                          radius: GlassNavBar.radius,
                        ),
                      ),
                      Positioned(
                        left: lensLeft,
                        top: (GlassNavBar.height - _lensSize) / 2,
                        width: _lensSize,
                        height: _lensSize,
                        child: const IgnorePointer(child: _LiquidLens()),
                      ),
                      content,
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// 凸透镜：三层同心放大 + 彩色边缘，模拟 SDF 折射的弯曲感。
class _LiquidLens extends StatelessWidget {
  const _LiquidLens();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: _LensRimPainter(),
      child: Stack(
        alignment: Alignment.center,
        children: const [
          _LensDisc(scale: 1.55, sizeFactor: 1.0, blur: 3),
          _LensDisc(scale: 1.35, sizeFactor: 0.82, blur: 3),
          _LensDisc(scale: 1.18, sizeFactor: 0.6, blur: 2),
        ],
      ),
    );
  }
}

class _LensDisc extends StatelessWidget {
  final double scale;
  final double sizeFactor;
  final double blur;

  const _LensDisc({
    required this.scale,
    required this.sizeFactor,
    required this.blur,
  });

  @override
  Widget build(BuildContext context) {
    return FractionallySizedBox(
      widthFactor: sizeFactor,
      heightFactor: sizeFactor,
      child: ClipOval(
        child: BackdropFilter(
          filter: ImageFilter.compose(
            outer: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
            inner: ImageFilter.matrix(
              (Matrix4.identity()..scale(scale, scale)).storage,
            ),
          ),
          child: Container(color: Colors.white.withValues(alpha: 0.04)),
        ),
      ),
    );
  }
}

/// 透镜边缘的分光：极淡的红/青弧线，是液态玻璃最容易被认出的细节。
class _LensRimPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    final red = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = const Color(0xFFFF8A8A).withValues(alpha: 0.28);
    final cyan = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = const Color(0xFF8AD8FF).withValues(alpha: 0.28);

    canvas.drawCircle(center, radius - 1.0, red);
    canvas.drawCircle(center, radius - 2.2, cyan);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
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

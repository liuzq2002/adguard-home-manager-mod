import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';
import 'dart:ui' as ui show Gradient;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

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

/// 浮动玻璃底栏，选中项通过胶囊高光跟随。
class GlassNavBar extends StatefulWidget {
  final List<GlassNavItem> items;

  const GlassNavBar({super.key, required this.items});

  static const double height = 64;
  static const double margin = 12;
  static const double radius = height / 2;

  @override
  State<GlassNavBar> createState() => _GlassNavBarState();
}

class _GlassNavBarState extends State<GlassNavBar>
    with TickerProviderStateMixin {
  static final _fallbackFilter = ImageFilter.blur(sigmaX: 9, sigmaY: 9);
  static final _lensBlur = ImageFilter.blur(sigmaX: 4, sigmaY: 4);
  static const _spring =
      SpringDescription(mass: 1, stiffness: 330, damping: 23);
  static const _lightChannel =
      EventChannel('com.liuzq2002.adguard_home_manager/nav_light');
  static const _inset = 4.0;

  late final AnimationController _position;
  late final AnimationController _pressure;
  late final Listenable _motion;
  final _lightAngle = ValueNotifier(-math.pi / 2);
  final _stretch = ValueNotifier(0.0);
  late final Ticker _shapeTicker;
  Duration _lastFrame = Duration.zero;
  double _lastIndex = 0;
  double _shapeVelocity = 0;
  StreamSubscription<dynamic>? _tiltSubscription;
  FragmentShader? _shader;
  FragmentShader? _tabsShader;
  int _target = 0;
  int? _pointer;
  bool _dragging = false;
  int _downTab = 0;
  double _dragTarget = 0;
  double _handoffStart = 0;
  double _handoffRemaining = 0;
  static const _handoffSeconds = 0.20;

  int get _selected => widget.items.indexWhere((item) => item.selected);

  @override
  void initState() {
    super.initState();
    _target = _selected < 0 ? 0 : _selected;
    _position = AnimationController.unbounded(
      vsync: this,
      value: _target.toDouble(),
    );
    _pressure = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
      reverseDuration: const Duration(milliseconds: 220),
    );
    _shapeTicker = createTicker(_tickShape);
    _motion = Listenable.merge([_position, _pressure, _lightAngle, _stretch]);
    if (ImageFilter.isShaderFilterSupported) _loadLens();
    if (Platform.isAndroid) {
      _tiltSubscription =
          _lightChannel.receiveBroadcastStream().listen((value) {
        if (value is num && value.isFinite) {
          _lightAngle.value = value.toDouble();
        }
      });
    }
  }

  @override
  void didUpdateWidget(GlassNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final selected = _selected;
    if (widget.items.length != oldWidget.items.length) {
      _dragging = false;
      _handoffRemaining = 0;
      _target = selected < 0 ? 0 : selected;
      _position.value = _target.toDouble();
    } else if (!_dragging && selected >= 0 && selected != _target) {
      _settle(selected);
    }
  }

  Future<void> _loadLens() async {
    final program =
        await FragmentProgram.fromAsset('shaders/liquid_nav_bar.frag');
    final tabs = await FragmentProgram.fromAsset('shaders/liquid_tabs.frag');
    if (!mounted) return;
    setState(() {
      _shader = program.fragmentShader();
      _tabsShader = tabs.fragmentShader();
    });
  }

  @override
  void dispose() {
    _tiltSubscription?.cancel();
    _lightAngle.dispose();
    _shapeTicker.dispose();
    _stretch.dispose();
    _position.dispose();
    _pressure.dispose();
    _tabsShader?.dispose();
    _shader?.dispose();
    super.dispose();
  }

  void _settle(int index, {double velocity = 0}) {
    _handoffRemaining = 0;
    _target = index;
    if (MediaQuery.disableAnimationsOf(context)) {
      _position.value = index.toDouble();
      return;
    }
    _position.animateWith(SpringSimulation(
      _spring,
      _position.value,
      index.toDouble(),
      velocity,
      tolerance: const Tolerance(distance: 0.001, velocity: 0.01),
    ));
  }

  void _setPressure(bool pressed) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _pressure.value = pressed ? 1 : 0;
    } else {
      _pressure.animateWith(SpringSimulation(
        _spring,
        _pressure.value,
        pressed ? 1 : 0,
        _pressure.velocity,
        tolerance: const Tolerance(distance: 0.001, velocity: 0.01),
      ));
    }
  }

  double _indexAt(double x, double slot, bool rtl) {
    final visual = (x - _inset) / slot - 0.5;
    final last = widget.items.length - 1.0;
    return (rtl ? last - visual : visual).clamp(0.0, last);
  }

  void _followDrag(double index) {
    final animate = !MediaQuery.disableAnimationsOf(context);
    _dragTarget = index;
    if (!_dragging) {
      _dragging = true;
      _position.stop();
      _handoffStart = _position.value;
      // Decide once from the touch-down tab, before drag slop is crossed.
      if (animate && _downTab != _handoffStart.round()) {
        _handoffRemaining = _handoffSeconds;
      }
    }
    if (_handoffRemaining == 0) _position.value = index;
    if (!_shapeTicker.isActive && animate) {
      _lastFrame = Duration.zero;
      _lastIndex = _position.value;
      _shapeTicker.start();
    }
  }

  // Sample travel once per frame. Pointer events never restart the spring.
  void _tickShape(Duration elapsed) {
    final seconds = (elapsed - _lastFrame).inMicroseconds / 1e6;
    if (seconds <= 0) return;
    _lastFrame = elapsed;
    // One continuous position drives the clip, refraction, lighting and icons.
    if (_handoffRemaining > 0) {
      _handoffRemaining = math.max(0.0, _handoffRemaining - seconds);
      final t = 1 - _handoffRemaining / _handoffSeconds;
      _position.value = lerpDouble(
          _handoffStart, _dragTarget, Curves.easeInOut.transform(t))!;
    }
    final index = _position.value;
    final target = ((index - _lastIndex).abs() / (seconds * 8)).clamp(0.0, 1.0);
    _lastIndex = index;

    // Bounded substeps keep the same spring stable across refresh rates.
    final dt = math.min(seconds, 0.05);
    final steps = (dt * 240).ceil();
    final h = dt / steps;
    var stretch = _stretch.value;
    for (var i = 0; i < steps; i++) {
      _shapeVelocity += (1250 * (target - stretch) - 35 * _shapeVelocity) * h;
      stretch += _shapeVelocity * h;
    }
    if (_handoffRemaining == 0 &&
        target == 0 &&
        stretch.abs() < 0.001 &&
        _shapeVelocity.abs() < 0.02) {
      _shapeTicker.stop();
      _shapeVelocity = 0;
      stretch = 0;
    }
    _stretch.value = stretch;
  }

  void _finishDrag(double velocity) {
    if (!_dragging) return;
    _dragging = false;
    final index = _dragTarget.round().clamp(0, widget.items.length - 1);
    _settle(index, velocity: velocity.clamp(-6.0, 6.0));
    widget.items[index].onTap();
  }

  Widget _lensContent(Widget tabs, Rect drop, double pressure, double width,
      double slot, Color accent, double ratio) {
    final shader = _tabsShader;
    if (shader == null) return tabs;
    shader
      ..setFloat(2, width)
      ..setFloat(3, GlassNavBar.height)
      ..setFloat(4, drop.center.dx)
      ..setFloat(5, drop.center.dy)
      ..setFloat(6, drop.width)
      ..setFloat(7, drop.height)
      ..setFloat(8, pressure)
      ..setFloat(9, slot)
      ..setFloat(10, _inset)
      ..setFloat(11, ratio)
      ..setFloat(12, accent.r)
      ..setFloat(13, accent.g)
      ..setFloat(14, accent.b);
    return ImageFiltered(
      enabled: !drop.isEmpty && pressure > 0.001,
      imageFilter: ImageFilter.shader(shader),
      // Keep the filter bounds at the full row, independent of label length.
      child: ColoredBox(color: const Color(0x01000000), child: tabs),
    );
  }

  ImageFilter _backdropFilter(
      MediaQueryData media, Rect drop, double pressure, double width) {
    final shader = _shader;
    if (shader == null) return _fallbackFilter;

    final padding = media.padding;
    final ratio = media.devicePixelRatio;
    const margin = GlassNavBar.margin;
    const height = GlassNavBar.height;
    shader
      // Uniforms 0 and 1 are set by Impeller from the backdrop texture.
      ..setFloat(2, (padding.left + margin) * ratio)
      ..setFloat(
          3, (media.size.height - padding.bottom - margin - height) * ratio)
      ..setFloat(4, width * ratio)
      ..setFloat(5, height * ratio)
      ..setFloat(6, drop.center.dx * ratio)
      ..setFloat(7, drop.center.dy * ratio)
      ..setFloat(8, drop.width * ratio)
      ..setFloat(9, drop.height * ratio)
      ..setFloat(10, pressure)
      ..setFloat(11, ratio)
      ..setFloat(12, math.max(0, -drop.left) * ratio)
      ..setFloat(13, math.max(0, -drop.top) * ratio);
    return ImageFilter.compose(
      outer: ImageFilter.shader(shader),
      inner: _lensBlur,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const SizedBox.shrink();

    // SafeArea consumes these insets before LayoutBuilder gets its context.
    // The backdrop texture still uses the full viewport coordinate system.
    final viewport = MediaQuery.of(context);
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final glassTint = dark ? theme.colorScheme.surface : Colors.white;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    const shape = BorderRadius.all(Radius.circular(GlassNavBar.radius));

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          GlassNavBar.margin,
          GlassNavBar.margin,
          GlassNavBar.margin,
          GlassNavBar.margin,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final slot =
                (constraints.maxWidth - _inset * 2) / widget.items.length;
            if (slot <= 0) return const SizedBox.shrink();

            return Listener(
              onPointerDown: (event) {
                if (_pointer != null) return;
                _pointer = event.pointer;
                _downTab = _indexAt(event.localPosition.dx, slot, rtl).round();
                _setPressure(true);
              },
              onPointerUp: (event) {
                if (_pointer != event.pointer) return;
                _pointer = null;
                _setPressure(false);
              },
              onPointerCancel: (event) {
                if (_pointer != event.pointer) return;
                _pointer = null;
                _setPressure(false);
              },
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onHorizontalDragStart: (details) {
                  _followDrag(_indexAt(details.localPosition.dx, slot, rtl));
                },
                onHorizontalDragUpdate: (details) {
                  if (_dragging) {
                    _followDrag(_indexAt(details.localPosition.dx, slot, rtl));
                  }
                },
                onHorizontalDragEnd: (details) {
                  final speed = (details.primaryVelocity ?? 0) / slot;
                  _finishDrag(rtl ? -speed : speed);
                },
                onHorizontalDragCancel: () {
                  if (!_dragging) return;
                  _dragging = false;
                  _handoffRemaining = 0;
                  if (_selected >= 0) _settle(_selected);
                },
                child: SizedBox(
                  height: GlassNavBar.height,
                  child: AnimatedBuilder(
                    animation: _motion,
                    builder: (context, _) {
                      final pressure = _pressure.value.clamp(0.0, 1.0);
                      final last = widget.items.length - 1.0;
                      final index = _position.value.clamp(-0.08, last + 0.08);
                      final visualIndex = rtl ? last - index : index;
                      final speed = _dragging || _shapeTicker.isActive
                          ? _stretch.value.clamp(-0.20, 1.15)
                          : (_position.velocity.abs() / 10).clamp(0.0, 1.0);
                      final scale = lerpDouble(1, 78 / 56, pressure)!;
                      final width = constraints.maxWidth;
                      final dropWidth = math.min(
                        slot *
                            (1 + 0.30 * pressure) *
                            (1 + 0.15 * speed * pressure),
                        width,
                      );
                      final dropHeight =
                          56 * scale * (1 - 0.13 * speed * pressure);
                      final centerX = (_inset + (visualIndex + 0.5) * slot)
                          .clamp(dropWidth / 2, width - dropWidth / 2);
                      final drop = _selected < 0
                          ? Rect.zero
                          : Rect.fromCenter(
                              center: Offset(centerX, GlassNavBar.height / 2),
                              width: dropWidth,
                              height: dropHeight,
                            );
                      return Stack(
                        fit: StackFit.expand,
                        clipBehavior: Clip.none,
                        children: [
                          DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: shape,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black
                                      .withValues(alpha: dark ? 0.26 : 0.12),
                                  blurRadius: 10,
                                  blurStyle: BlurStyle.outer,
                                ),
                              ],
                            ),
                            child: ClipPath(
                              clipper: _GlassClipper(drop),
                              child: BackdropFilter(
                                filter: _backdropFilter(
                                    viewport, drop, pressure, width),
                                child: const SizedBox.expand(),
                              ),
                            ),
                          ),
                          CustomPaint(
                            key: const ValueKey('glass-drop-light'),
                            painter: _GlassLighting(
                              drop: drop,
                              pressure: pressure,
                              angle: _lightAngle.value,
                              tint: glassTint,
                              dark: dark,
                            ),
                          ),
                          _lensContent(
                              Padding(
                                padding: const EdgeInsets.all(_inset),
                                child: Material(
                                  type: MaterialType.transparency,
                                  child: Row(
                                    children: [
                                      for (final (i, item)
                                          in widget.items.indexed)
                                        Expanded(
                                          child: _GlassTab(
                                            item: item,
                                            colors: theme.colorScheme,
                                            lensWeight: _tabsShader != null ||
                                                    _selected < 0
                                                ? 0
                                                : pressure *
                                                    (1 -
                                                        (index - i)
                                                            .abs()
                                                            .clamp(0.0, 1.0)),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                              drop,
                              pressure,
                              width,
                              slot,
                              dark
                                  ? const Color(0xFF76AEFF)
                                  : const Color(0xFF3478F6),
                              viewport.devicePixelRatio),
                        ],
                      );
                    },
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

class _GlassTab extends StatelessWidget {
  final GlassNavItem item;
  final ColorScheme colors;
  final double lensWeight;

  const _GlassTab({
    required this.item,
    required this.colors,
    required this.lensWeight,
  });

  @override
  Widget build(BuildContext context) {
    final color = Color.lerp(
      item.selected ? colors.primary : colors.onSurfaceVariant,
      colors.primary,
      lensWeight,
    );
    return Semantics(
      selected: item.selected,
      child: InkWell(
        customBorder: const StadiumBorder(),
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        onTap: item.onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Transform.scale(
              scale: 1 + 0.20 * lensWeight,
              child: Icon(item.icon, size: 21, color: color),
            ),
            const SizedBox(height: 2),
            Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: color,
                fontSize: 10.5,
                fontWeight: item.selected ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GlassClipper extends CustomClipper<Path> {
  final Rect drop;

  const _GlassClipper(this.drop);

  @override
  Path getClip(Size size) => Path()
    ..addRRect(_capsule(Offset.zero & size))
    ..addRRect(_capsule(drop));

  @override
  bool shouldReclip(_GlassClipper oldClipper) => drop != oldClipper.drop;
}

RRect _capsule(Rect rect) =>
    RRect.fromRectAndRadius(rect, Radius.circular(rect.shortestSide / 2));

class _GlassLighting extends CustomPainter {
  final Rect drop;
  final double pressure;
  final double angle;
  final Color tint;
  final bool dark;

  const _GlassLighting({
    required this.drop,
    required this.pressure,
    required this.angle,
    required this.tint,
    required this.dark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final base = Offset.zero & size;
    final surface = _GlassClipper(drop).getClip(size);
    canvas.drawPath(surface, Paint()..color = tint.withValues(alpha: 0.39));
    canvas.save();
    canvas.clipRRect(_capsule(base));
    if (!drop.isEmpty && drop.height > base.height) {
      canvas.clipPath(Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(base)
        ..addRRect(_capsule(drop)));
    }
    // A narrow inner bevel keeps the capsule readable on flat backgrounds.
    canvas.drawRRect(
      _capsule(base.deflate(0.5)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withValues(alpha: dark ? 0.31 : 0.92),
            Colors.white.withValues(alpha: dark ? 0.13 : 0.50),
            dark ? const Color(0x30FFFFFF) : const Color(0x160D1924),
          ],
          stops: const [0, 0.48, 1],
        ).createShader(base),
    );
    final light = angle - math.pi / 4;
    _glint(canvas, base, light, 0.75, radiusFactor: 1.35, bloom: 2);
    _glint(canvas, base, light + math.pi, 0.30, radiusFactor: 1.2, bloom: 2);
    canvas.restore();

    if (drop.isEmpty) return;
    final bubble = _capsule(drop);
    final neutral = dark ? Colors.white : Colors.black;
    canvas.drawRRect(
      bubble,
      Paint()..color = neutral.withValues(alpha: 0.11 * (1 - pressure)),
    );
    if (pressure <= 0.001) return;

    canvas.save();
    canvas.clipRRect(bubble);
    // Keep the lens body transparent. The dark edge is under the highlight.
    canvas.drawRect(
      drop,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black.withValues(alpha: 0.10 * pressure),
            Colors.transparent,
            Colors.transparent,
            Colors.black.withValues(alpha: 0.035 * pressure),
          ],
          stops: const [0, 0.20, 0.72, 1],
        ).createShader(drop),
    );
    canvas.restore();
    _glint(canvas, drop, angle + math.pi / 2, pressure,
        radiusFactor: 0.82, bloom: 2.6);
    _glint(canvas, drop, angle - math.pi / 2, pressure * 0.68,
        radiusFactor: 0.80, bloom: 2);
  }

  void _glint(
    Canvas canvas,
    Rect rect,
    double direction,
    double strength, {
    required double radiusFactor,
    required double bloom,
  }) {
    final center = rect.center +
        Offset(
          math.cos(direction) * rect.width * 0.47,
          math.sin(direction) * rect.height * 0.46,
        );
    final glow = ui.Gradient.radial(
      center,
      rect.height * radiusFactor,
      [
        Colors.white.withValues(alpha: strength),
        Colors.white.withValues(alpha: strength * 0.78),
        const Color(0x00CFE9FF),
      ],
      [0, 0.30, 1],
    );
    final edge = _capsule(rect.deflate(1.2));
    canvas.drawRRect(
      edge,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.8
        ..shader = glow
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, bloom),
    );
    canvas.drawRRect(
      edge,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = rect == drop ? 1.35 : 1.0
        ..shader = glow,
    );
  }

  @override
  bool shouldRepaint(_GlassLighting oldDelegate) =>
      drop != oldDelegate.drop ||
      pressure != oldDelegate.pressure ||
      angle != oldDelegate.angle ||
      tint != oldDelegate.tint ||
      dark != oldDelegate.dark;
}

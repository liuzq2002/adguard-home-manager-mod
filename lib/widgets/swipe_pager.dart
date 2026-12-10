import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

/// 预构建型分页容器（参考 BakaSU）：
/// 页面常驻元素树，切换时不再现场 build；拖动只重建轻量的位移动画层。
class SwipePager extends StatefulWidget {
  final List<Widget> children;
  final int index;
  final ValueChanged<int> onIndexChanged;

  const SwipePager({
    super.key,
    required this.children,
    required this.index,
    required this.onIndexChanged,
  });

  @override
  State<SwipePager> createState() => _SwipePagerState();
}

class _SwipePagerState extends State<SwipePager>
    with SingleTickerProviderStateMixin {
  /// 当前位置，用 ValueNotifier 避免拖动时 setState 重建整棵树
  final ValueNotifier<double> _pos = ValueNotifier<double>(0);
  late AnimationController _anim;
  double _width = 1;
  bool _dragging = false;

  @override
  void initState() {
    super.initState();
    _pos.value = widget.index.toDouble();
    _anim = AnimationController.unbounded(vsync: this)
      ..addListener(() {
        final maxPos = (widget.children.length - 1).toDouble();
        _pos.value = _anim.value.clamp(0.0, maxPos);
      });
  }

  @override
  void didUpdateWidget(covariant SwipePager old) {
    super.didUpdateWidget(old);
    if (!_dragging && (_pos.value - widget.index).abs() > 0.001) {
      _animateTo(widget.index.toDouble());
    }
  }

  /// 用弹簧模拟吸附：初速度取手指离手速度，减速自然、没有固定"猛吸"
  void _animateTo(double target, {double velocityPages = 0}) {
    _anim.animateWith(
      SpringSimulation(
        const SpringDescription(mass: 1, stiffness: 115, damping: 24),
        _pos.value,
        target,
        velocityPages,
      ),
    );
  }

  @override
  void dispose() {
    _anim.dispose();
    _pos.dispose();
    super.dispose();
  }

  void _onDragUpdate(double dx, double width) {
    final maxPos = (widget.children.length - 1).toDouble();
    _pos.value = (_pos.value - dx / width).clamp(0.0, maxPos);
  }

  /// 松手：速度够快就顺方向翻页，否则按 25% 位移阈值判定
  void _onDragEnd(double velocity, double width) {
    final maxPos = widget.children.length - 1;
    final current = _pos.value;
    var target = current.round();

    if (velocity.abs() > 350) {
      target = velocity < 0 ? current.ceil() : current.floor();
    } else {
      final delta = current - current.round();
      if (delta > 0.25) target = current.ceil();
      if (delta < -0.25) target = current.floor();
    }

    target = target.clamp(0, maxPos);
    _animateTo(
      target.toDouble(),
      velocityPages: -velocity / (_width <= 0 ? 1 : _width),
    );
    if (target != widget.index) widget.onIndexChanged(target);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        _width = width;
        return GestureDetector(
          behavior: HitTestBehavior.deferToChild,
          onHorizontalDragStart: (_) {
            _dragging = true;
            _anim.stop();
          },
          onHorizontalDragUpdate: (d) => _onDragUpdate(d.delta.dx, width),
          onHorizontalDragEnd: (d) {
            _dragging = false;
            _onDragEnd(d.velocity.pixelsPerSecond.dx, width);
          },
          onHorizontalDragCancel: () {
            _dragging = false;
            _onDragEnd(0, width);
          },
          child: ValueListenableBuilder<double>(
            valueListenable: _pos,
            builder: (context, pos, _) {
              return Stack(
                children: [
                  for (var i = 0; i < widget.children.length; i++)
                    Positioned.fill(
                      child: Offstage(
                        offstage: (i - pos).abs() >= 1.0,
                        child: Transform.translate(
                          offset: Offset((i - pos) * width, 0),
                          // 相邻页轻微淡出，滑动时更像同一页在过渡而不是两张并排
                          child: Opacity(
                            opacity: (1 - (i - pos).abs() * 0.25).clamp(0.6, 1.0),
                            child: IgnorePointer(
                              ignoring: (i - pos).abs() > 0.01,
                              child: widget.children[i],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        );
      },
    );
  }
}

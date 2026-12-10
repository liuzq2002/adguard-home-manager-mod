import 'package:flutter/material.dart';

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
  double _animFrom = 0;
  double _animTo = 0;
  bool _dragging = false;

  @override
  void initState() {
    super.initState();
    _pos.value = widget.index.toDouble();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    )..addListener(_tick);
  }

  @override
  void didUpdateWidget(covariant SwipePager old) {
    super.didUpdateWidget(old);
    if (!_dragging && (_pos.value - widget.index).abs() > 0.001) {
      _animateTo(widget.index.toDouble());
    }
  }

  void _tick() {
    final t = Curves.easeOutCubic.transform(_anim.value);
    _pos.value = _animFrom + (_animTo - _animFrom) * t;
  }

  void _animateTo(double target) {
    final distance = (target - _pos.value).abs();
    // 时长随剩余距离变化：近距离快速收尾、远距离稍慢，避免"猛吸"感
    _anim.duration = Duration(
      milliseconds: (150 + 200 * distance).round().clamp(120, 380),
    );
    _animFrom = _pos.value;
    _animTo = target;
    _anim.forward(from: 0);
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
    _animateTo(target.toDouble());
    if (target != widget.index) widget.onIndexChanged(target);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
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
                          child: IgnorePointer(
                            ignoring: (i - pos).abs() > 0.01,
                            child: widget.children[i],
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

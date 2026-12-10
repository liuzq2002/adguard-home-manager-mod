import 'package:flutter/material.dart';

/// 预构建型分页容器（参考 BakaSU 的做法）：
/// 所有页面常驻元素树，只绘制当前页和拖动中的相邻页，
/// 切换时不再现场 build，滑动更跟手；空白页不绘制、不参与命中。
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
  double _pos = 0;
  AnimationController? _anim;
  double _animFrom = 0;
  double _animTo = 0;
  bool _dragging = false;

  @override
  void initState() {
    super.initState();
    _pos = widget.index.toDouble();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    )..addListener(_tick);
  }

  @override
  void didUpdateWidget(covariant SwipePager old) {
    super.didUpdateWidget(old);
    if (!_dragging && (_pos - widget.index).abs() > 0.001) {
      _animateTo(widget.index.toDouble());
    }
  }

  void _tick() {
    final t = Curves.easeOutCubic.transform(_anim!.value);
    setState(() {
      _pos = _animFrom + (_animTo - _animFrom) * t;
    });
  }

  void _animateTo(double target) {
    _animFrom = _pos;
    _animTo = target;
    _anim!.forward(from: 0);
  }

  @override
  void dispose() {
    _anim?.dispose();
    super.dispose();
  }

  void _onDragUpdate(double dx, double width) {
    final count = widget.children.length;
    setState(() {
      _pos = (_pos - dx / width).clamp(0.0, (count - 1).toDouble());
    });
  }

  void _onDragEnd() {
    final target = _pos.round().clamp(0, widget.children.length - 1);
    _animateTo(target.toDouble());
    widget.onIndexChanged(target);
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
            _anim?.stop();
          },
          onHorizontalDragUpdate: (d) => _onDragUpdate(d.delta.dx, width),
          onHorizontalDragEnd: (_) {
            _dragging = false;
            _onDragEnd();
          },
          onHorizontalDragCancel: () {
            _dragging = false;
            _onDragEnd();
          },
          child: Stack(
            children: [
              for (var i = 0; i < widget.children.length; i++)
                Positioned.fill(
                  child: Offstage(
                    offstage: (i - _pos).abs() >= 1.0,
                    child: Transform.translate(
                      offset: Offset((i - _pos) * width, 0),
                      child: IgnorePointer(
                        ignoring: (i - _pos).abs() > 0.01,
                        child: widget.children[i],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

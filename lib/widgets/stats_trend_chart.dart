import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// 轻量趋势图：不依赖第三方图表库，用 CustomPainter 画两条折线
/// （查询总数 / 拦截数），适合首页放在卡片里。
class StatsTrendChart extends StatelessWidget {
  final List<int> queries;
  final List<int> blocked;
  final Color queriesColor;
  final Color blockedColor;
  final double height;

  const StatsTrendChart({
    super.key,
    required this.queries,
    required this.blocked,
    required this.queriesColor,
    required this.blockedColor,
    this.height = 132,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _TrendPainter(
          queries: queries,
          blocked: blocked,
          queriesColor: queriesColor,
          blockedColor: blockedColor,
          gridColor: colorScheme.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
    );
  }
}

class _TrendPainter extends CustomPainter {
  final List<int> queries;
  final List<int> blocked;
  final Color queriesColor;
  final Color blockedColor;
  final Color gridColor;

  _TrendPainter({
    required this.queries,
    required this.blocked,
    required this.queriesColor,
    required this.blockedColor,
    required this.gridColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final length = queries.length;
    if (length < 2) return;

    var maxValue = 0;
    for (final v in queries) {
      if (v > maxValue) maxValue = v;
    }
    for (final v in blocked) {
      if (v > maxValue) maxValue = v;
    }
    final top = maxValue <= 0 ? 1.0 : maxValue * 1.15;

    // 横向网格
    final gridPaint = Paint()
      ..color = gridColor
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final dy = size.height * i / 3;
      canvas.drawLine(Offset(0, dy), Offset(size.width, dy), gridPaint);
    }

    List<Offset> pointsOf(List<int> data) {
      final count = math.min(data.length, length);
      if (count < 2) return const [];
      return List<Offset>.generate(count, (i) {
        final x = size.width * i / (count - 1);
        final ratio = (data[i] / top).clamp(0.0, 1.0).toDouble();
        final y = size.height * (1 - ratio);
        return Offset(x, y);
      });
    }

    void drawArea(List<Offset> pts, Color color) {
      if (pts.length < 2) return;
      final path = Path()..moveTo(pts.first.dx, size.height);
      path.lineTo(pts.first.dx, pts.first.dy);
      for (var i = 1; i < pts.length - 1; i++) {
        final mid = Offset(
          (pts[i].dx + pts[i + 1].dx) / 2,
          (pts[i].dy + pts[i + 1].dy) / 2,
        );
        path.quadraticBezierTo(pts[i].dx, pts[i].dy, mid.dx, mid.dy);
      }
      path
        ..lineTo(pts.last.dx, pts.last.dy)
        ..lineTo(pts.last.dx, size.height)
        ..close();
      final shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          color.withValues(alpha: 0.38),
          color.withValues(alpha: 0.03),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height));
      canvas.drawPath(path, Paint()..shader = shader);
    }

    Path smoothPath(List<Offset> pts) {
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (var i = 1; i < pts.length - 1; i++) {
        final mid = Offset(
          (pts[i].dx + pts[i + 1].dx) / 2,
          (pts[i].dy + pts[i + 1].dy) / 2,
        );
        path.quadraticBezierTo(pts[i].dx, pts[i].dy, mid.dx, mid.dy);
      }
      final last = pts.last;
      path.lineTo(last.dx, last.dy);
      return path;
    }

    void drawLine(List<Offset> pts, Color color, {double width = 3.2}) {
      if (pts.length < 2) return;
      final path = smoothPath(pts);
      // 外发光，让折线在浅色卡片上更跳
      canvas.drawPath(
        path,
        Paint()
          ..color = color.withValues(alpha: 0.22)
          ..style = PaintingStyle.stroke
          ..strokeWidth = width + 4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3)
          ..isAntiAlias = true,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..isAntiAlias = true,
      );
      // 末点圆点 + 白心，突出「现在」
      final last = pts.last;
      canvas.drawCircle(
        last,
        width + 1.6,
        Paint()..color = color.withValues(alpha: 0.25),
      );
      canvas.drawCircle(last, width * 0.55, Paint()..color = color);
    }

    final totalPts = pointsOf(queries);
    final blockedPts = pointsOf(blocked);

    drawArea(totalPts, queriesColor);
    drawLine(totalPts, queriesColor, width: 3.4);
    drawLine(blockedPts, blockedColor, width: 2.8);
  }

  @override
  bool shouldRepaint(covariant _TrendPainter old) {
    return !listEquals(old.queries, queries) ||
        !listEquals(old.blocked, blocked) ||
        old.queriesColor != queriesColor ||
        old.blockedColor != blockedColor ||
        old.gridColor != gridColor;
  }
}

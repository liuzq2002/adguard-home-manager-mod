import 'dart:ui';

import 'package:flutter/material.dart';

/// 统一的玻璃弹窗/抽屉外框：圆角 26、背景模糊、半透明底色。
/// 直接包在 AlertDialog / 自定义内容外面即可，不需要改各自布局。
class GlassDialogFrame extends StatelessWidget {
  final Widget child;
  final double radius;
  final double blur;
  final double opacity;

  const GlassDialogFrame({
    super.key,
    required this.child,
    this.radius = 28,
    this.blur = 18,
    this.opacity = 0.62,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final base = dark ? colorScheme.surface : Colors.white;

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter.grouped(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: base.withValues(alpha: opacity),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(
              color: Colors.white.withValues(alpha: dark ? 0.12 : 0.55),
              width: 0.8,
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}

/// 给 AlertDialog 用的透明主题参数，配合 [GlassDialogFrame] 使用。
AlertDialog glassAlertDialog({
  Key? key,
  Widget? title,
  Widget? content,
  List<Widget>? actions,
  EdgeInsetsGeometry? titlePadding,
  EdgeInsetsGeometry? contentPadding,
  EdgeInsetsGeometry? actionsPadding,
  MainAxisAlignment? actionsAlignment,
  bool scrollable = false,
}) {
  return AlertDialog(
    key: key,
    backgroundColor: Colors.transparent,
    elevation: 0,
    surfaceTintColor: Colors.transparent,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(26)),
    ),
    title: title,
    content: content,
    actions: actions,
    titlePadding: titlePadding,
    contentPadding: contentPadding,
    actionsPadding: actionsPadding,
    actionsAlignment: actionsAlignment,
    scrollable: scrollable,
  );
}


/// 紧凑型玻璃弹窗：宽度自适应、高度按内容，不会铺满全屏。
Future<T?> showGlassDialogBox<T>({
  required BuildContext context,
  required Widget Function(BuildContext context) builder,
  double maxWidth = 420,
  Color? barrierColor,
}) {
  return showDialog<T>(
    context: context,
    barrierColor: barrierColor ?? Colors.black.withValues(alpha: 0.45),
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 64),
      child: GlassDialogFrame(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 20, 22, 14),
            child: builder(ctx),
          ),
        ),
      ),
    ),
  );
}

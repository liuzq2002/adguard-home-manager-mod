import 'dart:io';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:adguard_home_manager/providers/app_config_provider.dart';

/// 详情页的毛玻璃底：自己铺一层壁纸（模糊+压暗），盖住上一页，
/// 既不会透出上一页内容，观感又和主页面一致。
class GlassPage extends StatelessWidget {
  final Widget child;

  const GlassPage({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<AppConfigProvider>(context);
    final path = provider.wallpaperPath;
    final surface = Theme.of(context).colorScheme.surface;
    final dark = Theme.of(context).brightness == Brightness.dark;

    if (provider.wallpaperMode == 'none' || path == null || !File(path).existsSync()) {
      return ColoredBox(color: surface, child: child);
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: Image.file(
              File(path),
              fit: BoxFit.cover,
              filterQuality: FilterQuality.low,
            ),
          ),
        ),
        ColoredBox(
          color: (dark ? Colors.black : Colors.white)
              .withValues(alpha: provider.wallpaperDim),
        ),
        child,
      ],
    );
  }
}

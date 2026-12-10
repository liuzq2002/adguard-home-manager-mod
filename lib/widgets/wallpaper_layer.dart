import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:adguard_home_manager/providers/app_config_provider.dart';

/// 壁纸层：图片 + 可选模糊 + 压暗，作为背景铺在内容下面。
///
/// 主界面与详情页共用这一份绘制逻辑；没有壁纸时退回主题底色。
class WallpaperLayer extends StatelessWidget {
  /// 模糊半径，0 表示不模糊（主界面按用户设置，详情页固定 12）。
  final double blur;
  final Widget child;

  const WallpaperLayer({super.key, this.blur = 0, required this.child});

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<AppConfigProvider>(context);
    final path = provider.wallpaperPath;
    final colorScheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;

    // 不在 build 里做同步 stat：路径为空才回退，文件损坏由 errorBuilder 兜底
    if (provider.wallpaperMode == 'none' || path == null || path.isEmpty) {
      return ColoredBox(color: colorScheme.surface, child: child);
    }

    // 按屏幕宽度解码，避免整张壁纸常驻内存
    final dpr = MediaQuery.of(context).devicePixelRatio;
    final targetWidth = (MediaQuery.of(context).size.width * dpr).round();

    Widget image = Image.file(
      File(path),
      fit: BoxFit.cover,
      cacheWidth: targetWidth,
      filterQuality: FilterQuality.low,
      gaplessPlayback: true,
      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
    );

    if (blur > 0.1) {
      image = ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: image,
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: colorScheme.surface),
        RepaintBoundary(child: image),
        ColoredBox(
          color: (dark ? Colors.black : Colors.white)
              .withValues(alpha: provider.wallpaperDim),
        ),
        child,
      ],
    );
  }
}

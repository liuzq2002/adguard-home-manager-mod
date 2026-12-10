import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:adguard_home_manager/providers/app_config_provider.dart';
import 'package:adguard_home_manager/services/wallpaper_service.dart';

/// 应用壁纸背景：支持「跟随桌面」和「自定义图片」，模糊与压暗可调。
/// 没有壁纸时直接返回子组件，零额外绘制。
class WallpaperBackground extends StatelessWidget {
  final Widget child;

  const WallpaperBackground({super.key, required this.child});

  void _recoverIfMissing(AppConfigProvider provider) {
    if (provider.wallpaperMode != 'system') return;
    final path = provider.wallpaperPath;
    if (path != null && File(path).existsSync()) return;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final newPath = await WallpaperService.loadSystemWallpaper();
      if (newPath != null) {
        await provider.setWallpaper(mode: 'system', path: newPath);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final appConfigProvider = Provider.of<AppConfigProvider>(context);
    _recoverIfMissing(appConfigProvider);
    final mode = appConfigProvider.wallpaperMode;
    final path = appConfigProvider.wallpaperPath;

    if (mode == 'none' || path == null || path.isEmpty) {
      return child;
    }

    final file = File(path);
    if (!file.existsSync()) {
      return child;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final blur = appConfigProvider.wallpaperBlur;
    final dim = appConfigProvider.wallpaperDim;

    // 压暗壁纸，保证文字和卡片可读
    final scrim = isDark
        ? Colors.black.withValues(alpha: dim)
        : Colors.white.withValues(alpha: dim);

    // 按屏幕宽度解码，避免整张 4K 壁纸常驻内存
    final dpr = MediaQuery.of(context).devicePixelRatio;
    final targetWidth = (MediaQuery.of(context).size.width * dpr).round();

    Widget image = Image.file(
      file,
      fit: BoxFit.cover,
      cacheWidth: targetWidth,
      filterQuality: FilterQuality.low,
      gaplessPlayback: true,
      errorBuilder: (_, __, ___) => const SizedBox.shrink(),
    );

    if (blur > 0.1) {
      // ImageFiltered 会把结果缓存成独立图层，静态壁纸只算一次，滑动不复算
      image = ImageFiltered(
        imageFilter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: image,
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(child: image),
        ColoredBox(color: scrim),
        child,
      ],
    );
  }
}

/// 有壁纸时页面背景透明（透出壁纸），没有壁纸时用主题底色。
Color? wallpaperScaffoldColor(BuildContext context) {
  final provider = Provider.of<AppConfigProvider>(context, listen: false);
  return provider.wallpaperMode != 'none' ? Colors.transparent : null;
}

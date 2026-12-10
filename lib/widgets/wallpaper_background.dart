import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:adguard_home_manager/providers/app_config_provider.dart';
import 'package:adguard_home_manager/services/wallpaper_service.dart';
import 'package:adguard_home_manager/widgets/wallpaper_layer.dart';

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

    return WallpaperLayer(
      blur: appConfigProvider.wallpaperBlur,
      child: child,
    );
  }
}

/// 有壁纸时页面背景透明（透出壁纸），没有壁纸时用主题底色。
Color? wallpaperScaffoldColor(BuildContext context) {
  final provider = Provider.of<AppConfigProvider>(context, listen: false);
  return provider.wallpaperMode != 'none' ? Colors.transparent : null;
}

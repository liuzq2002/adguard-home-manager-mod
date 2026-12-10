import 'package:flutter/material.dart';

import 'package:adguard_home_manager/widgets/wallpaper_layer.dart';

/// 详情页的毛玻璃底：铺一层模糊壁纸，盖住上一页，观感与主界面一致。
class GlassPage extends StatelessWidget {
  final Widget child;

  const GlassPage({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return WallpaperLayer(blur: 12, child: child);
  }
}

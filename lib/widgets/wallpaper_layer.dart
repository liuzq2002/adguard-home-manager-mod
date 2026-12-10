import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:adguard_home_manager/providers/app_config_provider.dart';

/// 壁纸层：图片 + 可选模糊 + 压暗。
///
/// 解码与模糊的结果会缓存成 [ui.Image]，重建时直接复用，
/// 不再每次 build 都重新解码 / 重算高斯模糊。
class WallpaperLayer extends StatefulWidget {
  /// 模糊半径，0 表示不模糊（主界面按用户设置，详情页固定 12）。
  final double blur;
  final Widget child;

  const WallpaperLayer({super.key, this.blur = 0, required this.child});

  @override
  State<WallpaperLayer> createState() => _WallpaperLayerState();
}

class _WallpaperLayerState extends State<WallpaperLayer> {
  static final Map<String, ui.Image> _cache = <String, ui.Image>{};

  ui.Image? _image;
  String? _loadedKey;

  String _keyFor(String path, int width) =>
      '$path|${widget.blur.round()}|$width';

  Future<ui.Image?> _load(String path, int width) async {
    final key = _keyFor(path, width);
    final cached = _cache[key];
    if (cached != null) return cached;

    final bytes = await File(path).readAsBytes();
    final codec = await ui.instantiateImageCodec(bytes, targetWidth: width);
    final frame = await codec.getNextFrame();
    var image = frame.image;

    if (widget.blur > 0.1) {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final rect = Rect.fromLTWH(
        0,
        0,
        image.width.toDouble(),
        image.height.toDouble(),
      );
      canvas.saveLayer(
        rect,
        Paint()
          ..imageFilter = ui.ImageFilter.blur(
            sigmaX: widget.blur,
            sigmaY: widget.blur,
          ),
      );
      canvas.drawImage(image, Offset.zero, Paint());
      canvas.restore();
      final picture = recorder.endRecording();
      image = await picture.toImage(
        frame.image.width,
        frame.image.height,
      );
      picture.dispose();
    }

    // 只保留最近几份，避免不同模糊值堆满内存
    if (_cache.length > 3) {
      final first = _cache.keys.first;
      _cache.remove(first);
    }
    _cache[key] = image;
    return image;
  }

  void _ensureLoaded(String path, int width) {
    final key = _keyFor(path, width);
    if (_loadedKey == key) return;
    _loadedKey = key;
    _load(path, width).then((image) {
      if (!mounted || _loadedKey != key) return;
      setState(() => _image = image);
    }).catchError((_) {
      if (!mounted) return;
      setState(() => _image = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = Provider.of<AppConfigProvider>(context);
    final path = provider.wallpaperPath;
    final colorScheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;

    if (provider.wallpaperMode == 'none' || path == null || path.isEmpty) {
      return ColoredBox(color: colorScheme.surface, child: widget.child);
    }

    final dpr = MediaQuery.of(context).devicePixelRatio;
    final width = (MediaQuery.of(context).size.width * dpr).round();
    _ensureLoaded(path, width);

    final image = _image;

    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: colorScheme.surface),
        if (image != null)
          RawImage(
            image: image,
            fit: BoxFit.cover,
            filterQuality: FilterQuality.low,
          ),
        ColoredBox(
          color: (dark ? Colors.black : Colors.white)
              .withValues(alpha: provider.wallpaperDim),
        ),
        widget.child,
      ],
    );
  }
}

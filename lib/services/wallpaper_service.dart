import 'dart:io';

import 'package:flutter/services.dart';

/// 壁纸来源：从相册选择，或读取系统桌面壁纸（原生侧转成 PNG 缓存文件）。
class WallpaperService {
  WallpaperService._();

  static const MethodChannel _channel =
      MethodChannel('com.jgeek00.adguard_home_manager/wallpaper');

  /// 最近一次读取系统壁纸失败的原因（来自原生侧诊断）
  static String? lastError;

  /// 读取桌面壁纸，返回本地缓存图片路径；失败返回 null。
  static Future<String?> loadSystemWallpaper() async {
    lastError = null;
    try {
      final path = await _channel.invokeMethod<String>('getSystemWallpaper');
      if (path == null || path.isEmpty) return null;
      if (!File(path).existsSync()) return null;
      return path;
    } on PlatformException catch (e) {
      lastError = e.message;
      return null;
    } catch (e) {
      lastError = e.toString();
      return null;
    }
  }

  /// 从相册选择一张图片（系统 Intent，不依赖第三方包），返回缓存路径。
  static Future<String?> pickFromGallery() async {
    lastError = null;
    try {
      final path = await _channel.invokeMethod<String>('pickImage');
      if (path == null || path.isEmpty) return null;
      if (!File(path).existsSync()) return null;
      return path;
    } on PlatformException catch (e) {
      lastError = e.message;
      return null;
    } catch (e) {
      lastError = e.toString();
      return null;
    }
  }
}

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Prefer the installed package name's version, with Flutter build metadata as fallback.
String? _installedVersion;
String get kAppVersion => _installedVersion ?? appBuildName ?? '—';

const String _releaseApi =
    'https://api.github.com/repos/liuzq2002/adguard-home-manager-mod/releases/latest';
const String _fallbackVersionUrl =
    'https://raw.githubusercontent.com/liuzq2002/adguard-home-manager-mod/main/version.json';

/// 后台检查到的新版本，null 表示没有更新。
final ValueNotifier<UpdateInfo?> availableUpdate =
    ValueNotifier<UpdateInfo?>(null);

class UpdateInfo {
  final String latest;
  final String current;
  final String url;
  final String notes;

  const UpdateInfo({
    required this.latest,
    required this.current,
    required this.url,
    required this.notes,
  });
}

/// 检查结果：failed 表示网络/接口不可用，区别于「已是最新」。
class UpdateCheckResult {
  final bool failed;
  final UpdateInfo? info;

  const UpdateCheckResult({this.failed = false, this.info});

  static const UpdateCheckResult noUpdate = UpdateCheckResult();
  static const UpdateCheckResult failure = UpdateCheckResult(failed: true);
}

class UpdateService {
  static const MethodChannel _channel = MethodChannel(
    'com.jgeek00.adguard_home_manager/locale',
  );

  /// 检查 GitHub 上是否有比当前更新的正式版。
  /// 接口限流或断网时返回 [UpdateCheckResult.failure]。
  Future<UpdateCheckResult> checkForUpdate() async {
    await readCurrentVersion();
    try {
      final response = await http.get(
        Uri.parse(_releaseApi),
        headers: const {
          'Accept': 'application/vnd.github+json',
          'User-Agent': 'adguard-home-manager-mod',
        },
      ).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data =
            jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
        final tag = (data['tag_name'] as String? ?? '')
            .trim()
            .replaceFirst(RegExp(r'^[vV]'), '');
        if (!_stableTag.hasMatch(tag)) return UpdateCheckResult.failure;
        if (!isNewerRelease(tag, kAppVersion)) {
          return UpdateCheckResult.noUpdate;
        }
        return UpdateCheckResult(
          info: UpdateInfo(
            latest: tag,
            current: kAppVersion,
            url: data['html_url'] as String? ?? '',
            notes: data['body'] as String? ?? '',
          ),
        );
      }
    } catch (_) {
      // API 限流/断网时走备用源
    }

    return _checkFallback();
  }

  /// 备用源：仓库里的 version.json，不受 GitHub API 限流影响。
  Future<UpdateCheckResult> _checkFallback() async {
    try {
      final response = await http.get(
        Uri.parse(_fallbackVersionUrl),
        headers: const {'User-Agent': 'adguard-home-manager-mod'},
      ).timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) return UpdateCheckResult.failure;

      final data =
          jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
      final tag = (data['version'] as String? ?? '')
          .trim()
          .replaceFirst(RegExp(r'^[vV]'), '');
      if (!_stableTag.hasMatch(tag)) return UpdateCheckResult.failure;
      if (!isNewerRelease(tag, kAppVersion)) return UpdateCheckResult.noUpdate;
      return UpdateCheckResult(
        info: UpdateInfo(
          latest: tag,
          current: kAppVersion,
          url: data['url'] as String? ?? '',
          notes: data['notes'] as String? ?? '',
        ),
      );
    } catch (_) {
      return UpdateCheckResult.failure;
    }
  }

  static const String _ignoreKey = 'ignored_update_version';
  static const String _enabledKey = 'update_check_enabled';

  /// 是否开启更新检测，默认开启。
  Future<bool> isCheckEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_enabledKey) ?? true;
  }

  Future<void> setCheckEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, enabled);
    if (!enabled) availableUpdate.value = null;
  }

  /// 用户选择「不再提醒」的版本号。
  Future<String?> ignoredVersion() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_ignoreKey);
  }

  Future<void> ignoreVersion(String version) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_ignoreKey, version);
    availableUpdate.value = null;
  }

  /// 从安装包读取真实版本号，不硬编码。
  Future<String> readCurrentVersion() async {
    if (_installedVersion != null) return kAppVersion;
    try {
      final version = await _channel.invokeMethod<String>('getVersionName');
      if (version != null && version.isNotEmpty) {
        _installedVersion = version;
      }
    } catch (_) {
      // 非 Android 环境或原生通道不可用时使用 Flutter 构建版本。
    }
    return kAppVersion;
  }

  /// 用系统浏览器打开链接。
  Future<bool> openUrl(String url) async {
    try {
      final ok = await _channel.invokeMethod<bool>('openUrl', {'url': url});
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  static final _stableTag = RegExp(r'^\d+\.\d+\.\d+(?:\+[\w.-]+)?$');

  // Both feeds publish stable releases only. A stable release supersedes
  // a beta with the same core version, regardless of its build number.
  static bool isNewerRelease(String remote, String local) {
    if (!_stableTag.hasMatch(remote)) return false;
    final installed = local.split('+').first;
    final current = installed.split('-').first.split('.');
    final latest = remote.split('+').first.split('.');
    if (current.length != 3) return false;
    for (var i = 0; i < 3; i++) {
      final a = int.tryParse(latest[i]);
      final b = int.tryParse(current[i]);
      if (a == null || b == null) return false;
      if (a != b) return a > b;
    }
    return installed.contains('-');
  }
}

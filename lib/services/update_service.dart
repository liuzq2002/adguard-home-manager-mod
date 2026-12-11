import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// 当前应用版本的缓存值，从安装包读取，不硬编码。
String kAppVersion = '';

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
    kAppVersion = await readCurrentVersion();
    try {
      final response = await http.get(
        Uri.parse(_releaseApi),
        headers: const {
          'Accept': 'application/vnd.github+json',
          'User-Agent': 'adguard-home-manager-mod',
        },
      ).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as Map<String, dynamic>;
        final tag = (data['tag_name'] as String? ?? '').replaceFirst('v', '');
        if (tag.isEmpty) return UpdateCheckResult.failure;
        if (!_isNewer(tag, kAppVersion)) return UpdateCheckResult.noUpdate;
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

      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final tag = (data['version'] as String? ?? '').replaceFirst('v', '');
      if (tag.isEmpty) return UpdateCheckResult.failure;
      if (!_isNewer(tag, kAppVersion)) return UpdateCheckResult.noUpdate;
      return UpdateCheckResult(
        info: UpdateInfo(
          latest: tag,
          current: kAppVersion,
          url: data['url'] as String? ?? '',
          notes: '',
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

  static const MethodChannel _versionChannel = MethodChannel(
    'com.jgeek00.adguard_home_manager/locale',
  );

  /// 从安装包读取真实版本号，不硬编码。
  Future<String> readCurrentVersion() async {
    if (kAppVersion.isNotEmpty) return kAppVersion;
    try {
      final version =
          await _versionChannel.invokeMethod<String>('getVersionName');
      if (version != null && version.isNotEmpty) {
        kAppVersion = version;
      }
    } catch (_) {
      // 读取失败时保持为空，界面会显示占位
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

  bool _isNewer(String remote, String local) {
    List<int> parts(String v) => v
        .split('+')
        .first
        .split('.')
        .map((e) => int.tryParse(e.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
        .toList();

    final r = parts(remote);
    final l = parts(local);
    final len = r.length > l.length ? r.length : l.length;
    for (var i = 0; i < len; i++) {
      final rv = i < r.length ? r[i] : 0;
      final lv = i < l.length ? l[i] : 0;
      if (rv > lv) return true;
      if (rv < lv) return false;
    }
    return false;
  }
}

import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// 一条实时查询事件
class LiveQueryEvent {
  final String? domain;
  final bool blocked;
  final DateTime time;

  const LiveQueryEvent({this.domain, required this.blocked, required this.time});
}

/// 通过 root 侧 `tail -F` 监听 AdGuard Home 的 querylog 文件，把每条新查询
/// 变成事件推给界面。本项目默认运行在已授权的 root 环境。
class QueryLiveService {
  QueryLiveService._();
  static final QueryLiveService instance = QueryLiveService._();

  /// 启动瞬间 tail 可能吐出一批历史行，超过这个时间差的直接丢弃。
  static const Duration _freshWindow = Duration(seconds: 90);

  static const List<String> _candidates = [
    '/data/adb/agh/bin/data/querylog.json',
    '/data/adb/agh/data/querylog.json',
    '/data/adb/agh/bin/querylog.json',
  ];

  Process? _proc;
  StreamController<LiveQueryEvent>? _controller;
  bool _starting = false;
  String? _activePath;

  final Set<String> _seen = <String>{};
  final List<String> _seenOrder = <String>[];

  Stream<LiveQueryEvent> get events =>
      (_controller ??= StreamController<LiveQueryEvent>.broadcast()).stream;

  bool get isRunning => _proc != null;
  String? get activePath => _activePath;

  Future<bool> start() async {
    if (_proc != null) return true;
    if (_starting) return false;
    _starting = true;
    try {
      final path = await _probePath();
      if (path == null) return false;
      _seen.clear();
      _seenOrder.clear();
      final proc = await Process.start('su', ['-c', 'tail -F -n 0 "$path"']);
      _proc = proc;
      _activePath = path;
      proc.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(_handleLine, onError: (_) {});
      proc.stderr.drain<void>().catchError((_) {});
      proc.exitCode.then((_) {
        _proc = null;
        _activePath = null;
      }).catchError((_) {});
      return true;
    } catch (_) {
      _proc = null;
      _activePath = null;
      return false;
    } finally {
      _starting = false;
    }
  }

  Future<void> stop() async {
    final proc = _proc;
    _proc = null;
    _activePath = null;
    try {
      proc?.kill();
    } catch (_) {}
  }

  Future<String?> _probePath() async {
    for (final path in _candidates) {
      try {
        final result = await Process.run(
          'su',
          ['-c', '[ -f "$path" ] && echo ok'],
        );
        if ((result.stdout as String).trim().contains('ok')) return path;
      } catch (_) {}
    }
    return null;
  }

  void _handleLine(String line) {
    final text = line.trim();
    if (text.isEmpty) return;
    if (text == '[' || text == ']' || text == ',') return;
    var normalized = text;
    if (normalized.endsWith(',')) {
      normalized = normalized.substring(0, normalized.length - 1);
    }
    try {
      final decoded = jsonDecode(normalized);
      if (decoded is! Map) return;

      final question = decoded['question'];
      final domain = question is Map ? question['name'] as String? : null;
      final client = (decoded['client'] ?? '').toString();
      final time =
          DateTime.tryParse((decoded['time'] ?? '').toString()) ?? DateTime.now();

      // 丢弃历史回放：只有「刚刚发生」的查询才计数
      if (DateTime.now().difference(time).abs() > _freshWindow) return;

      final key = '${time.toIso8601String()}|$domain|$client';
      if (!_seen.add(key)) return;
      _seenOrder.add(key);
      if (_seenOrder.length > 2000) {
        final oldest = _seenOrder.removeAt(0);
        _seen.remove(oldest);
      }

      final reason = (decoded['reason'] ?? '').toString().toLowerCase();
      final status = (decoded['status'] ?? '').toString().toLowerCase();
      final rules = decoded['rules'];
      final filterId = decoded['filterId'] ?? decoded['filter_id'];
      final blocked = reason.contains('filtered') ||
          status.contains('filtered') ||
          (rules is List && rules.isNotEmpty) ||
          filterId != null;

      _controller?.add(
        LiveQueryEvent(domain: domain, blocked: blocked, time: time),
      );
    } catch (_) {
      // 半行、非 JSON 行直接跳过
    }
  }
}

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
/// 变成事件推给界面。拿不到 root 或找不到日志文件时，[start] 返回 false，
/// 调用方回退到 /status 轮询。
class QueryLiveService {
  QueryLiveService._();
  static final QueryLiveService instance = QueryLiveService._();

  static const List<String> _candidates = [
    '/data/adb/agh/bin/data/querylog.json',
    '/data/adb/agh/data/querylog.json',
    '/data/adb/agh/bin/querylog.json',
  ];

  Process? _proc;
  StreamController<LiveQueryEvent>? _controller;
  bool _starting = false;
  String? _activePath;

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
      final reason = (decoded['reason'] ?? '').toString();
      final rules = decoded['rules'];
      final blocked =
          reason.startsWith('Filtered') || (rules is List && rules.isNotEmpty);
      final time =
          DateTime.tryParse((decoded['time'] ?? '').toString()) ?? DateTime.now();
      _controller?.add(
        LiveQueryEvent(domain: domain, blocked: blocked, time: time),
      );
    } catch (_) {
      // 文件里可能有半行或非 JSON 行，跳过
    }
  }
}

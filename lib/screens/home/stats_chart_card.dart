import 'dart:async';

import 'package:flutter/material.dart';

import 'package:adguard_home_manager/services/query_live_service.dart';
import 'package:adguard_home_manager/widgets/stats_trend_chart.dart';

/// 首页趋势卡片（实时）。
///
/// 本项目默认运行在已授权的 root 环境，所以直接 root 下 `tail -F`
/// AdGuard Home 的 querylog 文件，来一条查询就把对应分钟计数 +1；
/// 拿不到日志时只做重连，不降级到轮询。
class HomeStatsChartCard extends StatefulWidget {
  const HomeStatsChartCard({super.key});

  @override
  State<HomeStatsChartCard> createState() => _HomeStatsChartCardState();
}

class _HomeStatsChartCardState extends State<HomeStatsChartCard>
    with WidgetsBindingObserver {
  static const Color _queriesColor = Color(0xFF3B82F6);
  static const Color _blockedColor = Color(0xFFEF4444);
  static const int _bucketCount = 60;

  final QueryLiveService _live = QueryLiveService.instance;

  StreamSubscription<LiveQueryEvent>? _sub;
  Timer? _flushTimer;
  Timer? _retryTimer;

  bool _liveMode = false;
  bool _dirty = false;
  DateTime _bucketStart = DateTime.now();
  final List<int> _queries = List<int>.filled(_bucketCount, 0);
  final List<int> _blocked = List<int>.filled(_bucketCount, 0);
  int _liveTotal = 0;
  int _liveBlocked = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _boot();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _flushTimer?.cancel();
    _retryTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _live.stop();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _boot();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _teardown();
    }
  }

  Future<void> _boot() async {
    if (!mounted) return;
    final ok = await _live.start();
    if (!mounted) return;
    if (ok) {
      _liveMode = true;
      _bucketStart = DateTime.now().subtract(
        Duration(minutes: _bucketCount - 1),
      );
      _sub?.cancel();
      _sub = _live.events.listen(_onEvent);
      _flushTimer?.cancel();
      _flushTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (_dirty && mounted) {
          setState(() => _dirty = false);
        }
      });
      _retryTimer?.cancel();
      _retryTimer = null;
      setState(() {});
    } else {
      _liveMode = false;
      _retryTimer?.cancel();
      _retryTimer = Timer.periodic(const Duration(seconds: 5), (_) => _boot());
      setState(() {});
    }
  }

  void _teardown() {
    _sub?.cancel();
    _sub = null;
    _flushTimer?.cancel();
    _flushTimer = null;
    _retryTimer?.cancel();
    _retryTimer = null;
    _live.stop();
  }

  void _onEvent(LiveQueryEvent event) {
    final minutes = DateTime.now().difference(_bucketStart).inMinutes;
    if (minutes >= _bucketCount) {
      final shift = minutes - _bucketCount + 1;
      _queries.removeRange(0, shift);
      _blocked.removeRange(0, shift);
      _queries.addAll(List<int>.filled(shift, 0));
      _blocked.addAll(List<int>.filled(shift, 0));
      _bucketStart = _bucketStart.add(Duration(minutes: shift));
    }
    final index = DateTime.now()
        .difference(_bucketStart)
        .inMinutes
        .clamp(0, _bucketCount - 1);
    _queries[index] += 1;
    if (event.blocked) _blocked[index] += 1;
    _liveTotal += 1;
    if (event.blocked) _liveBlocked += 1;
    _dirty = true;
  }

  Future<void> _manualRefresh() async {
    await _live.stop();
    if (!mounted) return;
    await _boot();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final hasData = _liveTotal > 0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Material(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Text(
                              'DNS 查询趋势',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: _blockedColor.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                _liveMode ? '实时' : '连接中',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: _liveMode
                                      ? _blockedColor
                                      : colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _liveMode
                              ? '近 60 分钟 · 监听查询日志'
                              : '正在等待 root 日志通道…',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _LegendDot(color: _queriesColor, label: '查询'),
                  const SizedBox(width: 12),
                  _LegendDot(color: _blockedColor, label: '拦截'),
                ],
              ),
              const SizedBox(height: 14),
              if (hasData)
                StatsTrendChart(
                  queries: List<int>.unmodifiable(_queries),
                  blocked: List<int>.unmodifiable(_blocked),
                  queriesColor: _queriesColor,
                  blockedColor: _blockedColor,
                )
              else
                Container(
                  height: 132,
                  alignment: Alignment.center,
                  child: Text(
                    _liveMode ? '等待新的查询…' : '未检测到查询日志，5 秒后重试',
                    style: TextStyle(
                      fontSize: 12,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '查询 $_liveTotal 次 · 拦截 $_liveBlocked 次',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: _manualRefresh,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        Icons.refresh_rounded,
                        size: 15,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

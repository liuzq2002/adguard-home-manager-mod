import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:adguard_home_manager/functions/number_format.dart';
import 'package:adguard_home_manager/providers/status_provider.dart';
import 'package:adguard_home_manager/services/query_live_service.dart';
import 'package:adguard_home_manager/widgets/stats_trend_chart.dart';

/// 首页趋势卡片。
/// 优先走「真·实时」：root 下 tail 查询日志，来一条查询就把对应分钟计数 +1；
/// 拿不到 root / 找不到日志时，回退到 /status 的统计数组 + 30 秒轮询。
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
  Timer? _pollTimer;

  bool _liveMode = false;
  bool _dirty = false;
  bool _refreshing = false;
  DateTime? _lastUpdated;
  DateTime _bucketStart = DateTime.now();
  final List<int> _queries = List<int>.filled(_bucketCount, 0);
  final List<int> _blocked = List<int>.filled(_bucketCount, 0);
  int _liveTotal = 0;
  int _liveBlocked = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lastUpdated = DateTime.now();
    _boot();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _flushTimer?.cancel();
    _pollTimer?.cancel();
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
      _pollTimer?.cancel();
      setState(() {});
    } else {
      _liveMode = false;
      _startPolling();
      setState(() {});
    }
  }

  void _teardown() {
    _sub?.cancel();
    _sub = null;
    _flushTimer?.cancel();
    _flushTimer = null;
    _pollTimer?.cancel();
    _pollTimer = null;
    _live.stop();
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 30), (_) => _refreshStatus());
  }

  Future<void> _refreshStatus() async {
    if (_refreshing || !mounted) return;
    final statusProvider = Provider.of<StatusProvider>(context, listen: false);
    _refreshing = true;
    try {
      await statusProvider.getServerStatus(withLoadingIndicator: false);
      if (mounted) setState(() => _lastUpdated = DateTime.now());
    } catch (_) {
      // 服务器未就绪时忽略，等下一轮
    } finally {
      _refreshing = false;
    }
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
    final index = DateTime.now().difference(_bucketStart).inMinutes.clamp(
      0,
      _bucketCount - 1,
    );
    _queries[index] += 1;
    if (event.blocked) _blocked[index] += 1;
    _liveTotal += 1;
    if (event.blocked) _liveBlocked += 1;
    _dirty = true;
  }

  Future<void> _manualRefresh() async {
    if (_liveMode) {
      await _live.stop();
      if (!mounted) return;
      await _boot();
    } else {
      await _refreshStatus();
    }
  }

  String get _updatedText {
    final t = _lastUpdated;
    if (t == null) return '';
    String two(int v) => v.toString().padLeft(2, '0');
    return '更新于 ${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final locale = Localizations.localeOf(context).toString();

    late final List<int> queries;
    late final List<int> blocked;
    late final String subtitle;
    late final String totalText;
    late final bool hasData;
    late final String signature;

    if (_liveMode) {
      queries = List<int>.unmodifiable(_queries);
      blocked = List<int>.unmodifiable(_blocked);
      hasData = _liveTotal > 0;
      subtitle = '近 60 分钟 · 实时监听查询日志';
      totalText = '查询 $_liveTotal 次 · 拦截 $_liveBlocked 次';
      signature = 'live';
    } else {
      final statusProvider = Provider.of<StatusProvider>(context);
      final serverStatus = statusProvider.serverStatus;
      if (serverStatus == null) return const SizedBox.shrink();
      final stats = serverStatus.stats;
      queries = stats.dnsQueries;
      blocked = stats.blockedFiltering;
      hasData = queries.length > 1 && queries.any((i) => i > 0);
      final unit = stats.timeUnits == 'days' ? '天' : '小时';
      final total = intFormat(stats.numDnsQueries, locale);
      subtitle = hasData ? '近 ${queries.length} $unit · 共 $total 次查询' : '最近统计时间段内暂无查询';
      totalText =
          '拦截 ${intFormat(stats.numBlockedFiltering, locale)} 次';
      signature =
          '${queries.length}-${stats.numDnsQueries}-${stats.numBlockedFiltering}-${queries.isEmpty ? 0 : queries.last}';
    }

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
                            if (_liveMode) ...[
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
                                child: const Text(
                                  '实时',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: _blockedColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          subtitle,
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
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: hasData
                    ? StatsTrendChart(
                        key: ValueKey(signature),
                        queries: queries,
                        blocked: blocked,
                        queriesColor: _queriesColor,
                        blockedColor: _blockedColor,
                      )
                    : Container(
                        key: const ValueKey('empty'),
                        height: 132,
                        alignment: Alignment.center,
                        child: Text(
                          _liveMode ? '等待新的查询…' : '服务器暂未返回趋势数据',
                          style: TextStyle(
                            fontSize: 12,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      totalText,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  if (!_liveMode)
                    Text(
                      _updatedText,
                      style: TextStyle(
                        fontSize: 11,
                        color: colorScheme.onSurfaceVariant.withValues(
                          alpha: 0.8,
                        ),
                      ),
                    ),
                  const SizedBox(width: 4),
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: _manualRefresh,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        _refreshing ? Icons.sync_rounded : Icons.refresh_rounded,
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

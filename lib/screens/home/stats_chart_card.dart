import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:adguard_home_manager/functions/number_format.dart';
import 'package:adguard_home_manager/providers/status_provider.dart';
import 'package:adguard_home_manager/widgets/stats_trend_chart.dart';

/// 首页趋势卡片：用 /status 里自带的 stats 数组画查询量 / 拦截量趋势。
/// 支持前台定时刷新（默认 30 秒）、手动刷新，并在数据变化时做淡入过渡。
class HomeStatsChartCard extends StatefulWidget {
  const HomeStatsChartCard({super.key, this.refreshInterval = const Duration(seconds: 30)});

  final Duration refreshInterval;

  @override
  State<HomeStatsChartCard> createState() => _HomeStatsChartCardState();
}

class _HomeStatsChartCardState extends State<HomeStatsChartCard>
    with WidgetsBindingObserver {
  static const Color _queriesColor = Color(0xFF3B82F6);
  static const Color _blockedColor = Color(0xFFEF4444);

  Timer? _timer;
  bool _refreshing = false;
  DateTime? _lastUpdated;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lastUpdated = DateTime.now();
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _startTimer();
      _refresh();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _timer?.cancel();
      _timer = null;
    }
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(widget.refreshInterval, (_) => _refresh());
  }

  Future<void> _refresh() async {
    if (_refreshing || !mounted) return;
    final statusProvider = Provider.of<StatusProvider>(context, listen: false);
    _refreshing = true;
    try {
      await statusProvider.getServerStatus(withLoadingIndicator: false);
      if (mounted) setState(() => _lastUpdated = DateTime.now());
    } catch (_) {
      // 服务器尚未就绪时忽略，等下一轮
    } finally {
      _refreshing = false;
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
    final statusProvider = Provider.of<StatusProvider>(context);
    final serverStatus = statusProvider.serverStatus;
    if (serverStatus == null) return const SizedBox.shrink();

    final colorScheme = Theme.of(context).colorScheme;
    final locale = Localizations.localeOf(context).toString();
    final stats = serverStatus.stats;

    final queries = stats.dnsQueries;
    final blocked = stats.blockedFiltering;
    final hasData = queries.length > 1 && queries.any((i) => i > 0);

    final unit = stats.timeUnits == 'days' ? '天' : '小时';
    final totalQueries = intFormat(stats.numDnsQueries, locale);
    final totalBlocked = intFormat(stats.numBlockedFiltering, locale);
    final signature = '${queries.length}-${stats.numDnsQueries}-${stats.numBlockedFiltering}-${queries.isEmpty ? 0 : queries.last}';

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
                        const Text(
                          'DNS 查询趋势',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          hasData
                              ? '近 ${queries.length} $unit · 共 $totalQueries 次查询'
                              : '最近统计时间段内暂无查询',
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
                duration: const Duration(milliseconds: 350),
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
                          '服务器暂未返回趋势数据',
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
                  Text(
                    '拦截 $totalBlocked 次',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    _updatedText,
                    style: TextStyle(
                      fontSize: 11,
                      color: colorScheme.onSurfaceVariant.withValues(alpha: 0.8),
                    ),
                  ),
                  const SizedBox(width: 4),
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: _refresh,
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

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:adguard_home_manager/functions/number_format.dart';
import 'package:adguard_home_manager/providers/app_config_provider.dart';
import 'package:adguard_home_manager/providers/status_provider.dart';
import 'package:adguard_home_manager/widgets/stats_trend_chart.dart';

/// 首页趋势卡片：数据来自管理器自己的 /status，和 AdGuard Home 核心页面一样
/// 按秒级频率刷新（默认 1 秒），所以曲线会跟着核心的统计一起走。
class HomeStatsChartCard extends StatefulWidget {
  const HomeStatsChartCard({
    super.key,
    this.refreshInterval = const Duration(seconds: 1),
  });

  final Duration refreshInterval;

  @override
  State<HomeStatsChartCard> createState() => _HomeStatsChartCardState();
}

class _HomeStatsChartCardState extends State<HomeStatsChartCard>
    with WidgetsBindingObserver {
  static const Color _queriesColor = Color(0xFF3B82F6);
  static const Color _blockedColor = Color(0xFFEF4444);

  Timer? _timer;
  AppConfigProvider? _configProvider;
  bool _refreshing = false;
  DateTime? _lastUpdated;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lastUpdated = DateTime.now();
    _start();
    // 只有首页可见时才轮询，切到其它页停止，减少滑动时的后台重建
    final provider = Provider.of<AppConfigProvider>(context, listen: false);
    _configProvider = provider;
    provider.addListener(_onConfigChanged);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _configProvider?.removeListener(_onConfigChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _onConfigChanged() {
    final provider = _configProvider;
    if (provider == null) return;
    final visible = provider.selectedScreen == 0;
    if (visible && _timer == null) {
      _start();
      _refresh();
    } else if (!visible) {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _start();
      _refresh();
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  void _start() {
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
      // 核心还没就绪时跳过，等下一轮
    } finally {
      _refreshing = false;
    }
  }

  String get _updatedText {
    final t = _lastUpdated;
    if (t == null) return '';
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(t.hour)}:${two(t.minute)}:${two(t.second)}';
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
    final signature =
        '${queries.length}-${stats.numDnsQueries}-${stats.numBlockedFiltering}-${queries.isEmpty ? 0 : queries.last}';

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
                duration: const Duration(milliseconds: 250),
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
                  Expanded(
                    child: Text(
                      '拦截 $totalBlocked 次',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  Text(
                    '每 ${widget.refreshInterval.inSeconds} 秒刷新 · $_updatedText',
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

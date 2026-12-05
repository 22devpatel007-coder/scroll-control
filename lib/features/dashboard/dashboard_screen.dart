import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/channels/limits_channel.dart';
import '../../core/channels/monitor_channel.dart';
import '../../core/channels/stats_channel.dart';
import '../../core/theme/app_theme.dart';
import '../../models/daily_stats.dart';
import '../../models/dashboard_state.dart';
import '../../models/insights.dart';
import '../limits/limits_screen.dart';
import '../todo/todo_screen.dart';
import 'insights_card.dart';
import 'stats_card.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  static const _pollInterval = Duration(seconds: 1);

  DashboardState _state = DashboardState.empty;
  List<DailyStats> _stats = const [];
  InsightsData _insights = InsightsData.empty();
  bool _countingEnabled = false;
  bool _pauseEnabled = true;
  String? _statsError;
  String? _insightsError;
  Timer? _pollTimer;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _startPolling();
  }

  void _startPolling() {
    _fetchState();
    _pollTimer = Timer.periodic(_pollInterval, (_) => _fetchState());
  }

  Future<void> _fetchState() async {
    try {
      final state = await MonitorChannel.instance.getDashboardState();
      if (!mounted) return;
      setState(() {
        _state = state;
        _loading = false;
      });
    } catch (_) {
      // Silently keep last known state; avoids UI flicker on transient
      // channel errors. Foreground service failures are surfaced via the
      // monitoring status card itself (isMonitoring will read false).
      if (!mounted) return;
      setState(() => _loading = false);
    }

    await _fetchStatsAndSettings();
    await _fetchInsights();
  }

  Future<void> _fetchInsights() async {
    try {
      final insights = await LimitsChannel.instance.getInsights();
      if (!mounted) return;
      setState(() {
        _insights = insights;
        _insightsError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _insightsError = e.toString();
      });
    }
  }

  Future<void> _fetchStatsAndSettings() async {
    try {
      final results = await Future.wait<Object?>([
        StatsChannel.instance.getDailyStats(days: 7),
        StatsChannel.instance.isCountingEnabled(),
        StatsChannel.instance.getPauseEnabled(),
      ]);
      if (!mounted) return;
      setState(() {
        _stats = results[0] as List<DailyStats>;
        _countingEnabled = results[1] as bool;
        _pauseEnabled = results[2] as bool;
        _statsError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _statsError = e.toString();
      });
    }
  }

  Future<void> _togglePause(bool enabled) async {
    final previous = _pauseEnabled;
    setState(() => _pauseEnabled = enabled);
    try {
      await StatsChannel.instance.setPauseEnabled(enabled);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _pauseEnabled = previous;
        _statsError = e.toString();
      });
    }
  }

  Future<void> _openAccessibilitySettings() async {
    try {
      await StatsChannel.instance.openAccessibilitySettings();
    } catch (e) {
      if (!mounted) return;
      setState(() => _statsError = e.toString());
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        elevation: 0,
        title: const Text(
          'FeedLock Dashboard',
          style: TextStyle(color: AppTheme.textPrimary, fontWeight: FontWeight.bold),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.tune, color: AppTheme.textPrimary),
            tooltip: 'Scroll Limits',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const LimitsScreen()),
              );
            },
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.accent))
          : SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _StatusCard(
                      label: 'Monitoring Status',
                      value: _state.isMonitoring ? 'Active' : 'Disabled',
                      borderColor: _state.isMonitoring
                          ? AppTheme.border
                          : AppTheme.statusDisabled,
                    ),
                    const SizedBox(height: 12),
                    _StatusCard(
                      label: "Today's Usage",
                      value: formatDurationMinutes(_state.todayUsage),
                    ),
                    const SizedBox(height: 12),
                    _StatusCard(
                      label: 'Current Session',
                      value: formatDurationMinutes(_state.currentSession),
                    ),
                    const SizedBox(height: 12),
                    _StatusCard(
                      label: 'Cooldown Status',
                      value: _state.isCooldownActive
                          ? 'Blocked For ${formatCountdown(_state.cooldownRemaining)}'
                          : 'No Cooldown',
                      borderColor:
                          _state.isCooldownActive ? AppTheme.accent : AppTheme.border,
                    ),
                    const SizedBox(height: 12),
                    InsightsCard(
                      insights: _insights,
                      errorMessage: _insightsError,
                      onRetry: _fetchInsights,
                    ),
                    const SizedBox(height: 12),
                    StatsCard(
                      stats: _stats,
                      countingEnabled: _countingEnabled,
                      errorMessage: _statsError,
                      onRetry: _fetchStatsAndSettings,
                      onEnableCounting: _openAccessibilitySettings,
                    ),
                    const SizedBox(height: 12),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppTheme.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppTheme.border, width: 1),
                      ),
                      child: SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text(
                          'Pause Screen',
                          style: TextStyle(
                            color: AppTheme.textPrimary,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: const Text(
                          'Show a 10s pause with top task when opening Instagram',
                          style: TextStyle(
                            color: AppTheme.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        value: _pauseEnabled,
                        activeThumbColor: AppTheme.accent,
                        onChanged: _togglePause,
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const LimitsScreen(),
                            ),
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: AppTheme.border),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Scroll Limits',
                          style: TextStyle(
                            color: AppTheme.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const TodoScreen(),
                            ),
                          );
                        },
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: AppTheme.border),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text(
                          'Focus Tasks',
                          style: TextStyle(
                            color: AppTheme.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  final String label;
  final String value;
  final Color borderColor;

  const _StatusCard({
    required this.label,
    required this.value,
    this.borderColor = AppTheme.border,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

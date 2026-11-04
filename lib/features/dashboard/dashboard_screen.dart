import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/channels/monitor_channel.dart';
import '../../core/theme/app_theme.dart';
import '../../models/dashboard_state.dart';
import '../todo/todo_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  static const _pollInterval = Duration(seconds: 1);

  DashboardState _state = DashboardState.empty;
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
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppTheme.accent))
          : SafeArea(
              child: Padding(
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
                    const SizedBox(height: 16),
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

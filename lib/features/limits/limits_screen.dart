import 'package:flutter/material.dart';
import '../../core/channels/limits_channel.dart';
import '../../core/channels/stats_channel.dart';
import '../../core/theme/app_theme.dart';
import '../../models/limit_settings.dart';

class LimitsScreen extends StatefulWidget {
  const LimitsScreen({super.key});

  @override
  State<LimitsScreen> createState() => _LimitsScreenState();
}

class _LimitsScreenState extends State<LimitsScreen> {
  LimitSettings _settings = LimitSettings.defaults();
  bool _countingEnabled = false;
  bool _loading = true;
  bool _saving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });
    try {
      final results = await Future.wait<Object?>([
        LimitsChannel.instance.getLimitSettings(),
        StatsChannel.instance.isCountingEnabled(),
      ]);
      if (!mounted) return;
      setState(() {
        _settings = results[0] as LimitSettings;
        _countingEnabled = results[1] as bool;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _errorMessage = null;
    });
    try {
      await LimitsChannel.instance.setLimitSettings(_settings);
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Scroll limits saved.')),
      );
    } catch (e) {
      if (!mounted) return;
      final message = e.toString();
      setState(() {
        _saving = false;
        _errorMessage = message;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  Future<void> _openAccessibilitySettings() async {
    try {
      await StatsChannel.instance.openAccessibilitySettings();
    } catch (e) {
      if (!mounted) return;
      final message = e.toString();
      setState(() => _errorMessage = message);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        backgroundColor: AppTheme.background,
        elevation: 0,
        title: const Text(
          'Scroll limits',
          style: TextStyle(
            color: AppTheme.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: _loading
          ? const Center(
              child: CircularProgressIndicator(color: AppTheme.accent),
            )
          : SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_errorMessage != null) ...[
                      _ErrorCard(
                        message: _errorMessage!,
                        onRetry: _load,
                      ),
                      const SizedBox(height: 12),
                    ],
                    if (!_countingEnabled) ...[
                      _EnableCountingCard(
                        onEnableCounting: _openAccessibilitySettings,
                      ),
                      const SizedBox(height: 12),
                    ],
                    _SurfaceSection(
                      title: 'Reels',
                      config: _settings.reels,
                      onChanged: (updated) {
                        setState(() {
                          _settings = _settings.copyWith(reels: updated);
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    _SurfaceSection(
                      title: 'Posts',
                      config: _settings.posts,
                      onChanged: (updated) {
                        setState(() {
                          _settings = _settings.copyWith(posts: updated);
                        });
                      },
                    ),
                    const SizedBox(height: 12),
                    _DailyGoalCard(
                      minutes: _settings.dailyGoalMinutes,
                      onChanged: (minutes) {
                        setState(() {
                          _settings =
                              _settings.copyWith(dailyGoalMinutes: minutes);
                        });
                      },
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _saving ? null : _save,
                        child: Text(_saving ? 'Saving...' : 'Save limits'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

class _SurfaceSection extends StatelessWidget {
  final String title;
  final SurfaceLimitConfig config;
  final ValueChanged<SurfaceLimitConfig> onChanged;

  const _SurfaceSection({
    required this.title,
    required this.config,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isStaged = config.mode == LimitMode.staged;
    final isFreeze = config.limit == 0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: AppTheme.textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Switch(
                value: isStaged,
                activeThumbColor: AppTheme.accent,
                onChanged: (enabled) {
                  onChanged(
                    config.copyWith(
                      mode: enabled ? LimitMode.staged : LimitMode.off,
                    ),
                  );
                },
              ),
            ],
          ),
          Text(
            isStaged ? 'Staged limit enabled' : 'Limit is off',
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 12,
            ),
          ),
          if (isStaged) ...[
            const SizedBox(height: 14),
            _StepperRow(
              label: 'Daily item limit',
              valueText: isFreeze ? 'Freeze' : '${config.limit}',
              helperText: isFreeze
                  ? 'Locked immediately when you open this surface.'
                  : null,
              canDecrement: config.limit > SurfaceLimitConfig.minLimit,
              canIncrement: config.limit < SurfaceLimitConfig.maxLimit,
              onDecrement: () => onChanged(
                config.copyWith(limit: config.limit - 1),
              ),
              onIncrement: () => onChanged(
                config.copyWith(limit: config.limit + 1),
              ),
            ),
            const SizedBox(height: 10),
            _SwitchRow(
              label: 'Allow once-a-day grace (+3)',
              value: config.graceEnabled,
              onChanged: (value) =>
                  onChanged(config.copyWith(graceEnabled: value)),
            ),
            _SwitchRow(
              label: 'Allow task earn (+3)',
              value: config.earnEnabled,
              onChanged: (value) =>
                  onChanged(config.copyWith(earnEnabled: value)),
            ),
          ],
        ],
      ),
    );
  }
}

class _DailyGoalCard extends StatelessWidget {
  final int minutes;
  final ValueChanged<int> onChanged;

  const _DailyGoalCard({
    required this.minutes,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border, width: 1),
      ),
      child: _StepperRow(
        label: 'Daily scroll goal',
        valueText: '$minutes min',
        helperText: 'Used for your dashboard ring and streak.',
        canDecrement: minutes > LimitSettings.minDailyGoalMinutes,
        canIncrement: minutes < LimitSettings.maxDailyGoalMinutes,
        onDecrement: () => onChanged(
          (minutes - 5).clamp(
            LimitSettings.minDailyGoalMinutes,
            LimitSettings.maxDailyGoalMinutes,
          ),
        ),
        onIncrement: () => onChanged(
          (minutes + 5).clamp(
            LimitSettings.minDailyGoalMinutes,
            LimitSettings.maxDailyGoalMinutes,
          ),
        ),
      ),
    );
  }
}

class _StepperRow extends StatelessWidget {
  final String label;
  final String valueText;
  final String? helperText;
  final bool canDecrement;
  final bool canIncrement;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;

  const _StepperRow({
    required this.label,
    required this.valueText,
    required this.helperText,
    required this.canDecrement,
    required this.canIncrement,
    required this.onDecrement,
    required this.onIncrement,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            _StepperButton(
              icon: Icons.remove,
              onPressed: canDecrement ? onDecrement : null,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                valueText,
                style: const TextStyle(
                  color: AppTheme.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            _StepperButton(
              icon: Icons.add,
              onPressed: canIncrement ? onIncrement : null,
            ),
          ],
        ),
        if (helperText != null) ...[
          const SizedBox(height: 6),
          Text(
            helperText!,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 12,
            ),
          ),
        ],
      ],
    );
  }
}

class _StepperButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;

  const _StepperButton({
    required this.icon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(36, 36),
        padding: EdgeInsets.zero,
        side: const BorderSide(color: AppTheme.border),
        foregroundColor: AppTheme.textPrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
      child: Icon(icon, size: 18),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SwitchRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 13,
            ),
          ),
        ),
        Switch(
          value: value,
          activeThumbColor: AppTheme.accent,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class _EnableCountingCard extends StatelessWidget {
  final VoidCallback onEnableCounting;

  const _EnableCountingCard({required this.onEnableCounting});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Enable reel and post counting',
            style: TextStyle(
              color: AppTheme.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Optional accessibility service counts reels and posts only. On Android 13+ sideloaded builds, open App info -> three dots -> Allow restricted settings first.',
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton(
            onPressed: onEnableCounting,
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppTheme.border),
              foregroundColor: AppTheme.textPrimary,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text('Open Accessibility Settings'),
          ),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorCard({
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.accent, width: 1),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppTheme.accent,
                fontSize: 13,
              ),
            ),
          ),
          const SizedBox(width: 12),
          OutlinedButton(
            onPressed: onRetry,
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppTheme.border),
              foregroundColor: AppTheme.textPrimary,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

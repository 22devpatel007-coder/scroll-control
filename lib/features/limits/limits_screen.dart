import 'package:flutter/material.dart';
import '../../core/channels/limits_channel.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/section_header.dart';
import '../../models/limit_settings.dart';

class LimitsScreen extends StatefulWidget {
  const LimitsScreen({super.key});

  @override
  State<LimitsScreen> createState() => _LimitsScreenState();
}

class _LimitsScreenState extends State<LimitsScreen> {
  static const int _stepMinutes = 5;

  LimitSettings _settings = LimitSettings.defaults();
  int _savedMinutes = LimitSettings.defaultDailyGoalMinutes;
  bool _loading = true;
  bool _saving = false;
  bool _loadFailed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadFailed = false;
    });
    try {
      final settings = await LimitsChannel.instance.getLimitSettings();
      if (!mounted) return;
      setState(() {
        _settings = settings;
        _savedMinutes = settings.dailyGoalMinutes;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadFailed = true;
        _loading = false;
      });
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await LimitsChannel.instance.setLimitSettings(_settings);
      if (!mounted) return;
      setState(() {
        _savedMinutes = _settings.dailyGoalMinutes;
        _saving = false;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            duration: Duration(seconds: 5),
            content: Text('Goal saved'),
          ),
        );
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            duration: Duration(seconds: 5),
            content: Text("Couldn't save your goal. Please try again."),
          ),
        );
    }
  }

  void _updateMinutes(int next) {
    final clamped = next.clamp(
      LimitSettings.minDailyGoalMinutes,
      LimitSettings.maxDailyGoalMinutes,
    );
    setState(() {
      _settings = _settings.copyWith(dailyGoalMinutes: clamped);
    });
  }

  @override
  Widget build(BuildContext context) {
    final minutes = _settings.dailyGoalMinutes;
    final canDecrement = minutes > LimitSettings.minDailyGoalMinutes;
    final canIncrement = minutes < LimitSettings.maxDailyGoalMinutes;
    final isChanged = minutes != _savedMinutes;

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: _loading
            ? const Center(
                child: CircularProgressIndicator(color: AppTheme.textSecondary),
              )
            : Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTheme.screenPaddingH,
                  AppTheme.screenPaddingTop,
                  AppTheme.screenPaddingH,
                  AppTheme.space24,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader(),
                    const SizedBox(height: AppTheme.dashboardGap),
                    if (_loadFailed) ...[
                      Text(
                        "Couldn't load your goal.",
                        style: AppTheme.body.copyWith(
                          color: AppTheme.dangerText,
                        ),
                      ),
                      const SizedBox(height: AppTheme.space12),
                      OutlinedButton(
                        onPressed: _load,
                        child: const Text('Retry'),
                      ),
                    ] else ...[
                      const SectionHeader(title: 'Daily scroll goal'),
                      const SizedBox(height: AppTheme.space4),
                      Text(
                        'Feedlock counts your time on Instagram against this goal.',
                        style: AppTheme.caption,
                      ),
                      const SizedBox(height: AppTheme.space24),
                      const Divider(),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppTheme.space20,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _StepperIconButton(
                              icon: Icons.remove,
                              tooltip: 'Decrease goal',
                              onPressed: canDecrement
                                  ? () => _updateMinutes(minutes - _stepMinutes)
                                  : null,
                            ),
                            Semantics(
                              label: 'Daily scroll goal $minutes minutes',
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.baseline,
                                textBaseline: TextBaseline.alphabetic,
                                children: [
                                  Text('$minutes', style: AppTheme.value),
                                  const SizedBox(width: AppTheme.space4),
                                  Text('min', style: AppTheme.unit),
                                ],
                              ),
                            ),
                            _StepperIconButton(
                              icon: Icons.add,
                              tooltip: 'Increase goal',
                              onPressed: canIncrement
                                  ? () => _updateMinutes(minutes + _stepMinutes)
                                  : null,
                            ),
                          ],
                        ),
                      ),
                      const Divider(),
                      const Spacer(),
                      ElevatedButton(
                        onPressed: (_saving || !isChanged) ? null : _save,
                        child: Text(_saving ? 'Saving...' : 'Save goal'),
                      ),
                    ],
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildHeader() {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.pop(context),
            tooltip: 'Back',
            constraints: const BoxConstraints(
              minWidth: AppTheme.touchTargetMin,
              minHeight: AppTheme.touchTargetMin,
            ),
            icon: const Icon(
              Icons.arrow_back,
              color: AppTheme.textPrimary,
            ),
          ),
          const SizedBox(width: AppTheme.space4),
          Expanded(
            child: Semantics(
              header: true,
              child: Text('Limits', style: AppTheme.title),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepperIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  const _StepperIconButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      constraints: const BoxConstraints(
        minWidth: AppTheme.touchTargetMin,
        minHeight: AppTheme.touchTargetMin,
      ),
      style: IconButton.styleFrom(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTheme.radiusBanner),
          side: BorderSide(
            color: enabled ? AppTheme.border : AppTheme.divider,
            width: AppTheme.borderWidth,
          ),
        ),
      ),
      icon: Icon(
        icon,
        color: enabled ? AppTheme.textPrimary : AppTheme.mutedFill,
      ),
    );
  }
}

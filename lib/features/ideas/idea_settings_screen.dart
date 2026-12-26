import 'package:flutter/material.dart';
import '../../core/channels/idea_channel.dart';
import '../../core/channels/permission_channel.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_card.dart';
import '../../models/idea_settings.dart';

class IdeaSettingsScreen extends StatefulWidget {
  const IdeaSettingsScreen({super.key});

  @override
  State<IdeaSettingsScreen> createState() => _IdeaSettingsScreenState();
}

class _IdeaSettingsScreenState extends State<IdeaSettingsScreen>
    with WidgetsBindingObserver {
  static const int _minSlots = 1;
  static const int _maxSlots = 5;
  static const int _firstAddedSlot = 1020; // 17:00
  static const int _secondAddedSlot = 1320; // 22:00

  IdeaSettings _settings = IdeaSettings.defaults;
  bool _loading = true;
  bool _saving = false;
  bool _sendingTest = false;
  bool _loadFailed = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        !_loading &&
        !_saving &&
        !_loadFailed) {
      _refreshSilently();
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _loadFailed = false;
      _loadError = null;
    });
    try {
      final settings = await IdeaChannel.instance.getIdeaSettings();
      if (!mounted) return;
      setState(() {
        _settings = _withSortedTimes(settings);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadFailed = true;
        _loadError = IdeaChannel.mapError(e);
        _loading = false;
      });
    }
  }

  Future<void> _refreshSilently() async {
    try {
      final settings = await IdeaChannel.instance.getIdeaSettings();
      if (!mounted || _saving) return;
      setState(() {
        _settings = _withSortedTimes(settings);
      });
    } catch (_) {
      // Ignore silent refresh failures on resume.
    }
  }

  IdeaSettings _withSortedTimes(IdeaSettings settings) {
    final sorted = List<int>.from(settings.times)..sort();
    return settings.copyWith(times: sorted);
  }

  Future<void> _saveSettings({
    required bool captureEnabled,
    required bool remindersEnabled,
    required List<int> times,
  }) async {
    final sorted = List<int>.from(times)..sort();
    setState(() => _saving = true);
    try {
      final saved = await IdeaChannel.instance.saveIdeaSettings(
        captureEnabled: captureEnabled,
        remindersEnabled: remindersEnabled,
        times: sorted,
      );
      if (!mounted) return;
      setState(() {
        _settings = _withSortedTimes(saved);
        _saving = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _showSnackBar(IdeaChannel.mapError(e));
    }
  }

  void _onToggleCapture(bool value) {
    if (_saving) return;
    if (value && !_settings.notificationsAllowed) {
      PermissionChannel.openNotificationSettings();
    }
    _saveSettings(
      captureEnabled: value,
      remindersEnabled: _settings.remindersEnabled,
      times: _settings.times,
    );
  }

  void _onToggleReminders(bool value) {
    if (_saving) return;
    if (value && !_settings.notificationsAllowed) {
      PermissionChannel.openNotificationSettings();
    }
    _saveSettings(
      captureEnabled: _settings.captureEnabled,
      remindersEnabled: value,
      times: _settings.times,
    );
  }

  int _nextDefaultSlot(List<int> existing) {
    if (!existing.contains(_firstAddedSlot)) return _firstAddedSlot;
    if (!existing.contains(_secondAddedSlot)) return _secondAddedSlot;
    var candidate = _secondAddedSlot;
    for (var i = 0; i < 24; i++) {
      candidate = (candidate + 60) % 1440;
      if (!existing.contains(candidate)) return candidate;
    }
    for (var m = 0; m < 1440; m++) {
      if (!existing.contains(m)) return m;
    }
    return _firstAddedSlot;
  }

  void _addTimeSlot() {
    if (_saving || _settings.times.length >= _maxSlots) return;
    final next = List<int>.from(_settings.times)..sort();
    next.add(_nextDefaultSlot(next));
    next.sort();
    _saveSettings(
      captureEnabled: _settings.captureEnabled,
      remindersEnabled: _settings.remindersEnabled,
      times: next,
    );
  }

  void _removeTimeSlot() {
    if (_saving || _settings.times.length <= _minSlots) return;
    final next = List<int>.from(_settings.times)..sort();
    next.removeLast();
    _saveSettings(
      captureEnabled: _settings.captureEnabled,
      remindersEnabled: _settings.remindersEnabled,
      times: next,
    );
  }

  Future<void> _pickTime(int index) async {
    if (_saving) return;
    final sorted = List<int>.from(_settings.times)..sort();
    if (index < 0 || index >= sorted.length) return;

    final currentMinutes = sorted[index];
    final initial = TimeOfDay(
      hour: currentMinutes ~/ 60,
      minute: currentMinutes % 60,
    );

    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
    );
    if (picked == null || !mounted) return;

    final pickedMinutes = picked.hour * 60 + picked.minute;
    if (pickedMinutes == currentMinutes) return;

    for (var i = 0; i < sorted.length; i++) {
      if (i != index && sorted[i] == pickedMinutes) {
        _showSnackBar('Time already added');
        return;
      }
    }

    sorted[index] = pickedMinutes;
    sorted.sort();
    await _saveSettings(
      captureEnabled: _settings.captureEnabled,
      remindersEnabled: _settings.remindersEnabled,
      times: sorted,
    );
  }

  Future<void> _sendTestNotification() async {
    if (_saving || _sendingTest) return;
    setState(() => _sendingTest = true);
    try {
      final sent = await IdeaChannel.instance.sendTestIdeaNotification();
      if (!mounted) return;
      setState(() => _sendingTest = false);
      if (sent) {
        _showSnackBar('Test notification sent.');
      } else {
        _showSnackBar('Notifications are blocked.');
        _refreshSilently();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _sendingTest = false);
      _showSnackBar(IdeaChannel.mapError(e));
    }
  }

  void _showSnackBar(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 5),
          content: Text(message),
        ),
      );
  }

  String _formatMinutes(BuildContext context, int minutesOfDay) {
    final safeMinutes = minutesOfDay.clamp(0, 1439);
    return TimeOfDay(
      hour: safeMinutes ~/ 60,
      minute: safeMinutes % 60,
    ).format(context);
  }

  String _formatNextReminder(BuildContext context, int? nextReminderAt) {
    if (nextReminderAt == null) return 'Not scheduled';
    final dt = DateTime.fromMillisecondsSinceEpoch(nextReminderAt);
    return 'Next: ${TimeOfDay.fromDateTime(dt).format(context)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppTheme.screenPaddingH,
                AppTheme.screenPaddingTop,
                AppTheme.screenPaddingH,
                AppTheme.space16,
              ),
              child: _buildHeader(),
            ),
            Expanded(
              child: _buildBody(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppTheme.touchTargetMin),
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
              child: Text(
                'Idea settings',
                style: AppTheme.title,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: AppTheme.textSecondary),
      );
    }

    if (_loadFailed) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.screenPaddingH,
          AppTheme.space8,
          AppTheme.screenPaddingH,
          AppTheme.space24,
        ),
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _loadError ?? 'Something went wrong. Please try again.',
                  style: AppTheme.body.copyWith(color: AppTheme.dangerText),
                ),
                const SizedBox(height: AppTheme.space12),
                OutlinedButton(
                  onPressed: _load,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(
                      double.infinity,
                      AppTheme.bannerButtonHeight,
                    ),
                  ),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ],
      );
    }

    final times = _settings.times;
    final canDecrement = !_saving && times.length > _minSlots;
    final canIncrement = !_saving && times.length < _maxSlots;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppTheme.screenPaddingH,
        AppTheme.space8,
        AppTheme.screenPaddingH,
        AppTheme.space24,
      ),
      children: [
        if (!_settings.notificationsAllowed) ...[
          _buildBlockedBanner(),
          const SizedBox(height: AppTheme.space12),
        ],
        _SwitchRowCard(
          title: 'Capture notification',
          helper: 'Type ideas from the notification shade',
          value: _settings.captureEnabled,
          onChanged: _saving ? null : _onToggleCapture,
        ),
        const SizedBox(height: AppTheme.space12),
        _SwitchRowCard(
          title: 'Remind me',
          helper: 'Only for ideas without details',
          value: _settings.remindersEnabled,
          onChanged: _saving ? null : _onToggleReminders,
        ),
        if (_settings.remindersEnabled) ...[
          const SizedBox(height: AppTheme.space12),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Times per day', style: AppTheme.item),
                          const SizedBox(height: AppTheme.space4),
                          Text(
                            _formatNextReminder(
                              context,
                              _settings.nextReminderAt,
                            ),
                            style: AppTheme.caption,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppTheme.space16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _StepperIconButton(
                      icon: Icons.remove,
                      tooltip: 'Decrease times per day',
                      onPressed: canDecrement ? _removeTimeSlot : null,
                    ),
                    Expanded(
                      child: Semantics(
                        label: '${times.length} times per day',
                        child: Text(
                          '${times.length}',
                          style: AppTheme.value,
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                    _StepperIconButton(
                      icon: Icons.add,
                      tooltip: 'Increase times per day',
                      onPressed: canIncrement ? _addTimeSlot : null,
                    ),
                  ],
                ),
                const SizedBox(height: AppTheme.space16),
                for (var i = 0; i < times.length; i++) ...[
                  const Divider(),
                  _TimeRow(
                    label: _formatMinutes(context, times[i]),
                    onTap: _saving ? null : () => _pickTime(i),
                  ),
                ],
                const Divider(),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppTheme.space20),
        OutlinedButton(
          onPressed: (_saving || _sendingTest) ? null : _sendTestNotification,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(double.infinity, AppTheme.buttonHeight),
          ),
          child: const Text('Send test notification'),
        ),
      ],
    );
  }

  Widget _buildBlockedBanner() {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(
                Icons.notifications_off_outlined,
                color: AppTheme.warning,
              ),
              const SizedBox(width: AppTheme.space12),
              Expanded(
                child: Text(
                  'Notifications are blocked',
                  style: AppTheme.item,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppTheme.space12),
          OutlinedButton(
            onPressed: _saving ? null : PermissionChannel.openNotificationSettings,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(
                double.infinity,
                AppTheme.bannerButtonHeight,
              ),
            ),
            child: const Text('Fix'),
          ),
        ],
      ),
    );
  }
}

class _SwitchRowCard extends StatelessWidget {
  final String title;
  final String helper;
  final bool value;
  final ValueChanged<bool>? onChanged;

  const _SwitchRowCard({
    required this.title,
    required this.helper,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTheme.item),
                const SizedBox(height: AppTheme.space4),
                Text(helper, style: AppTheme.caption),
              ],
            ),
          ),
          const SizedBox(width: AppTheme.space12),
          Switch(
            value: value,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _TimeRow extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;

  const _TimeRow({
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppTheme.radiusInput),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppTheme.touchTargetMin),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppTheme.space12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: AppTheme.item,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppTheme.space8),
              const Icon(
                Icons.chevron_right,
                size: 20,
                color: AppTheme.textSecondary,
              ),
            ],
          ),
        ),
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

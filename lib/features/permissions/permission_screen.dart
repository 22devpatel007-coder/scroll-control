import 'package:flutter/material.dart';
import '../../core/channels/permission_channel.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/feedlock_logo.dart';
import '../../core/widgets/list_row.dart';

class PermissionScreen extends StatefulWidget {
  final VoidCallback onAllGranted;

  const PermissionScreen({super.key, required this.onAllGranted});

  @override
  State<PermissionScreen> createState() => _PermissionScreenState();
}

class _PermissionScreenState extends State<PermissionScreen>
    with WidgetsBindingObserver {
  final Map<String, bool> _status = {
    for (final type in PermissionType.all) type: false,
  };

  static const Map<String, String> _labels = {
    PermissionType.usageAccess: 'Usage Access',
    PermissionType.overlay: 'Display Over Other Apps',
    PermissionType.batteryOptimization: 'Ignore Battery Optimization',
    PermissionType.notifications: 'Notifications',
    PermissionType.exactAlarm: 'Exact Alarms (for task reminders)',
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshAll();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshAll();
    }
  }

  Future<void> _refreshAll() async {
    for (final type in PermissionType.all) {
      final granted = await PermissionChannel.isGranted(type);
      if (mounted) setState(() => _status[type] = granted);
    }
  }

  bool get _requiredGranted =>
      PermissionType.required.every((type) => _status[type] == true);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppTheme.screenPaddingH,
            AppTheme.screenPaddingTop,
            AppTheme.screenPaddingH,
            AppTheme.space24,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Row(
                  children: [
                    const FeedlockLogo(size: 22),
                    const SizedBox(width: AppTheme.space8),
                    Flexible(
                      child: Text(
                        'Feedlock',
                        style: AppTheme.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppTheme.space8),
              Text(
                'Grant all permissions to start monitoring.',
                style: AppTheme.caption,
              ),
              const SizedBox(height: AppTheme.space24),
              Expanded(
                child: ListView.builder(
                  itemCount: PermissionType.all.length,
                  itemBuilder: (context, index) {
                    final type = PermissionType.all[index];
                    final isOptional = type == PermissionType.exactAlarm;
                    return ListRow(
                      minHeight: 56,
                      isLast: index == PermissionType.all.length - 1,
                      child: _PermissionRow(
                        label: _labels[type]!,
                        granted: _status[type]!,
                        isOptional: isOptional,
                        onEnable: () => PermissionChannel.request(type),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: AppTheme.space16),
              ElevatedButton(
                onPressed: _requiredGranted ? widget.onAllGranted : null,
                child: const Text('Continue'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PermissionRow extends StatelessWidget {
  final String label;
  final bool granted;
  final bool isOptional;
  final VoidCallback onEnable;

  const _PermissionRow({
    required this.label,
    required this.granted,
    this.isOptional = false,
    required this.onEnable,
  });

  @override
  Widget build(BuildContext context) {
    final String statusText;
    final Color statusColor;
    if (granted) {
      statusText = 'Granted';
      statusColor = AppTheme.success;
    } else if (isOptional) {
      statusText = 'Optional';
      statusColor = AppTheme.textSecondary;
    } else {
      statusText = 'Required';
      statusColor = AppTheme.dangerText;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppTheme.space12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                granted
                    ? Icons.check_circle_outline
                    : Icons.radio_button_unchecked,
                size: 20,
                color: granted ? AppTheme.success : AppTheme.textSecondary,
              ),
              const SizedBox(width: AppTheme.space12),
              Expanded(
                child: Text(label, style: AppTheme.item),
              ),
              const SizedBox(width: AppTheme.space8),
              Text(
                statusText,
                style: AppTheme.caption.copyWith(color: statusColor),
              ),
            ],
          ),
          if (!granted) ...[
            const SizedBox(height: AppTheme.space12),
            ElevatedButton(
              onPressed: onEnable,
              child: const Text('Enable'),
            ),
          ],
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme/app_theme.dart';
import '../../core/channels/permission_channel.dart';

class PermissionScreen extends StatefulWidget {
  final VoidCallback onAllGranted;

  const PermissionScreen({super.key, required this.onAllGranted});

  @override
  State<PermissionScreen> createState() => _PermissionScreenState();
}

class _PermissionScreenState extends State<PermissionScreen> with WidgetsBindingObserver {
  final Map<String, bool> _status = {
    for (final type in PermissionType.all) type: false,
  };

  static const Map<String, String> _labels = {
    PermissionType.usageAccess: 'Usage Access',
    PermissionType.overlay: 'Display Over Other Apps',
    PermissionType.batteryOptimization: 'Ignore Battery Optimization',
    PermissionType.notifications: 'Notifications',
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
    // User may have granted a permission in Settings and returned — re-check.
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

  bool get _allGranted => _status.values.every((granted) => granted);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Feedlock', style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 8),
              Text(
                'Grant all permissions to start monitoring.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 24),
              Expanded(
                child: ListView.separated(
                  itemCount: PermissionType.all.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final type = PermissionType.all[index];
                    return _PermissionRow(
                      label: _labels[type]!,
                      granted: _status[type]!,
                      onEnable: () => PermissionChannel.request(type),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _allGranted ? widget.onAllGranted : null,
                  child: const Text('Continue'),
                ),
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
  final VoidCallback onEnable;

  const _PermissionRow({
    required this.label,
    required this.granted,
    required this.onEnable,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Icon(
              granted ? Icons.check_circle : Icons.radio_button_unchecked,
              color: granted ? AppTheme.textPrimary : AppTheme.textSecondary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(label, style: Theme.of(context).textTheme.bodyLarge),
            ),
            if (!granted)
              TextButton(
                onPressed: onEnable,
                child: const Text('Enable'),
              ),
          ],
        ),
      ),
    );
  }
}
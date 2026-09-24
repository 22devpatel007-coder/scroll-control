import 'package:flutter/material.dart';
import 'core/theme/app_theme.dart';
import 'core/channels/monitor_channel.dart';
import 'core/channels/permission_channel.dart';
import 'features/permissions/permission_screen.dart';
import 'features/dashboard/dashboard_screen.dart';

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Feedlock',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.theme,
      home: const _RootGate(),
    );
  }
}

/// Decides which screen to show on launch:
/// - If all permissions are already granted, skip straight to Dashboard
///   (starting monitoring silently in the background).
/// - Otherwise, show the Permission screen.
class _RootGate extends StatefulWidget {
  const _RootGate();

  @override
  State<_RootGate> createState() => _RootGateState();
}

class _RootGateState extends State<_RootGate> {
  bool _monitoringStarted = false;
  bool _checkingInitialPermissions = true;

  @override
  void initState() {
    super.initState();
    _checkInitialPermissions();
  }

  Future<void> _checkInitialPermissions() async {
    final granted = await PermissionChannel.allGranted();
    if (!mounted) return;
    if (granted) {
      await _onAllGranted();
    } else {
      setState(() => _checkingInitialPermissions = false);
    }
  }

  Future<void> _onAllGranted() async {
    try {
      await MonitorChannel.instance.startMonitoring();
    } catch (e, st) {
      debugPrint('startMonitoring failed: $e\n$st');
      // If starting the service fails, still let the user into the
      // dashboard — it will show "Disabled" via isMonitoring and the
      // user can retry (e.g. by killing/reopening the app), rather than
      // getting stuck unable to leave the permission screen.
    }
    if (!mounted) return;
    setState(() {
      _monitoringStarted = true;
      _checkingInitialPermissions = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_checkingInitialPermissions) {
      // No splash/loading screen per PRD — this is just a single blank
      // frame while the native permission check resolves.
      return const Scaffold(body: SizedBox.shrink());
    }
    if (!_monitoringStarted) {
      return PermissionScreen(onAllGranted: _onAllGranted);
    }
    return const DashboardScreen();
  }
}
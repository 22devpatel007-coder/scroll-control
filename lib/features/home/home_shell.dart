import 'package:flutter/material.dart';
import '../../core/channels/todo_channel.dart';
import '../../core/theme/app_theme.dart';
import '../dashboard/dashboard_screen.dart';
import '../limits/limits_screen.dart';
import '../projects/projects_screen.dart';
import '../todo/todo_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _currentIndex = 0;
  late final PageController _pageController;
  final ValueNotifier<String?> _launchIdNotifier = ValueNotifier<String?>(null);
  final ValueNotifier<int> _addTaskTrigger = ValueNotifier<int>(0);
  final ValueNotifier<int> _projectsRefreshTrigger = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pageController = PageController(initialPage: _currentIndex);
    _checkLaunchTodoId();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pageController.dispose();
    _launchIdNotifier.dispose();
    _addTaskTrigger.dispose();
    _projectsRefreshTrigger.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkLaunchTodoId();
    }
  }

  Future<void> _checkLaunchTodoId() async {
    try {
      final launchId = await TodoChannel.instance.getLaunchTodoId();
      if (launchId != null && mounted) {
        if (_currentIndex != 1) {
          setState(() => _currentIndex = 1);
          _pageController.jumpToPage(1);
        }
        _launchIdNotifier.value = launchId;
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            duration: Duration(seconds: 5),
            content: Text("Couldn't load your tasks. Please try again."),
          ),
        );
    }
  }

  void _openTasks() {
    if (_currentIndex != 1) {
      setState(() => _currentIndex = 1);
      _pageController.jumpToPage(1);
    }
  }

  void _addTask() {
    _openTasks();
    _addTaskTrigger.value++;
  }

  void _openLimits() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const LimitsScreen()),
    );
  }

  Future<void> _openProjects() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ProjectsScreen()),
    );
    if (mounted) {
      _projectsRefreshTrigger.value++;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: PageView(
        controller: _pageController,
        onPageChanged: (index) {
          setState(() => _currentIndex = index);
        },
        children: [
          DashboardScreen(
            onOpenTasks: _openTasks,
            onAddTask: _addTask,
            onOpenLimits: _openLimits,
            onOpenProjects: _openProjects,
            projectsRefreshTrigger: _projectsRefreshTrigger,
          ),
          TodoScreen(
            launchIdNotifier: _launchIdNotifier,
            addTaskTrigger: _addTaskTrigger,
          ),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(
            top: BorderSide(
              color: AppTheme.divider,
              width: AppTheme.borderWidth,
            ),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _currentIndex,
          onDestinationSelected: (index) {
            setState(() => _currentIndex = index);
            _pageController.jumpToPage(index);
          },
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              label: 'Dashboard',
            ),
            NavigationDestination(
              icon: Icon(Icons.task_alt),
              label: 'Tasks',
            ),
          ],
        ),
      ),
    );
  }
}

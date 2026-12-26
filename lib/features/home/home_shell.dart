import 'package:flutter/material.dart';
import '../../core/channels/idea_channel.dart';
import '../../core/channels/todo_channel.dart';
import '../../core/theme/app_theme.dart';
import '../dashboard/dashboard_screen.dart';
import '../limits/limits_screen.dart';
import '../projects/project_detail_screen.dart';
import '../projects/projects_screen.dart';
import '../todo/todo_screen.dart';
import '../usage/usage_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  static const int _homeTabIndex = 0;
  static const int _projectsTabIndex = 1;
  static const int _tasksTabIndex = 2;

  int _currentIndex = _homeTabIndex;
  late final PageController _pageController;
  final ValueNotifier<String?> _launchIdNotifier = ValueNotifier<String?>(null);
  final ValueNotifier<int> _addTaskTrigger = ValueNotifier<int>(0);
  final ValueNotifier<int> _homeRefreshTrigger = ValueNotifier<int>(0);
  final ValueNotifier<int> _projectsTabRefreshTrigger = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pageController = PageController(initialPage: _currentIndex);
    _checkLaunchTodoId();
    _checkLaunchIdeaId();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pageController.dispose();
    _launchIdNotifier.dispose();
    _addTaskTrigger.dispose();
    _homeRefreshTrigger.dispose();
    _projectsTabRefreshTrigger.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkLaunchTodoId();
      _checkLaunchIdeaId();
    }
  }

  void _notifyTabRefresh(int index) {
    if (index == _homeTabIndex) {
      _homeRefreshTrigger.value++;
    } else if (index == _projectsTabIndex) {
      _projectsTabRefreshTrigger.value++;
    }
  }

  void _selectTab(int index, {bool forceRefresh = false}) {
    final changed = _currentIndex != index;
    if (changed) {
      setState(() => _currentIndex = index);
      if (_pageController.hasClients) {
        _pageController.jumpToPage(index);
      } else {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _pageController.hasClients) {
            _pageController.jumpToPage(_currentIndex);
          }
        });
      }
      _notifyTabRefresh(index);
    } else if (forceRefresh) {
      _notifyTabRefresh(index);
    }
  }

  Future<void> _checkLaunchTodoId() async {
    try {
      final launchId = await TodoChannel.instance.getLaunchTodoId();
      if (launchId != null && mounted) {
        _selectTab(_tasksTabIndex);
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

  Future<void> _checkLaunchIdeaId() async {
    try {
      final ideaId = await IdeaChannel.instance.consumeLaunchIdea();
      if (ideaId != null && ideaId.isNotEmpty && mounted) {
        _openProjectDetail(ideaId);
      }
    } catch (_) {
      // Ignore silently when launch idea cannot be read.
    }
  }

  void _openTasks() {
    _selectTab(_tasksTabIndex);
  }

  void _addTask() {
    _openTasks();
    _addTaskTrigger.value++;
  }

  void _openProjectsTab() {
    _selectTab(_projectsTabIndex, forceRefresh: true);
  }

  Future<void> _openUsage() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => UsageScreen(onOpenLimits: _openLimits),
      ),
    );
    if (mounted) {
      _homeRefreshTrigger.value++;
      _projectsTabRefreshTrigger.value++;
    }
  }

  void _openLimits() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const LimitsScreen()),
    );
  }

  Future<void> _openProjectDetail(String projectId) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProjectDetailScreen(
          projectId: projectId,
          onOpenTasks: _openTasks,
        ),
      ),
    );
    if (mounted) {
      _homeRefreshTrigger.value++;
      _projectsTabRefreshTrigger.value++;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: PageView(
        controller: _pageController,
        onPageChanged: (index) {
          if (_currentIndex == index) return;
          setState(() => _currentIndex = index);
          _notifyTabRefresh(index);
        },
        children: [
          DashboardScreen(
            onOpenUsage: _openUsage,
            onOpenTasks: _openTasks,
            onAddTask: _addTask,
            onOpenProjectsTab: _openProjectsTab,
            onOpenProjectDetail: _openProjectDetail,
            projectsRefreshTrigger: _homeRefreshTrigger,
          ),
          ProjectsScreen(
            showBackButton: false,
            onOpenProjectDetail: _openProjectDetail,
            refreshTrigger: _projectsTabRefreshTrigger,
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
          onDestinationSelected: _selectTab,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.folder_outlined),
              selectedIcon: Icon(Icons.folder),
              label: 'Projects',
            ),
            NavigationDestination(
              icon: Icon(Icons.task_alt_outlined),
              selectedIcon: Icon(Icons.task_alt),
              label: 'Tasks',
            ),
          ],
        ),
      ),
    );
  }
}

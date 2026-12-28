enum ProjectStatus {
  idea(0, 'Idea'),
  building(1, 'Building'),
  done(2, 'Done');

  final int value;
  final String label;

  const ProjectStatus(this.value, this.label);

  static ProjectStatus fromValue(int? value) {
    switch (value) {
      case 1:
        return ProjectStatus.building;
      case 2:
        return ProjectStatus.done;
      case 0:
      default:
        return ProjectStatus.idea;
    }
  }
}

class ProjectStep {
  final String id;
  final String text;
  final bool done;
  final bool taskPending;

  const ProjectStep({
    required this.id,
    required this.text,
    this.done = false,
    this.taskPending = false,
  });

  ProjectStep copyWith({
    String? id,
    String? text,
    bool? done,
    bool? taskPending,
  }) {
    return ProjectStep(
      id: id ?? this.id,
      text: text ?? this.text,
      done: done ?? this.done,
      taskPending: taskPending ?? this.taskPending,
    );
  }

  factory ProjectStep.fromMap(Map<dynamic, dynamic> map) {
    return ProjectStep(
      id: map['id']?.toString() ?? '',
      text: map['text']?.toString() ?? '',
      done: map['done'] == true,
      taskPending: map['taskPending'] == true,
    );
  }

  Map<String, Object?> toSaveMap() {
    final map = <String, Object?>{
      'text': text,
      'done': done,
    };
    if (id.isNotEmpty) {
      map['id'] = id;
    }
    return map;
  }
}

class Project {
  final String id;
  final String title;
  final String understanding;
  final ProjectStatus status;
  final int createdAt;
  final List<ProjectStep> steps;

  const Project({
    required this.id,
    required this.title,
    this.understanding = '',
    this.status = ProjectStatus.idea,
    this.createdAt = 0,
    this.steps = const [],
  });

  int get doneCount => steps.where((s) => s.done).length;
  int get totalCount => steps.length;
  double get progress => totalCount == 0 ? 0.0 : doneCount / totalCount;
  String get progressLabel => '$doneCount of $totalCount';

  ProjectStep? get nextStep {
    for (final step in steps) {
      if (!step.done) return step;
    }
    return null;
  }

  factory Project.fromMap(Map<dynamic, dynamic> map) {
    final rawStatus = map['status'];
    final statusValue = rawStatus is num ? rawStatus.toInt() : null;
    final rawCreatedAt = map['createdAt'];
    final rawSteps = map['steps'];
    final steps = rawSteps is List
        ? rawSteps
            .whereType<Map<dynamic, dynamic>>()
            .map(ProjectStep.fromMap)
            .toList()
        : const <ProjectStep>[];

    return Project(
      id: map['id']?.toString() ?? '',
      title: map['title']?.toString() ?? '',
      understanding: map['understanding']?.toString() ?? '',
      status: ProjectStatus.fromValue(statusValue),
      createdAt: rawCreatedAt is num ? rawCreatedAt.toInt() : 0,
      steps: steps,
    );
  }
}

class ProjectList {
  final String? activeId;
  final List<Project> projects;

  const ProjectList({
    this.activeId,
    this.projects = const [],
  });

  static const ProjectList empty = ProjectList();

  Project? get activeProject {
    if (activeId == null) return null;
    for (final project in projects) {
      if (project.id == activeId) return project;
    }
    return null;
  }

  bool isPinnedActive(Project project) {
    return activeId != null &&
        project.id == activeId &&
        project.status != ProjectStatus.done;
  }

  Project? get dashboardProject {
    if (projects.isEmpty) return null;

    if (activeId != null) {
      for (final project in projects) {
        if (isPinnedActive(project)) return project;
      }
    }

    Project? newestMatching(bool Function(Project project) test) {
      Project? best;
      for (final project in projects) {
        if (!test(project)) continue;
        if (best == null || project.createdAt > best.createdAt) {
          best = project;
        }
      }
      return best;
    }

    return newestMatching(
          (p) => p.status == ProjectStatus.building && p.nextStep != null,
        ) ??
        newestMatching((p) => p.status == ProjectStatus.building) ??
        newestMatching((p) => p.status == ProjectStatus.idea) ??
        newestMatching((p) => p.status == ProjectStatus.done);
  }

  factory ProjectList.fromMap(Map<dynamic, dynamic> map) {
    final rawActiveId = map['activeId'];
    final activeId =
        rawActiveId is String && rawActiveId.isNotEmpty ? rawActiveId : null;
    final rawProjects = map['projects'];
    final projects = rawProjects is List
        ? rawProjects
            .whereType<Map<dynamic, dynamic>>()
            .map(Project.fromMap)
            .toList()
        : const <Project>[];

    return ProjectList(
      activeId: activeId,
      projects: projects,
    );
  }
}

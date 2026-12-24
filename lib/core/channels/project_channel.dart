import 'package:flutter/services.dart';
import '../../models/project.dart';

class ProjectChannelException implements Exception {
  final String code;
  final String message;

  ProjectChannelException(this.code, this.message);

  @override
  String toString() => 'ProjectChannelException($code): $message';
}

class ProjectChannel {
  ProjectChannel._();
  static final ProjectChannel instance = ProjectChannel._();

  static const MethodChannel _channel =
      MethodChannel('com.devpatel.feedlock/monitor');

  Future<ProjectList> getProjects() async {
    final result =
        await _channel.invokeMethod<Map<dynamic, dynamic>>('getProjects');
    if (result == null) {
      throw ProjectChannelException('STORAGE', "Couldn't read saved projects.");
    }
    return ProjectList.fromMap(result);
  }

  Future<Project> saveProject({
    String? id,
    required String title,
    String understanding = '',
    ProjectStatus status = ProjectStatus.idea,
    List<ProjectStep> steps = const [],
  }) async {
    final args = <String, Object?>{
      if (id != null && id.isNotEmpty) 'id': id,
      'title': title,
      'understanding': understanding,
      'status': status.value,
      'steps': steps.map((s) => s.toSaveMap()).toList(),
    };
    final result =
        await _channel.invokeMethod<Map<dynamic, dynamic>>('saveProject', args);
    if (result == null) {
      throw ProjectChannelException('STORAGE', "Couldn't save project.");
    }
    return Project.fromMap(result);
  }

  Future<bool> deleteProject(String id) async {
    final result =
        await _channel.invokeMethod<bool>('deleteProject', {'id': id});
    if (result == null) {
      throw ProjectChannelException('STORAGE', "Couldn't delete project.");
    }
    return result;
  }

  Future<bool> setActiveProject(String? id) async {
    final result =
        await _channel.invokeMethod<bool>('setActiveProject', {'id': id});
    if (result == null) {
      throw ProjectChannelException(
          'STORAGE', "Couldn't update active project.");
    }
    return result;
  }

  Future<Project> setStepDone({
    required String projectId,
    required String stepId,
    required bool done,
  }) async {
    final result = await _channel.invokeMethod<Map<dynamic, dynamic>>(
      'setProjectStepDone',
      {'projectId': projectId, 'stepId': stepId, 'done': done},
    );
    if (result == null) {
      throw ProjectChannelException('STORAGE', "Couldn't update step.");
    }
    return Project.fromMap(result);
  }

  Future<bool> addNextStepToTasks(String projectId) async {
    final result = await _channel.invokeMethod<Map<dynamic, dynamic>>(
      'addNextStepToTasks',
      {'projectId': projectId},
    );
    if (result == null || result['added'] is! bool) {
      throw ProjectChannelException(
          'STORAGE', "Couldn't add step to tasks.");
    }
    return result['added'] == true;
  }

  static String mapError(dynamic error) {
    if (error is ProjectChannelException) {
      return error.message;
    }
    if (error is PlatformException) {
      switch (error.code) {
        case 'INVALID_ARG':
          return 'Please check your project details and try again.';
        case 'NOT_FOUND':
          return 'Project not found.';
        case 'LIMIT':
          return 'Project or step limit reached.';
        case 'STORAGE':
          return "Couldn't read saved projects.";
        default:
          return 'Something went wrong. Please try again.';
      }
    }
    return 'Something went wrong. Please try again.';
  }
}

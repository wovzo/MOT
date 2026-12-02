import 'package:dio/dio.dart';
import '../../../../core/network_client.dart';
import '../../../planner/data/planner_local_store.dart';
import '../models/daily_task.dart';

class TaskRepository {
  final NetworkClient _networkClient;
  final PlannerLocalStore _localStore;

  TaskRepository(this._networkClient, [PlannerLocalStore? localStore])
      : _localStore = localStore ?? PlannerLocalStore();

  Future<List<DailyTask>> getTasks({
    String? subjectId,
    String? status,
    String? priority,
    DateTime? dueFrom,
    DateTime? dueTo,
    int? page,
    int? pageSize,
  }) async {
    try {
      await syncPendingTasks();
      final queryParams = <String, dynamic>{};
      if (subjectId != null && subjectId.isNotEmpty) {
        queryParams['subjectId'] = subjectId;
      }
      if (status != null && status.isNotEmpty) {
        queryParams['status'] = status;
      }
      if (priority != null && priority.isNotEmpty) {
        queryParams['priority'] = priority;
      }
      if (dueFrom != null) {
        queryParams['dueFrom'] = dueFrom.toUtc().toIso8601String();
      }
      if (dueTo != null) {
        queryParams['dueTo'] = dueTo.toUtc().toIso8601String();
      }
      if (page != null) queryParams['page'] = page;
      if (pageSize != null) queryParams['pageSize'] = pageSize;

      final response = await _networkClient.dio.get(
        'tasks',
        queryParameters: queryParams.isEmpty ? null : queryParams,
      );
      final List<dynamic> data = response.data;
      final tasks = data.map((json) => DailyTask.fromJson(json)).toList();

      if (queryParams.isEmpty) {
        await _localStore.writeJsonList(
          PlannerLocalStore.tasksCacheKey,
          tasks.map((t) => t.toJson()).toList(),
        );
      }
      return tasks;
    } on DioException catch (e) {
      if (_isOfflineError(e)) {
        final cached = await _getCachedTasks();
        return _filterCachedTasks(
          cached,
          subjectId: subjectId,
          status: status,
          priority: priority,
          dueFrom: dueFrom,
          dueTo: dueTo,
        );
      }
      throw Exception(_extractErrorMessage(e, 'Failed to load tasks'));
    }
  }

  Future<DailyTask> createTask(
    String title,
    String? description, {
    String? subjectId,
    String priority = 'Medium',
    DateTime? dueDate,
    String recurrenceType = 'None',
    String? recurrenceDays,
    DateTime? recurrenceEndDate,
    String? clientTaskId,
  }) async {
    final generatedClientId =
        clientTaskId ?? 'task_${DateTime.now().microsecondsSinceEpoch}';
    final payload = <String, dynamic>{
      'title': title,
      'description': description,
      'subjectId': subjectId,
      'priority': priority,
      'dueDate': dueDate?.toUtc().toIso8601String(),
      'recurrenceType': recurrenceType,
      'recurrenceDays': recurrenceDays,
      'recurrenceEndDate': recurrenceEndDate?.toUtc().toIso8601String(),
      'clientTaskId': generatedClientId,
    };

    try {
      final response = await _networkClient.dio.post('tasks', data: payload);
      final data = response.data;
      final created = data is Map<String, dynamic>
          ? DailyTask.fromJson(data)
          : DailyTask(
              id: data is Map && data['id'] != null
                  ? data['id'].toString()
                  : generatedClientId,
              title: title,
              description: description,
              isCompleted: false,
              createdAt: DateTime.now(),
              subjectId: subjectId,
              priority: priority,
              dueDate: dueDate,
              recurrenceType: recurrenceType,
              recurrenceDays: recurrenceDays,
              recurrenceEndDate: recurrenceEndDate,
              clientTaskId: generatedClientId,
            );
      final cached = await _getCachedTasks();
      cached.insert(0, created);
      await _localStore.writeJsonList(
        PlannerLocalStore.tasksCacheKey,
        cached.map((t) => t.toJson()).toList(),
      );
      return created;
    } on DioException catch (e) {
      if (_isOfflineError(e)) {
        final offlineTask = DailyTask(
          id: generatedClientId,
          title: title,
          description: description,
          isCompleted: false,
          createdAt: DateTime.now(),
          subjectId: subjectId,
          priority: priority,
          dueDate: dueDate,
          recurrenceType: recurrenceType,
          recurrenceDays: recurrenceDays,
          recurrenceEndDate: recurrenceEndDate,
          clientTaskId: generatedClientId,
        );
        final cached = await _getCachedTasks();
        cached.insert(0, offlineTask);
        await _localStore.writeJsonList(
          PlannerLocalStore.tasksCacheKey,
          cached.map((t) => t.toJson()).toList(),
        );
        await _localStore.enqueueMutation({
          'entity': 'task',
          'action': 'create',
          'payload': payload,
        });
        return offlineTask;
      }
      throw Exception(_extractErrorMessage(e, 'Failed to create task'));
    }
  }

  Future<DailyTask> updateTask(
    String id,
    String title,
    String? description, {
    bool? isCompleted,
    String? subjectId,
    String? priority,
    DateTime? dueDate,
    String? recurrenceType,
    String? recurrenceDays,
    DateTime? recurrenceEndDate,
  }) async {
    final payload = <String, dynamic>{
      'title': title,
      'description': description,
    };
    if (isCompleted != null) payload['isCompleted'] = isCompleted;
    if (subjectId != null) payload['subjectId'] = subjectId;
    if (priority != null) payload['priority'] = priority;
    if (dueDate != null) payload['dueDate'] = dueDate.toUtc().toIso8601String();
    if (recurrenceType != null) payload['recurrenceType'] = recurrenceType;
    if (recurrenceDays != null) payload['recurrenceDays'] = recurrenceDays;
    if (recurrenceEndDate != null) {
      payload['recurrenceEndDate'] =
          recurrenceEndDate.toUtc().toIso8601String();
    }

    try {
      final response = await _networkClient.dio.put('tasks/$id', data: payload);
      return DailyTask.fromJson(response.data);
    } on DioException catch (e) {
      throw Exception(_extractErrorMessage(e, 'Failed to update task'));
    }
  }

  Future<void> deleteTask(String id) async {
    try {
      await _networkClient.dio.delete('tasks/$id');
      final cached = await _getCachedTasks();
      cached.removeWhere((t) => t.id == id);
      await _localStore.writeJsonList(
        PlannerLocalStore.tasksCacheKey,
        cached.map((t) => t.toJson()).toList(),
      );
    } on DioException catch (e) {
      throw Exception(_extractErrorMessage(e, 'Failed to delete task'));
    }
  }

  Future<bool> toggleTask(String id) async {
    try {
      final response = await _networkClient.dio.patch('tasks/$id/toggle');
      final data = response.data;
      if (data is Map && data['isCompleted'] is bool) {
        return data['isCompleted'] as bool;
      }
      return false;
    } on DioException catch (e) {
      if (_isOfflineError(e)) {
        final cached = await _getCachedTasks();
        final idx = cached.indexWhere((t) => t.id == id);
        bool nextState = true;
        if (idx >= 0) {
          nextState = !cached[idx].isCompleted;
          cached[idx] = cached[idx].copyWith(isCompleted: nextState);
          await _localStore.writeJsonList(
            PlannerLocalStore.tasksCacheKey,
            cached.map((t) => t.toJson()).toList(),
          );
        }
        await _localStore.enqueueMutation({
          'entity': 'task',
          'action': 'toggle',
          'id': id,
        });
        return nextState;
      }
      throw Exception(_extractErrorMessage(e, 'Failed to toggle task'));
    }
  }

  Future<void> syncPendingTasks() async {
    final queue = await _localStore.getPendingMutations();
    final remaining = <Map<String, dynamic>>[];
    for (final item in queue) {
      if (item['entity'] != 'task') {
        remaining.add(item);
        continue;
      }
      try {
        if (item['action'] == 'create') {
          await _networkClient.dio.post('tasks', data: item['payload']);
        } else if (item['action'] == 'toggle') {
          await _networkClient.dio.patch('tasks/${item['id']}/toggle');
        }
      } catch (_) {
        remaining.add(item);
      }
    }
    if (remaining.length != queue.length) {
      await _localStore.replacePendingMutations(remaining);
    }
  }

  Future<List<DailyTask>> _getCachedTasks() async {
    final raw = await _localStore.readJsonList(PlannerLocalStore.tasksCacheKey);
    return raw.map(DailyTask.fromJson).toList();
  }

  List<DailyTask> _filterCachedTasks(
    List<DailyTask> tasks, {
    String? subjectId,
    String? status,
    String? priority,
    DateTime? dueFrom,
    DateTime? dueTo,
  }) {
    return tasks.where((t) {
      if (subjectId != null && subjectId.isNotEmpty && t.subjectId != subjectId) {
        return false;
      }
      if (priority != null && priority.isNotEmpty && t.priority != priority) {
        return false;
      }
      if (status != null && status.isNotEmpty) {
        final s = status.toLowerCase();
        if (s == 'pending' && t.isCompleted) return false;
        if (s == 'completed' && !t.isCompleted) return false;
        if (s == 'overdue' && !t.isOverdue) return false;
      }
      if (dueFrom != null && (t.dueDate == null || t.dueDate!.isBefore(dueFrom))) {
        return false;
      }
      if (dueTo != null && (t.dueDate == null || t.dueDate!.isAfter(dueTo))) {
        return false;
      }
      return true;
    }).toList();
  }

  bool _isOfflineError(DioException e) {
    return e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.sendTimeout;
  }

  String _extractErrorMessage(DioException e, String defaultMessage) {
    final data = e.response?.data;
    if (data is Map &&
        data['error'] != null &&
        data['error'].toString().isNotEmpty) {
      return data['error'].toString();
    }
    return defaultMessage;
  }
}

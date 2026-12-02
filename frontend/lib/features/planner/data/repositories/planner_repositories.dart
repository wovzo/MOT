import 'package:dio/dio.dart';
import '../../../../core/network_client.dart';
import '../models/exam_model.dart';
import '../models/revision_model.dart';
import '../models/syllabus_model.dart';
import '../planner_local_store.dart';

bool _isOfflineDioError(DioException e) {
  return e.type == DioExceptionType.connectionError ||
      e.type == DioExceptionType.connectionTimeout ||
      e.type == DioExceptionType.receiveTimeout ||
      e.type == DioExceptionType.sendTimeout;
}

String _extractDioError(DioException e, String fallback) {
  final data = e.response?.data;
  if (data is Map &&
      data['error'] != null &&
      data['error'].toString().isNotEmpty) {
    return data['error'].toString();
  }
  return fallback;
}

class ExamRepository {
  final NetworkClient _networkClient;
  final PlannerLocalStore _localStore;

  ExamRepository(this._networkClient, [PlannerLocalStore? localStore])
      : _localStore = localStore ?? PlannerLocalStore();

  Future<List<ExamModel>> getExams() async {
    try {
      await syncPendingExams();
      final response = await _networkClient.dio.get(
        'exams',
        queryParameters: {'timeZoneOffsetMinutes': DateTime.now().timeZoneOffset.inMinutes},
      );
      final List<dynamic> data = response.data;
      final exams = data
          .map((e) => ExamModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      await _localStore.writeJsonList(
        PlannerLocalStore.examsCacheKey,
        exams.map((e) => e.toJson()).toList(),
      );
      return exams;
    } on DioException catch (e) {
      if (_isOfflineDioError(e)) {
        final raw =
            await _localStore.readJsonList(PlannerLocalStore.examsCacheKey);
        return raw.map(ExamModel.fromJson).toList();
      }
      throw Exception(_extractDioError(e, 'Failed to load exams'));
    }
  }

  Future<ExamModel> createExam({
    required String name,
    String? description,
    String? subjectId,
    required DateTime examDate,
    int targetHours = 0,
  }) async {
    final payload = {
      'name': name,
      'description': description,
      'subjectId': subjectId,
      'examDate': examDate.toUtc().toIso8601String(),
      'targetHours': targetHours,
      'timeZoneOffsetMinutes': DateTime.now().timeZoneOffset.inMinutes,
    };

    try {
      final response = await _networkClient.dio.post('exams', data: payload);
      final created = ExamModel.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
      final cached =
          (await _localStore.readJsonList(PlannerLocalStore.examsCacheKey))
              .map(ExamModel.fromJson)
              .toList();
      cached.add(created);
      await _localStore.writeJsonList(
        PlannerLocalStore.examsCacheKey,
        cached.map((e) => e.toJson()).toList(),
      );
      return created;
    } on DioException catch (e) {
      if (_isOfflineDioError(e)) {
        final offline = ExamModel(
          id: 'offline_exam_${DateTime.now().microsecondsSinceEpoch}',
          name: name,
          description: description,
          subjectId: subjectId,
          examDate: examDate,
          targetHours: targetHours,
        ).copyWith(examDate: examDate);
        final cached =
            (await _localStore.readJsonList(PlannerLocalStore.examsCacheKey))
                .map(ExamModel.fromJson)
                .toList();
        cached.add(offline);
        await _localStore.writeJsonList(
          PlannerLocalStore.examsCacheKey,
          cached.map((e) => e.toJson()).toList(),
        );
        await _localStore.enqueueMutation({
          'entity': 'exam',
          'action': 'create',
          'payload': payload,
        });
        return offline;
      }
      throw Exception(_extractDioError(e, 'Failed to create exam'));
    }
  }

  Future<ExamModel> updateExam({
    required String id,
    required String name,
    String? description,
    String? subjectId,
    required DateTime examDate,
    int targetHours = 0,
    bool? isCompleted,
  }) async {
    try {
      final response = await _networkClient.dio.put(
        'exams/$id',
        data: {
          'name': name,
          'description': description,
          'subjectId': subjectId,
          'examDate': examDate.toUtc().toIso8601String(),
          'targetHours': targetHours,
          if (isCompleted != null) 'isCompleted': isCompleted,
          'timeZoneOffsetMinutes': DateTime.now().timeZoneOffset.inMinutes,
        },
      );
      return ExamModel.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (e) {
      throw Exception(_extractDioError(e, 'Failed to update exam'));
    }
  }

  Future<ExamModel> toggleExam(String id) async {
    try {
      final response = await _networkClient.dio.patch(
        'exams/$id/toggle',
        queryParameters: {
          'timeZoneOffsetMinutes': DateTime.now().timeZoneOffset.inMinutes,
        },
      );
      return ExamModel.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (e) {
      throw Exception(_extractDioError(e, 'Failed to toggle exam'));
    }
  }

  Future<void> deleteExam(String id) async {
    try {
      await _networkClient.dio.delete('exams/$id');
    } on DioException catch (e) {
      throw Exception(_extractDioError(e, 'Failed to delete exam'));
    }
  }

  Future<void> syncPendingExams() async {
    final queue = await _localStore.getPendingMutations();
    final remaining = <Map<String, dynamic>>[];
    for (final item in queue) {
      if (item['entity'] != 'exam') {
        remaining.add(item);
        continue;
      }
      try {
        if (item['action'] == 'create') {
          await _networkClient.dio.post('exams', data: item['payload']);
        }
      } catch (_) {
        remaining.add(item);
      }
    }
    if (remaining.length != queue.length) {
      await _localStore.replacePendingMutations(remaining);
    }
  }
}

class SyllabusRepository {
  final NetworkClient _networkClient;
  final PlannerLocalStore _localStore;

  SyllabusRepository(this._networkClient, [PlannerLocalStore? localStore])
      : _localStore = localStore ?? PlannerLocalStore();

  Future<SubjectSyllabusModel> getSubjectSyllabus(String subjectId) async {
    try {
      final response =
          await _networkClient.dio.get('syllabus/subject/$subjectId');
      final model = SubjectSyllabusModel.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
      await _localStore.writeJsonMap(
        PlannerLocalStore.syllabusCacheKey(subjectId),
        model.toJson(),
      );
      return model;
    } on DioException catch (e) {
      if (_isOfflineDioError(e)) {
        final cached = await _localStore.readJsonMap(
          PlannerLocalStore.syllabusCacheKey(subjectId),
        );
        if (cached != null) return SubjectSyllabusModel.fromJson(cached);
      }
      throw Exception(_extractDioError(e, 'Failed to load syllabus'));
    }
  }

  Future<SyllabusChapterModel> createChapter({
    required String subjectId,
    required String title,
  }) async {
    try {
      final response = await _networkClient.dio.post(
        'syllabus/chapters',
        data: {'subjectId': subjectId, 'title': title},
      );
      return SyllabusChapterModel.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (e) {
      throw Exception(_extractDioError(e, 'Failed to create chapter'));
    }
  }

  Future<void> deleteChapter(String id) async {
    try {
      await _networkClient.dio.delete('syllabus/chapters/$id');
    } on DioException catch (e) {
      throw Exception(_extractDioError(e, 'Failed to delete chapter'));
    }
  }

  Future<void> reorderChapters(String subjectId, List<String> chapterIds) async {
    try {
      await _networkClient.dio.post(
        'syllabus/chapters/reorder',
        data: {'subjectId': subjectId, 'chapterIds': chapterIds},
      );
    } on DioException catch (e) {
      throw Exception(_extractDioError(e, 'Failed to reorder chapters'));
    }
  }

  Future<SyllabusTopicModel> createTopic({
    required String chapterId,
    required String title,
    String status = 'NotStarted',
  }) async {
    try {
      final response = await _networkClient.dio.post(
        'syllabus/topics',
        data: {'chapterId': chapterId, 'title': title, 'status': status},
      );
      return SyllabusTopicModel.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (e) {
      throw Exception(_extractDioError(e, 'Failed to create topic'));
    }
  }

  Future<SyllabusTopicModel> updateTopic({
    required String id,
    required String title,
    required String status,
  }) async {
    try {
      final response = await _networkClient.dio.put(
        'syllabus/topics/$id',
        data: {'title': title, 'status': status},
      );
      return SyllabusTopicModel.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (e) {
      throw Exception(_extractDioError(e, 'Failed to update topic'));
    }
  }

  Future<void> deleteTopic(String id) async {
    try {
      await _networkClient.dio.delete('syllabus/topics/$id');
    } on DioException catch (e) {
      throw Exception(_extractDioError(e, 'Failed to delete topic'));
    }
  }
}

class RevisionRepository {
  final NetworkClient _networkClient;
  final PlannerLocalStore _localStore;

  RevisionRepository(this._networkClient, [PlannerLocalStore? localStore])
      : _localStore = localStore ?? PlannerLocalStore();

  Future<List<RevisionModel>> getRevisions() async {
    try {
      await syncPendingRevisions();
      final response = await _networkClient.dio.get('revisions');
      final List<dynamic> data = response.data;
      final revisions = data
          .map((e) => RevisionModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      await _localStore.writeJsonList(
        PlannerLocalStore.revisionsCacheKey,
        revisions.map((r) => r.toJson()).toList(),
      );
      return revisions;
    } on DioException catch (e) {
      if (_isOfflineDioError(e)) {
        final raw = await _localStore.readJsonList(
          PlannerLocalStore.revisionsCacheKey,
        );
        return raw.map(RevisionModel.fromJson).toList();
      }
      throw Exception(_extractDioError(e, 'Failed to load revisions'));
    }
  }

  Future<RevisionModel> createRevision({
    required String title,
    String? subjectId,
    String? chapterId,
    String? topicId,
    required DateTime scheduledAt,
    String? clientRevisionId,
  }) async {
    final generatedClientId =
        clientRevisionId ?? 'rev_${DateTime.now().microsecondsSinceEpoch}';
    final payload = {
      'title': title,
      'subjectId': subjectId,
      'chapterId': chapterId,
      'topicId': topicId,
      'scheduledAt': scheduledAt.toUtc().toIso8601String(),
      'clientRevisionId': generatedClientId,
    };

    try {
      final response = await _networkClient.dio.post('revisions', data: payload);
      final created = RevisionModel.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
      final cached =
          (await _localStore.readJsonList(PlannerLocalStore.revisionsCacheKey))
              .map(RevisionModel.fromJson)
              .toList();
      cached.add(created);
      await _localStore.writeJsonList(
        PlannerLocalStore.revisionsCacheKey,
        cached.map((r) => r.toJson()).toList(),
      );
      return created;
    } on DioException catch (e) {
      if (_isOfflineDioError(e)) {
        final offline = RevisionModel(
          id: generatedClientId,
          title: title,
          subjectId: subjectId,
          chapterId: chapterId,
          topicId: topicId,
          scheduledAt: scheduledAt,
          clientRevisionId: generatedClientId,
        );
        final cached =
            (await _localStore.readJsonList(PlannerLocalStore.revisionsCacheKey))
                .map(RevisionModel.fromJson)
                .toList();
        cached.add(offline);
        await _localStore.writeJsonList(
          PlannerLocalStore.revisionsCacheKey,
          cached.map((r) => r.toJson()).toList(),
        );
        await _localStore.enqueueMutation({
          'entity': 'revision',
          'action': 'create',
          'payload': payload,
        });
        return offline;
      }
      throw Exception(_extractDioError(e, 'Failed to schedule revision'));
    }
  }

  Future<RevisionModel> updateRevision({
    required String id,
    required String title,
    required DateTime scheduledAt,
    bool? isCompleted,
  }) async {
    try {
      final response = await _networkClient.dio.put(
        'revisions/$id',
        data: {
          'title': title,
          'scheduledAt': scheduledAt.toUtc().toIso8601String(),
          if (isCompleted != null) 'isCompleted': isCompleted,
        },
      );
      return RevisionModel.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (e) {
      throw Exception(_extractDioError(e, 'Failed to update revision'));
    }
  }

  Future<RevisionModel> toggleRevision(String id) async {
    try {
      final response = await _networkClient.dio.patch('revisions/$id/toggle');
      return RevisionModel.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (e) {
      if (_isOfflineDioError(e)) {
        final cached =
            (await _localStore.readJsonList(PlannerLocalStore.revisionsCacheKey))
                .map(RevisionModel.fromJson)
                .toList();
        final idx = cached.indexWhere((r) => r.id == id);
        RevisionModel updated;
        if (idx >= 0) {
          final current = cached[idx];
          updated = current.copyWith(
            isCompleted: !current.isCompleted,
            completedAt: !current.isCompleted ? DateTime.now() : null,
          );
          cached[idx] = updated;
          await _localStore.writeJsonList(
            PlannerLocalStore.revisionsCacheKey,
            cached.map((r) => r.toJson()).toList(),
          );
        } else {
          updated = RevisionModel(
            id: id,
            title: 'Revision',
            scheduledAt: DateTime.now(),
            isCompleted: true,
          );
        }
        await _localStore.enqueueMutation({
          'entity': 'revision',
          'action': 'toggle',
          'id': id,
        });
        return updated;
      }
      throw Exception(_extractDioError(e, 'Failed to toggle revision'));
    }
  }

  Future<void> deleteRevision(String id) async {
    try {
      await _networkClient.dio.delete('revisions/$id');
    } on DioException catch (e) {
      throw Exception(_extractDioError(e, 'Failed to delete revision'));
    }
  }

  Future<void> syncPendingRevisions() async {
    final queue = await _localStore.getPendingMutations();
    final remaining = <Map<String, dynamic>>[];
    for (final item in queue) {
      if (item['entity'] != 'revision') {
        remaining.add(item);
        continue;
      }
      try {
        if (item['action'] == 'create') {
          await _networkClient.dio.post('revisions', data: item['payload']);
        } else if (item['action'] == 'toggle') {
          await _networkClient.dio.patch('revisions/${item['id']}/toggle');
        }
      } catch (_) {
        remaining.add(item);
      }
    }
    if (remaining.length != queue.length) {
      await _localStore.replacePendingMutations(remaining);
    }
  }
}

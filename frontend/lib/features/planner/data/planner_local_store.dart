import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Local persistence for Phase 5 Planner, Exams, Syllabus, and Revisions.
/// Uses SharedPreferences with an in-memory fallback for headless/test runs.
class PlannerLocalStore {
  static final Map<String, String> _memoryFallback = {};

  Future<String?> _readRaw(String key) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(key) ?? _memoryFallback[key];
    } on MissingPluginException {
      return _memoryFallback[key];
    } catch (_) {
      return _memoryFallback[key];
    }
  }

  Future<void> _writeRaw(String key, String value) async {
    _memoryFallback[key] = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(key, value);
    } on MissingPluginException {
      // In-memory fallback already updated.
    } catch (_) {
      // Ignore storage write failure.
    }
  }

  Future<List<Map<String, dynamic>>> readJsonList(String key) async {
    final raw = await _readRaw(key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is List) {
        return decoded
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (_) {}
    return [];
  }

  Future<void> writeJsonList(
    String key,
    List<Map<String, dynamic>> items,
  ) async {
    await _writeRaw(key, jsonEncode(items));
  }

  Future<Map<String, dynamic>?> readJsonMap(String key) async {
    final raw = await _readRaw(key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    } catch (_) {}
    return null;
  }

  Future<void> writeJsonMap(String key, Map<String, dynamic> map) async {
    await _writeRaw(key, jsonEncode(map));
  }

  static const String tasksCacheKey = 'phase5_tasks_cache';
  static const String examsCacheKey = 'phase5_exams_cache';
  static const String revisionsCacheKey = 'phase5_revisions_cache';
  static const String pendingQueueKey = 'phase5_pending_sync_queue';

  static String syllabusCacheKey(String subjectId) =>
      'phase5_syllabus_$subjectId';

  Future<List<Map<String, dynamic>>> getPendingMutations() =>
      readJsonList(pendingQueueKey);

  Future<void> enqueueMutation(Map<String, dynamic> mutation) async {
    final queue = await getPendingMutations();
    queue.add(mutation);
    await writeJsonList(pendingQueueKey, queue);
  }

  Future<void> replacePendingMutations(
    List<Map<String, dynamic>> remaining,
  ) async {
    await writeJsonList(pendingQueueKey, remaining);
  }
}

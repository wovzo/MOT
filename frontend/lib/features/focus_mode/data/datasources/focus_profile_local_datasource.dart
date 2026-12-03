import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../domain/entities/focus_profile.dart';
import '../../domain/entities/focus_restriction_state.dart';

class FocusProfileLocalDataSource {
  static const String _profilesKey = 'mot_focus_profiles_v1';
  static const String _activeRestrictionKey =
      'mot_focus_active_restriction_v1';

  final Map<String, String> _memoryFallback = {};

  Future<SharedPreferences?> _getPrefs() async {
    try {
      return await SharedPreferences.getInstance();
    } on MissingPluginException {
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<String?> _readString(String key) async {
    final prefs = await _getPrefs();
    if (prefs != null) {
      return prefs.getString(key);
    }
    return _memoryFallback[key];
  }

  Future<void> _writeString(String key, String? value) async {
    final prefs = await _getPrefs();
    if (prefs != null) {
      if (value == null) {
        await prefs.remove(key);
      } else {
        await prefs.setString(key, value);
      }
      return;
    }
    if (value == null) {
      _memoryFallback.remove(key);
    } else {
      _memoryFallback[key] = value;
    }
  }

  Future<List<FocusProfile>> getProfiles() async {
    final raw = await _readString(_profilesKey);
    if (raw == null || raw.isEmpty) {
      final defaults = DefaultFocusProfiles.presets();
      await saveProfiles(defaults);
      return defaults;
    }
    try {
      final list = FocusProfile.decodeList(raw);
      if (list.isEmpty) {
        final defaults = DefaultFocusProfiles.presets();
        await saveProfiles(defaults);
        return defaults;
      }
      return list;
    } catch (_) {
      final defaults = DefaultFocusProfiles.presets();
      await saveProfiles(defaults);
      return defaults;
    }
  }

  Future<void> saveProfiles(List<FocusProfile> profiles) async {
    await _writeString(_profilesKey, FocusProfile.encodeList(profiles));
  }

  Future<ActiveRestrictionState?> getActiveRestrictionState() async {
    final raw = await _readString(_activeRestrictionKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return ActiveRestrictionState.fromJson(map);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveActiveRestrictionState(
      ActiveRestrictionState? state) async {
    if (state == null) {
      await _writeString(_activeRestrictionKey, null);
      return;
    }
    await _writeString(_activeRestrictionKey, jsonEncode(state.toJson()));
  }
}

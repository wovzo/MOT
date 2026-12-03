import 'dart:convert';

class FocusProfile {
  final String id;
  final String name;
  final String studyMode; // 'Normal', 'Pomodoro', 'DeepFocus', 'Exam'
  final int defaultDurationMinutes;
  final List<String> blockedAppIds;
  final List<String> allowedAppIds;
  final bool strictMode;
  final bool isEnabled;
  final bool isDefault;
  final DateTime updatedAt;

  const FocusProfile({
    required this.id,
    required this.name,
    required this.studyMode,
    required this.defaultDurationMinutes,
    this.blockedAppIds = const [],
    this.allowedAppIds = const [],
    this.strictMode = false,
    this.isEnabled = true,
    this.isDefault = false,
    required this.updatedAt,
  });

  static const List<String> supportedStudyModes = [
    'Normal',
    'Pomodoro',
    'DeepFocus',
    'Exam',
  ];

  String? validate() {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      return 'Profile name is required.';
    }
    if (trimmed.length > 50) {
      return 'Profile name must be 50 characters or fewer.';
    }
    if (!supportedStudyModes.contains(studyMode)) {
      return 'Unsupported timer mode selected.';
    }
    if (defaultDurationMinutes < 5 || defaultDurationMinutes > 480) {
      return 'Session duration must be between 5 and 480 minutes.';
    }
    final overlap =
        blockedAppIds.toSet().intersection(allowedAppIds.toSet());
    if (overlap.isNotEmpty) {
      return 'An application cannot be both blocked and allowed.';
    }
    return null;
  }

  FocusProfile copyWith({
    String? id,
    String? name,
    String? studyMode,
    int? defaultDurationMinutes,
    List<String>? blockedAppIds,
    List<String>? allowedAppIds,
    bool? strictMode,
    bool? isEnabled,
    bool? isDefault,
    DateTime? updatedAt,
  }) {
    return FocusProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      studyMode: studyMode ?? this.studyMode,
      defaultDurationMinutes:
          defaultDurationMinutes ?? this.defaultDurationMinutes,
      blockedAppIds: blockedAppIds ?? this.blockedAppIds,
      allowedAppIds: allowedAppIds ?? this.allowedAppIds,
      strictMode: strictMode ?? this.strictMode,
      isEnabled: isEnabled ?? this.isEnabled,
      isDefault: isDefault ?? this.isDefault,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'studyMode': studyMode,
      'defaultDurationMinutes': defaultDurationMinutes,
      'blockedAppIds': blockedAppIds,
      'allowedAppIds': allowedAppIds,
      'strictMode': strictMode,
      'isEnabled': isEnabled,
      'isDefault': isDefault,
      'updatedAt': updatedAt.toUtc().toIso8601String(),
    };
  }

  factory FocusProfile.fromJson(Map<String, dynamic> json) {
    return FocusProfile(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Focus Profile',
      studyMode: json['studyMode'] as String? ?? 'DeepFocus',
      defaultDurationMinutes:
          (json['defaultDurationMinutes'] as num?)?.toInt() ?? 45,
      blockedAppIds: (json['blockedAppIds'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      allowedAppIds: (json['allowedAppIds'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      strictMode: json['strictMode'] as bool? ?? false,
      isEnabled: json['isEnabled'] as bool? ?? true,
      isDefault: json['isDefault'] as bool? ?? false,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'].toString()) ?? DateTime.now()
          : DateTime.now(),
    );
  }

  static String encodeList(List<FocusProfile> profiles) {
    return jsonEncode(profiles.map((p) => p.toJson()).toList());
  }

  static List<FocusProfile> decodeList(String raw) {
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
        .map((e) => FocusProfile.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }
}

class DefaultFocusProfiles {
  static List<FocusProfile> presets() {
    final now = DateTime.now().toUtc();
    return [
      FocusProfile(
        id: 'default-study',
        name: 'Study',
        studyMode: 'Pomodoro',
        defaultDurationMinutes: 25,
        strictMode: false,
        isEnabled: true,
        isDefault: true,
        updatedAt: now,
      ),
      FocusProfile(
        id: 'default-deep-work',
        name: 'Deep Work',
        studyMode: 'DeepFocus',
        defaultDurationMinutes: 60,
        strictMode: false,
        isEnabled: true,
        isDefault: true,
        updatedAt: now,
      ),
      FocusProfile(
        id: 'default-exam-prep',
        name: 'Exam Preparation',
        studyMode: 'Exam',
        defaultDurationMinutes: 120,
        strictMode: true,
        isEnabled: true,
        isDefault: true,
        updatedAt: now,
      ),
    ];
  }
}

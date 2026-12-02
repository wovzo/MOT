class ExamModel {
  final String id;
  final String name;
  final String? description;
  final String? subjectId;
  final String? subjectName;
  final DateTime examDate;
  final int targetHours;
  final bool isCompleted;
  final int daysRemaining;
  final bool isToday;
  final bool isPast;
  final DateTime createdAt;

  ExamModel({
    required this.id,
    required this.name,
    this.description,
    this.subjectId,
    this.subjectName,
    required this.examDate,
    this.targetHours = 0,
    this.isCompleted = false,
    this.daysRemaining = 0,
    this.isToday = false,
    this.isPast = false,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  /// Computes local countdown from [now] so UI stays accurate offline.
  int computedDaysRemaining([DateTime? now]) {
    final current = (now ?? DateTime.now()).toLocal();
    final today = DateTime(current.year, current.month, current.day);
    final localExam = examDate.toLocal();
    final examDay = DateTime(localExam.year, localExam.month, localExam.day);
    return examDay.difference(today).inDays;
  }

  factory ExamModel.fromJson(Map<String, dynamic> json) {
    final parsedDate = json['examDate'] != null
        ? (DateTime.tryParse(json['examDate'].toString()) ?? DateTime.now())
        : DateTime.now();
    final localNow = DateTime.now();
    final today = DateTime(localNow.year, localNow.month, localNow.day);
    final localExam = parsedDate.toLocal();
    final examDay = DateTime(localExam.year, localExam.month, localExam.day);
    final fallbackDays = examDay.difference(today).inDays;

    return ExamModel(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      description: json['description'] as String?,
      subjectId: json['subjectId']?.toString(),
      subjectName: json['subjectName'] as String?,
      examDate: parsedDate,
      targetHours: (json['targetHours'] as num?)?.toInt() ?? 0,
      isCompleted: json['isCompleted'] == true,
      daysRemaining:
          (json['daysRemaining'] as num?)?.toInt() ?? fallbackDays,
      isToday: json['isToday'] is bool
          ? json['isToday'] as bool
          : fallbackDays == 0,
      isPast: json['isPast'] is bool
          ? json['isPast'] as bool
          : fallbackDays < 0,
      createdAt: json['createdAt'] != null
          ? (DateTime.tryParse(json['createdAt'].toString()) ?? DateTime.now())
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'subjectId': subjectId,
      'subjectName': subjectName,
      'examDate': examDate.toUtc().toIso8601String(),
      'targetHours': targetHours,
      'isCompleted': isCompleted,
      'daysRemaining': daysRemaining,
      'isToday': isToday,
      'isPast': isPast,
      'createdAt': createdAt.toUtc().toIso8601String(),
    };
  }

  ExamModel copyWith({
    String? id,
    String? name,
    String? description,
    String? subjectId,
    String? subjectName,
    DateTime? examDate,
    int? targetHours,
    bool? isCompleted,
  }) {
    final nextDate = examDate ?? this.examDate;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final localExam = nextDate.toLocal();
    final examDay = DateTime(localExam.year, localExam.month, localExam.day);
    final diff = examDay.difference(today).inDays;

    return ExamModel(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      subjectId: subjectId ?? this.subjectId,
      subjectName: subjectName ?? this.subjectName,
      examDate: nextDate,
      targetHours: targetHours ?? this.targetHours,
      isCompleted: isCompleted ?? this.isCompleted,
      daysRemaining: diff,
      isToday: diff == 0,
      isPast: diff < 0,
      createdAt: createdAt,
    );
  }
}

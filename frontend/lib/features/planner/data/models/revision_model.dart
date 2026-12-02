class RevisionModel {
  final String id;
  final String title;
  final String? subjectId;
  final String? subjectName;
  final String? chapterId;
  final String? topicId;
  final DateTime scheduledAt;
  final bool isCompleted;
  final DateTime? completedAt;
  final bool isOverdue;
  final String? clientRevisionId;
  final DateTime createdAt;

  RevisionModel({
    required this.id,
    required this.title,
    this.subjectId,
    this.subjectName,
    this.chapterId,
    this.topicId,
    required this.scheduledAt,
    this.isCompleted = false,
    this.completedAt,
    this.isOverdue = false,
    this.clientRevisionId,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  factory RevisionModel.fromJson(Map<String, dynamic> json) {
    final scheduled = json['scheduledAt'] != null
        ? (DateTime.tryParse(json['scheduledAt'].toString()) ?? DateTime.now())
        : DateTime.now();
    final completed = json['isCompleted'] == true;
    return RevisionModel(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      subjectId: json['subjectId']?.toString(),
      subjectName: json['subjectName'] as String?,
      chapterId: json['chapterId']?.toString(),
      topicId: json['topicId']?.toString(),
      scheduledAt: scheduled,
      isCompleted: completed,
      completedAt: json['completedAt'] != null
          ? DateTime.tryParse(json['completedAt'].toString())
          : null,
      isOverdue: json['isOverdue'] is bool
          ? json['isOverdue'] as bool
          : (!completed && scheduled.isBefore(DateTime.now())),
      clientRevisionId: json['clientRevisionId'] as String?,
      createdAt: json['createdAt'] != null
          ? (DateTime.tryParse(json['createdAt'].toString()) ?? DateTime.now())
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'subjectId': subjectId,
        'subjectName': subjectName,
        'chapterId': chapterId,
        'topicId': topicId,
        'scheduledAt': scheduledAt.toUtc().toIso8601String(),
        'isCompleted': isCompleted,
        'completedAt': completedAt?.toUtc().toIso8601String(),
        'isOverdue': isOverdue,
        'clientRevisionId': clientRevisionId,
        'createdAt': createdAt.toUtc().toIso8601String(),
      };

  RevisionModel copyWith({
    String? title,
    DateTime? scheduledAt,
    bool? isCompleted,
    DateTime? completedAt,
  }) {
    final nextDone = isCompleted ?? this.isCompleted;
    final nextScheduled = scheduledAt ?? this.scheduledAt;
    return RevisionModel(
      id: id,
      title: title ?? this.title,
      subjectId: subjectId,
      subjectName: subjectName,
      chapterId: chapterId,
      topicId: topicId,
      scheduledAt: nextScheduled,
      isCompleted: nextDone,
      completedAt: completedAt ?? this.completedAt,
      isOverdue: !nextDone && nextScheduled.isBefore(DateTime.now()),
      clientRevisionId: clientRevisionId,
      createdAt: createdAt,
    );
  }
}

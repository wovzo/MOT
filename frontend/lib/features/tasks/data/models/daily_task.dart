class DailyTask {
  final String id;
  final String title;
  final String? description;
  final bool isCompleted;
  final DateTime createdAt;
  final String? subjectId;
  final String? subjectName;
  final String priority;
  final DateTime? dueDate;
  final String recurrenceType;
  final String? recurrenceDays;
  final DateTime? recurrenceEndDate;
  final String? clientTaskId;

  DailyTask({
    required this.id,
    required this.title,
    this.description,
    required this.isCompleted,
    required this.createdAt,
    this.subjectId,
    this.subjectName,
    this.priority = 'Medium',
    this.dueDate,
    this.recurrenceType = 'None',
    this.recurrenceDays,
    this.recurrenceEndDate,
    this.clientTaskId,
  });

  bool get isOverdue =>
      !isCompleted && dueDate != null && dueDate!.isBefore(DateTime.now());

  bool get isRecurring => recurrenceType != 'None' && recurrenceType.isNotEmpty;

  factory DailyTask.fromJson(Map<String, dynamic> json) {
    return DailyTask(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      description: json['description'] as String?,
      isCompleted:
          json['isCompleted'] is bool ? json['isCompleted'] as bool : false,
      createdAt: json['createdAt'] != null
          ? (DateTime.tryParse(json['createdAt'].toString()) ?? DateTime.now())
          : DateTime.now(),
      subjectId: json['subjectId']?.toString(),
      subjectName: json['subjectName'] as String?,
      priority: (json['priority'] ?? 'Medium').toString(),
      dueDate: json['dueDate'] != null
          ? DateTime.tryParse(json['dueDate'].toString())
          : null,
      recurrenceType: (json['recurrenceType'] ?? 'None').toString(),
      recurrenceDays: json['recurrenceDays'] as String?,
      recurrenceEndDate: json['recurrenceEndDate'] != null
          ? DateTime.tryParse(json['recurrenceEndDate'].toString())
          : null,
      clientTaskId: json['clientTaskId'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'isCompleted': isCompleted,
      'createdAt': createdAt.toIso8601String(),
      'subjectId': subjectId,
      'subjectName': subjectName,
      'priority': priority,
      'dueDate': dueDate?.toIso8601String(),
      'recurrenceType': recurrenceType,
      'recurrenceDays': recurrenceDays,
      'recurrenceEndDate': recurrenceEndDate?.toIso8601String(),
      'clientTaskId': clientTaskId,
    };
  }

  DailyTask copyWith({
    String? id,
    String? title,
    String? description,
    bool? isCompleted,
    DateTime? createdAt,
    String? subjectId,
    String? subjectName,
    String? priority,
    DateTime? dueDate,
    String? recurrenceType,
    String? recurrenceDays,
    DateTime? recurrenceEndDate,
    String? clientTaskId,
  }) {
    return DailyTask(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      isCompleted: isCompleted ?? this.isCompleted,
      createdAt: createdAt ?? this.createdAt,
      subjectId: subjectId ?? this.subjectId,
      subjectName: subjectName ?? this.subjectName,
      priority: priority ?? this.priority,
      dueDate: dueDate ?? this.dueDate,
      recurrenceType: recurrenceType ?? this.recurrenceType,
      recurrenceDays: recurrenceDays ?? this.recurrenceDays,
      recurrenceEndDate: recurrenceEndDate ?? this.recurrenceEndDate,
      clientTaskId: clientTaskId ?? this.clientTaskId,
    );
  }
}

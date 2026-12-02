class SyllabusTopicModel {
  final String id;
  final String chapterId;
  final String title;
  final String status; // NotStarted, InProgress, Completed
  final int orderIndex;

  SyllabusTopicModel({
    required this.id,
    required this.chapterId,
    required this.title,
    this.status = 'NotStarted',
    this.orderIndex = 0,
  });

  factory SyllabusTopicModel.fromJson(Map<String, dynamic> json) {
    return SyllabusTopicModel(
      id: (json['id'] ?? '').toString(),
      chapterId: (json['chapterId'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      status: (json['status'] ?? 'NotStarted').toString(),
      orderIndex: (json['orderIndex'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'chapterId': chapterId,
        'title': title,
        'status': status,
        'orderIndex': orderIndex,
      };

  SyllabusTopicModel copyWith({String? title, String? status, int? orderIndex}) {
    return SyllabusTopicModel(
      id: id,
      chapterId: chapterId,
      title: title ?? this.title,
      status: status ?? this.status,
      orderIndex: orderIndex ?? this.orderIndex,
    );
  }
}

class SyllabusChapterModel {
  final String id;
  final String subjectId;
  final String title;
  final int orderIndex;
  final int totalTopics;
  final int completedTopics;
  final double completionPercentage;
  final List<SyllabusTopicModel> topics;

  SyllabusChapterModel({
    required this.id,
    required this.subjectId,
    required this.title,
    this.orderIndex = 0,
    this.totalTopics = 0,
    this.completedTopics = 0,
    this.completionPercentage = 0.0,
    this.topics = const [],
  });

  factory SyllabusChapterModel.fromJson(Map<String, dynamic> json) {
    final topicsList = json['topics'] is List
        ? (json['topics'] as List)
            .map((t) => SyllabusTopicModel.fromJson(t as Map<String, dynamic>))
            .toList()
        : <SyllabusTopicModel>[];
    return SyllabusChapterModel(
      id: (json['id'] ?? '').toString(),
      subjectId: (json['subjectId'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      orderIndex: (json['orderIndex'] as num?)?.toInt() ?? 0,
      totalTopics: (json['totalTopics'] as num?)?.toInt() ?? topicsList.length,
      completedTopics: (json['completedTopics'] as num?)?.toInt() ??
          topicsList.where((t) => t.status == 'Completed').length,
      completionPercentage:
          (json['completionPercentage'] as num?)?.toDouble() ??
              calculateWeightedPercentage(topicsList),
      topics: topicsList,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'subjectId': subjectId,
        'title': title,
        'orderIndex': orderIndex,
        'totalTopics': totalTopics,
        'completedTopics': completedTopics,
        'completionPercentage': completionPercentage,
        'topics': topics.map((t) => t.toJson()).toList(),
      };

  static double calculateWeightedPercentage(List<SyllabusTopicModel> topics) {
    if (topics.isEmpty) return 0.0;
    double score = 0.0;
    for (final t in topics) {
      if (t.status == 'Completed') {
        score += 1.0;
      } else if (t.status == 'InProgress') {
        score += 0.5;
      }
    }
    return double.parse(((score / topics.length) * 100.0).toStringAsFixed(1));
  }
}

class SubjectSyllabusModel {
  final String subjectId;
  final int totalChapters;
  final int totalTopics;
  final int completedTopics;
  final int inProgressTopics;
  final double completionPercentage;
  final List<SyllabusChapterModel> chapters;

  SubjectSyllabusModel({
    required this.subjectId,
    this.totalChapters = 0,
    this.totalTopics = 0,
    this.completedTopics = 0,
    this.inProgressTopics = 0,
    this.completionPercentage = 0.0,
    this.chapters = const [],
  });

  factory SubjectSyllabusModel.fromJson(Map<String, dynamic> json) {
    final chaptersList = json['chapters'] is List
        ? (json['chapters'] as List)
            .map(
              (c) => SyllabusChapterModel.fromJson(c as Map<String, dynamic>),
            )
            .toList()
        : <SyllabusChapterModel>[];
    final allTopics = chaptersList.expand((c) => c.topics).toList();
    return SubjectSyllabusModel(
      subjectId: (json['subjectId'] ?? '').toString(),
      totalChapters:
          (json['totalChapters'] as num?)?.toInt() ?? chaptersList.length,
      totalTopics: (json['totalTopics'] as num?)?.toInt() ?? allTopics.length,
      completedTopics: (json['completedTopics'] as num?)?.toInt() ??
          allTopics.where((t) => t.status == 'Completed').length,
      inProgressTopics: (json['inProgressTopics'] as num?)?.toInt() ??
          allTopics.where((t) => t.status == 'InProgress').length,
      completionPercentage:
          (json['completionPercentage'] as num?)?.toDouble() ??
              SyllabusChapterModel.calculateWeightedPercentage(allTopics),
      chapters: chaptersList,
    );
  }

  Map<String, dynamic> toJson() => {
        'subjectId': subjectId,
        'totalChapters': totalChapters,
        'totalTopics': totalTopics,
        'completedTopics': completedTopics,
        'inProgressTopics': inProgressTopics,
        'completionPercentage': completionPercentage,
        'chapters': chapters.map((c) => c.toJson()).toList(),
      };
}

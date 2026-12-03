class AppNotificationModel {
  final String id;
  final String category; // Friends, Groups, Tasks, Exams, Revisions, Study
  final String notificationType;
  final String title;
  final String message;
  final String? relatedEntityId;
  final String? relatedEntityType;
  final bool isRead;
  final DateTime? readAt;
  final DateTime? expiresAt;
  final DateTime createdAt;

  AppNotificationModel({
    required this.id,
    required this.category,
    required this.notificationType,
    required this.title,
    required this.message,
    this.relatedEntityId,
    this.relatedEntityType,
    this.isRead = false,
    this.readAt,
    this.expiresAt,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  factory AppNotificationModel.fromJson(Map<String, dynamic> json) {
    return AppNotificationModel(
      id: (json['id'] ?? '').toString(),
      category: (json['category'] ?? 'Study').toString(),
      notificationType: (json['notificationType'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      message: (json['message'] ?? '').toString(),
      relatedEntityId: json['relatedEntityId']?.toString(),
      relatedEntityType: json['relatedEntityType'] as String?,
      isRead: json['isRead'] == true,
      readAt: json['readAt'] != null
          ? DateTime.tryParse(json['readAt'].toString())
          : null,
      expiresAt: json['expiresAt'] != null
          ? DateTime.tryParse(json['expiresAt'].toString())
          : null,
      createdAt: json['createdAt'] != null
          ? (DateTime.tryParse(json['createdAt'].toString()) ?? DateTime.now())
          : DateTime.now(),
    );
  }
}

class PagedNotificationsModel {
  final List<AppNotificationModel> items;
  final int page;
  final int pageSize;
  final int totalCount;
  final int unreadCount;
  final bool hasMore;

  PagedNotificationsModel({
    required this.items,
    required this.page,
    required this.pageSize,
    required this.totalCount,
    required this.unreadCount,
    required this.hasMore,
  });

  factory PagedNotificationsModel.fromJson(Map<String, dynamic> json) {
    final raw = json['items'] is List ? json['items'] as List : const [];
    return PagedNotificationsModel(
      items: raw
          .map((e) =>
              AppNotificationModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      page: (json['page'] as num?)?.toInt() ?? 1,
      pageSize: (json['pageSize'] as num?)?.toInt() ?? 20,
      totalCount: (json['totalCount'] as num?)?.toInt() ?? 0,
      unreadCount: (json['unreadCount'] as num?)?.toInt() ?? 0,
      hasMore: json['hasMore'] == true,
    );
  }
}

class NotificationPreferenceModel {
  final bool masterEnabled;
  final bool friendsEnabled;
  final bool groupsEnabled;
  final bool tasksEnabled;
  final bool examsEnabled;
  final bool revisionsEnabled;
  final bool studyRemindersEnabled;
  final int timeZoneOffsetMinutes;
  final int taskReminderMinutesBefore;
  final int examReminderDaysBefore;
  final int dailyStudyReminderHourLocal;

  NotificationPreferenceModel({
    this.masterEnabled = true,
    this.friendsEnabled = true,
    this.groupsEnabled = true,
    this.tasksEnabled = true,
    this.examsEnabled = true,
    this.revisionsEnabled = true,
    this.studyRemindersEnabled = true,
    this.timeZoneOffsetMinutes = 0,
    this.taskReminderMinutesBefore = 60,
    this.examReminderDaysBefore = 3,
    this.dailyStudyReminderHourLocal = 19,
  });

  factory NotificationPreferenceModel.fromJson(Map<String, dynamic> json) {
    return NotificationPreferenceModel(
      masterEnabled: json['masterEnabled'] != false,
      friendsEnabled: json['friendsEnabled'] != false,
      groupsEnabled: json['groupsEnabled'] != false,
      tasksEnabled: json['tasksEnabled'] != false,
      examsEnabled: json['examsEnabled'] != false,
      revisionsEnabled: json['revisionsEnabled'] != false,
      studyRemindersEnabled: json['studyRemindersEnabled'] != false,
      timeZoneOffsetMinutes:
          (json['timeZoneOffsetMinutes'] as num?)?.toInt() ?? 0,
      taskReminderMinutesBefore:
          (json['taskReminderMinutesBefore'] as num?)?.toInt() ?? 60,
      examReminderDaysBefore:
          (json['examReminderDaysBefore'] as num?)?.toInt() ?? 3,
      dailyStudyReminderHourLocal:
          (json['dailyStudyReminderHourLocal'] as num?)?.toInt() ?? 19,
    );
  }

  Map<String, dynamic> toJson() => {
        'masterEnabled': masterEnabled,
        'friendsEnabled': friendsEnabled,
        'groupsEnabled': groupsEnabled,
        'tasksEnabled': tasksEnabled,
        'examsEnabled': examsEnabled,
        'revisionsEnabled': revisionsEnabled,
        'studyRemindersEnabled': studyRemindersEnabled,
        'timeZoneOffsetMinutes': timeZoneOffsetMinutes,
        'taskReminderMinutesBefore': taskReminderMinutesBefore,
        'examReminderDaysBefore': examReminderDaysBefore,
        'dailyStudyReminderHourLocal': dailyStudyReminderHourLocal,
      };

  NotificationPreferenceModel copyWith({
    bool? masterEnabled,
    bool? friendsEnabled,
    bool? groupsEnabled,
    bool? tasksEnabled,
    bool? examsEnabled,
    bool? revisionsEnabled,
    bool? studyRemindersEnabled,
    int? timeZoneOffsetMinutes,
    int? taskReminderMinutesBefore,
    int? examReminderDaysBefore,
    int? dailyStudyReminderHourLocal,
  }) {
    return NotificationPreferenceModel(
      masterEnabled: masterEnabled ?? this.masterEnabled,
      friendsEnabled: friendsEnabled ?? this.friendsEnabled,
      groupsEnabled: groupsEnabled ?? this.groupsEnabled,
      tasksEnabled: tasksEnabled ?? this.tasksEnabled,
      examsEnabled: examsEnabled ?? this.examsEnabled,
      revisionsEnabled: revisionsEnabled ?? this.revisionsEnabled,
      studyRemindersEnabled:
          studyRemindersEnabled ?? this.studyRemindersEnabled,
      timeZoneOffsetMinutes:
          timeZoneOffsetMinutes ?? this.timeZoneOffsetMinutes,
      taskReminderMinutesBefore:
          taskReminderMinutesBefore ?? this.taskReminderMinutesBefore,
      examReminderDaysBefore:
          examReminderDaysBefore ?? this.examReminderDaysBefore,
      dailyStudyReminderHourLocal:
          dailyStudyReminderHourLocal ?? this.dailyStudyReminderHourLocal,
    );
  }
}

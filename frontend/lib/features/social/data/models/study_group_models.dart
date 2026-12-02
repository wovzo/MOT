class StudyGroupSummaryModel {
  final String id;
  final String name;
  final String? description;
  final String? subjectCategory;
  final String? avatarUrl;
  final String visibility; // Public, Private
  final String joinPolicy; // Open, ApprovalRequired
  final int memberCount;
  final int maxMembers;
  final String ownerId;
  final String ownerDisplayName;
  final String classroomRoomCode;
  final String myMembershipStatus; // None, Active, PendingRequest, Invited
  final String? myRole; // Owner, Admin, Member
  final DateTime createdAt;

  StudyGroupSummaryModel({
    required this.id,
    required this.name,
    this.description,
    this.subjectCategory,
    this.avatarUrl,
    this.visibility = 'Public',
    this.joinPolicy = 'Open',
    this.memberCount = 1,
    this.maxMembers = 50,
    required this.ownerId,
    this.ownerDisplayName = '',
    this.classroomRoomCode = '',
    this.myMembershipStatus = 'None',
    this.myRole,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  bool get isMember => myMembershipStatus == 'Active';
  bool get isAdminOrOwner => myRole == 'Owner' || myRole == 'Admin';
  bool get isOwner => myRole == 'Owner';

  factory StudyGroupSummaryModel.fromJson(Map<String, dynamic> json) {
    return StudyGroupSummaryModel(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      description: json['description'] as String?,
      subjectCategory: json['subjectCategory'] as String?,
      avatarUrl: json['avatarUrl'] as String?,
      visibility: (json['visibility'] ?? 'Public').toString(),
      joinPolicy: (json['joinPolicy'] ?? 'Open').toString(),
      memberCount: (json['memberCount'] as num?)?.toInt() ?? 1,
      maxMembers: (json['maxMembers'] as num?)?.toInt() ?? 50,
      ownerId: (json['ownerId'] ?? '').toString(),
      ownerDisplayName: (json['ownerDisplayName'] ?? '').toString(),
      classroomRoomCode: (json['classroomRoomCode'] ?? '').toString(),
      myMembershipStatus: (json['myMembershipStatus'] ?? 'None').toString(),
      myRole: json['myRole'] as String?,
      createdAt: json['createdAt'] != null
          ? (DateTime.tryParse(json['createdAt'].toString()) ?? DateTime.now())
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'subjectCategory': subjectCategory,
        'avatarUrl': avatarUrl,
        'visibility': visibility,
        'joinPolicy': joinPolicy,
        'memberCount': memberCount,
        'maxMembers': maxMembers,
        'ownerId': ownerId,
        'ownerDisplayName': ownerDisplayName,
        'classroomRoomCode': classroomRoomCode,
        'myMembershipStatus': myMembershipStatus,
        'myRole': myRole,
        'createdAt': createdAt.toUtc().toIso8601String(),
      };
}

class PagedStudyGroupsModel {
  final List<StudyGroupSummaryModel> items;
  final int page;
  final int pageSize;
  final int totalCount;
  final bool hasMore;

  PagedStudyGroupsModel({
    required this.items,
    required this.page,
    required this.pageSize,
    required this.totalCount,
    required this.hasMore,
  });

  factory PagedStudyGroupsModel.fromJson(Map<String, dynamic> json) {
    final raw = json['items'] is List ? json['items'] as List : const [];
    return PagedStudyGroupsModel(
      items: raw
          .map((e) =>
              StudyGroupSummaryModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      page: (json['page'] as num?)?.toInt() ?? 1,
      pageSize: (json['pageSize'] as num?)?.toInt() ?? 20,
      totalCount: (json['totalCount'] as num?)?.toInt() ?? 0,
      hasMore: json['hasMore'] == true,
    );
  }
}

class GroupMemberModel {
  final String memberId;
  final String userId;
  final String displayName;
  final String publicCode;
  final int level;
  final String role; // Owner, Admin, Member
  final String status;
  final DateTime joinedAt;

  GroupMemberModel({
    required this.memberId,
    required this.userId,
    required this.displayName,
    required this.publicCode,
    this.level = 1,
    required this.role,
    this.status = 'Active',
    DateTime? joinedAt,
  }) : joinedAt = joinedAt ?? DateTime.now();

  factory GroupMemberModel.fromJson(Map<String, dynamic> json) {
    return GroupMemberModel(
      memberId: (json['memberId'] ?? '').toString(),
      userId: (json['userId'] ?? '').toString(),
      displayName: (json['displayName'] ?? '').toString(),
      publicCode: (json['publicCode'] ?? '').toString(),
      level: (json['level'] as num?)?.toInt() ?? 1,
      role: (json['role'] ?? 'Member').toString(),
      status: (json['status'] ?? 'Active').toString(),
      joinedAt: json['joinedAt'] != null
          ? (DateTime.tryParse(json['joinedAt'].toString()) ?? DateTime.now())
          : DateTime.now(),
    );
  }
}

class GroupInvitationModel {
  final String id;
  final String groupId;
  final String groupName;
  final String visibility;
  final String inviterId;
  final String inviterName;
  final String inviteeId;
  final String inviteeName;
  final String status;
  final DateTime createdAt;

  GroupInvitationModel({
    required this.id,
    required this.groupId,
    required this.groupName,
    this.visibility = 'Private',
    required this.inviterId,
    required this.inviterName,
    required this.inviteeId,
    required this.inviteeName,
    required this.status,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  factory GroupInvitationModel.fromJson(Map<String, dynamic> json) {
    return GroupInvitationModel(
      id: (json['id'] ?? '').toString(),
      groupId: (json['groupId'] ?? '').toString(),
      groupName: (json['groupName'] ?? '').toString(),
      visibility: (json['visibility'] ?? 'Private').toString(),
      inviterId: (json['inviterId'] ?? '').toString(),
      inviterName: (json['inviterName'] ?? '').toString(),
      inviteeId: (json['inviteeId'] ?? '').toString(),
      inviteeName: (json['inviteeName'] ?? '').toString(),
      status: (json['status'] ?? 'Pending').toString(),
      createdAt: json['createdAt'] != null
          ? (DateTime.tryParse(json['createdAt'].toString()) ?? DateTime.now())
          : DateTime.now(),
    );
  }
}

class GroupJoinRequestModel {
  final String id;
  final String groupId;
  final String userId;
  final String displayName;
  final String publicCode;
  final int level;
  final String? message;
  final String status;
  final DateTime createdAt;

  GroupJoinRequestModel({
    required this.id,
    required this.groupId,
    required this.userId,
    required this.displayName,
    required this.publicCode,
    this.level = 1,
    this.message,
    required this.status,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  factory GroupJoinRequestModel.fromJson(Map<String, dynamic> json) {
    return GroupJoinRequestModel(
      id: (json['id'] ?? '').toString(),
      groupId: (json['groupId'] ?? '').toString(),
      userId: (json['userId'] ?? '').toString(),
      displayName: (json['displayName'] ?? '').toString(),
      publicCode: (json['publicCode'] ?? '').toString(),
      level: (json['level'] as num?)?.toInt() ?? 1,
      message: json['message'] as String?,
      status: (json['status'] ?? 'Pending').toString(),
      createdAt: json['createdAt'] != null
          ? (DateTime.tryParse(json['createdAt'].toString()) ?? DateTime.now())
          : DateTime.now(),
    );
  }
}

class GroupActivityEventModel {
  final String id;
  final String groupId;
  final String? actorUserId;
  final String? actorDisplayName;
  final String eventType;
  final String summary;
  final DateTime createdAt;

  GroupActivityEventModel({
    required this.id,
    required this.groupId,
    this.actorUserId,
    this.actorDisplayName,
    required this.eventType,
    required this.summary,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  factory GroupActivityEventModel.fromJson(Map<String, dynamic> json) {
    return GroupActivityEventModel(
      id: (json['id'] ?? '').toString(),
      groupId: (json['groupId'] ?? '').toString(),
      actorUserId: json['actorUserId']?.toString(),
      actorDisplayName: json['actorDisplayName'] as String?,
      eventType: (json['eventType'] ?? '').toString(),
      summary: (json['summary'] ?? '').toString(),
      createdAt: json['createdAt'] != null
          ? (DateTime.tryParse(json['createdAt'].toString()) ?? DateTime.now())
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'groupId': groupId,
        'actorUserId': actorUserId,
        'actorDisplayName': actorDisplayName,
        'eventType': eventType,
        'summary': summary,
        'createdAt': createdAt.toUtc().toIso8601String(),
      };
}

class GroupLeaderboardEntryModel {
  final int rank;
  final String userId;
  final String displayName;
  final String publicCode;
  final int totalMinutes;
  final int sessionCount;

  GroupLeaderboardEntryModel({
    required this.rank,
    required this.userId,
    required this.displayName,
    required this.publicCode,
    required this.totalMinutes,
    required this.sessionCount,
  });

  factory GroupLeaderboardEntryModel.fromJson(Map<String, dynamic> json) {
    return GroupLeaderboardEntryModel(
      rank: (json['rank'] as num?)?.toInt() ?? 0,
      userId: (json['userId'] ?? '').toString(),
      displayName: (json['displayName'] ?? '').toString(),
      publicCode: (json['publicCode'] ?? '').toString(),
      totalMinutes: (json['totalMinutes'] as num?)?.toInt() ?? 0,
      sessionCount: (json['sessionCount'] as num?)?.toInt() ?? 0,
    );
  }
}

class GroupStatsModel {
  final String groupId;
  final String period;
  final int totalGroupMinutes;
  final int totalSessions;
  final List<GroupLeaderboardEntryModel> leaderboard;

  GroupStatsModel({
    required this.groupId,
    required this.period,
    required this.totalGroupMinutes,
    required this.totalSessions,
    required this.leaderboard,
  });

  factory GroupStatsModel.fromJson(Map<String, dynamic> json) {
    final raw = json['leaderboard'] is List
        ? json['leaderboard'] as List
        : const [];
    return GroupStatsModel(
      groupId: (json['groupId'] ?? '').toString(),
      period: (json['period'] ?? 'Weekly').toString(),
      totalGroupMinutes: (json['totalGroupMinutes'] as num?)?.toInt() ?? 0,
      totalSessions: (json['totalSessions'] as num?)?.toInt() ?? 0,
      leaderboard: raw
          .map((e) => GroupLeaderboardEntryModel.fromJson(
              Map<String, dynamic>.from(e as Map)))
          .toList(),
    );
  }
}

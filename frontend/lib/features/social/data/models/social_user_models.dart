class PublicUserModel {
  final String userId;
  final String displayName;
  final String publicCode;
  final int level;
  final int xp;
  final int currentStreak;
  final String relationshipStatus; // None, RequestSent, RequestReceived, Friends, Blocked, BlockedBy
  final String? friendshipId;

  PublicUserModel({
    required this.userId,
    required this.displayName,
    required this.publicCode,
    this.level = 1,
    this.xp = 0,
    this.currentStreak = 0,
    this.relationshipStatus = 'None',
    this.friendshipId,
  });

  factory PublicUserModel.fromJson(Map<String, dynamic> json) {
    return PublicUserModel(
      userId: (json['userId'] ?? '').toString(),
      displayName: (json['displayName'] ?? '').toString(),
      publicCode: (json['publicCode'] ?? '').toString(),
      level: (json['level'] as num?)?.toInt() ?? 1,
      xp: (json['xp'] as num?)?.toInt() ?? 0,
      currentStreak: (json['currentStreak'] as num?)?.toInt() ?? 0,
      relationshipStatus: (json['relationshipStatus'] ?? 'None').toString(),
      friendshipId: json['friendshipId']?.toString(),
    );
  }
}

class PagedUsersModel {
  final List<PublicUserModel> items;
  final int page;
  final int pageSize;
  final int totalCount;
  final bool hasMore;

  PagedUsersModel({
    required this.items,
    required this.page,
    required this.pageSize,
    required this.totalCount,
    required this.hasMore,
  });

  factory PagedUsersModel.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'] is List ? json['items'] as List : const [];
    return PagedUsersModel(
      items: rawItems
          .map((e) => PublicUserModel.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      page: (json['page'] as num?)?.toInt() ?? 1,
      pageSize: (json['pageSize'] as num?)?.toInt() ?? 20,
      totalCount: (json['totalCount'] as num?)?.toInt() ?? 0,
      hasMore: json['hasMore'] == true,
    );
  }
}

class FriendRequestModel {
  final String friendshipId;
  final String userId;
  final String displayName;
  final String publicCode;
  final int level;
  final String status;
  final DateTime createdAt;

  FriendRequestModel({
    required this.friendshipId,
    required this.userId,
    required this.displayName,
    required this.publicCode,
    this.level = 1,
    required this.status,
    required this.createdAt,
  });

  factory FriendRequestModel.fromJson(Map<String, dynamic> json) {
    return FriendRequestModel(
      friendshipId: (json['friendshipId'] ?? '').toString(),
      userId: (json['userId'] ?? '').toString(),
      displayName: (json['displayName'] ?? '').toString(),
      publicCode: (json['publicCode'] ?? '').toString(),
      level: (json['level'] as num?)?.toInt() ?? 1,
      status: (json['status'] ?? 'Pending').toString(),
      createdAt: json['createdAt'] != null
          ? (DateTime.tryParse(json['createdAt'].toString()) ?? DateTime.now())
          : DateTime.now(),
    );
  }
}

class FriendModel {
  final String friendshipId;
  final String userId;
  final String displayName;
  final String publicCode;
  final int level;
  final int xp;
  final int currentStreak;
  final DateTime friendsSince;

  FriendModel({
    required this.friendshipId,
    required this.userId,
    required this.displayName,
    required this.publicCode,
    this.level = 1,
    this.xp = 0,
    this.currentStreak = 0,
    required this.friendsSince,
  });

  factory FriendModel.fromJson(Map<String, dynamic> json) {
    return FriendModel(
      friendshipId: (json['friendshipId'] ?? '').toString(),
      userId: (json['userId'] ?? '').toString(),
      displayName: (json['displayName'] ?? '').toString(),
      publicCode: (json['publicCode'] ?? '').toString(),
      level: (json['level'] as num?)?.toInt() ?? 1,
      xp: (json['xp'] as num?)?.toInt() ?? 0,
      currentStreak: (json['currentStreak'] as num?)?.toInt() ?? 0,
      friendsSince: json['friendsSince'] != null
          ? (DateTime.tryParse(json['friendsSince'].toString()) ?? DateTime.now())
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'friendshipId': friendshipId,
        'userId': userId,
        'displayName': displayName,
        'publicCode': publicCode,
        'level': level,
        'xp': xp,
        'currentStreak': currentStreak,
        'friendsSince': friendsSince.toUtc().toIso8601String(),
      };
}

class UserPresenceModel {
  final String userId;
  final bool isOnline;
  final String activityState; // Offline, Online, InStudySession, InGroupStudyRoom, InLiveVideo
  final String? activeGroupId;
  final DateTime lastSeenUtc;

  UserPresenceModel({
    required this.userId,
    this.isOnline = false,
    this.activityState = 'Offline',
    this.activeGroupId,
    DateTime? lastSeenUtc,
  }) : lastSeenUtc = lastSeenUtc ?? DateTime.now();

  factory UserPresenceModel.fromJson(Map<String, dynamic> json) {
    return UserPresenceModel(
      userId: (json['userId'] ?? '').toString(),
      isOnline: json['isOnline'] == true,
      activityState: (json['activityState'] ?? 'Offline').toString(),
      activeGroupId: json['activeGroupId']?.toString(),
      lastSeenUtc: json['lastSeenUtc'] != null
          ? (DateTime.tryParse(json['lastSeenUtc'].toString()) ?? DateTime.now())
          : DateTime.now(),
    );
  }
}

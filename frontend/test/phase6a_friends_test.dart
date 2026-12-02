import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:mind_on_track/core/network_client.dart';
import 'package:mind_on_track/features/planner/data/planner_local_store.dart';
import 'package:mind_on_track/features/social/data/models/social_user_models.dart';
import 'package:mind_on_track/features/social/data/repositories/friends_repository.dart';
import 'package:mind_on_track/features/social/presentation/providers/friends_providers.dart';
import 'package:mind_on_track/features/social/presentation/screens/discover_users_screen.dart';
import 'package:mind_on_track/features/social/presentation/screens/friends_hub_screen.dart';
import 'package:mind_on_track/features/social/presentation/screens/user_profile_preview_screen.dart';

class _OfflineAdapter implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    throw DioException(
      requestOptions: options,
      type: DioExceptionType.connectionError,
    );
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Phase 6A Models & Offline Cache', () {
    test('PublicUserModel parses public fields without email', () {
      final user = PublicUserModel.fromJson({
        'userId': 'u-2',
        'displayName': 'Bob Scholar',
        'publicCode': 'BOB00002',
        'level': 4,
        'xp': 450,
        'currentStreak': 7,
        'relationshipStatus': 'RequestSent',
        'friendshipId': 'f-1',
      });

      expect(user.displayName, 'Bob Scholar');
      expect(user.publicCode, 'BOB00002');
      expect(user.relationshipStatus, 'RequestSent');
    });

    test('FriendsRepository reads cached friends when offline', () async {
      final store = PlannerLocalStore();
      await store.writeJsonList('phase6_friends_cache', [
        FriendModel(
          friendshipId: 'f-1',
          userId: 'u-2',
          displayName: 'Cached Friend',
          publicCode: 'CACHED01',
          level: 3,
          xp: 200,
          currentStreak: 5,
          friendsSince: DateTime.now(),
        ).toJson(),
      ]);

      final client = NetworkClient();
      client.dio.httpClientAdapter = _OfflineAdapter();
      final repo = FriendsRepository(client, store);

      final friends = await repo.getFriends();
      expect(friends.length, 1);
      expect(friends.first.displayName, 'Cached Friend');
    });
  });

  group('Phase 6A Screens', () {
    final sampleUser = PublicUserModel(
      userId: 'u-2',
      displayName: 'Bob Scholar',
      publicCode: 'BOB00002',
      level: 4,
      xp: 450,
      currentStreak: 7,
      relationshipStatus: 'None',
    );

    final sampleFriend = FriendModel(
      friendshipId: 'f-1',
      userId: 'u-2',
      displayName: 'Bob Scholar',
      publicCode: 'BOB00002',
      level: 4,
      xp: 450,
      currentStreak: 7,
      friendsSince: DateTime.now(),
    );

    final sampleIncoming = FriendRequestModel(
      friendshipId: 'f-2',
      userId: 'u-3',
      displayName: 'Carol Learner',
      publicCode: 'CAROL003',
      level: 2,
      status: 'Pending',
      createdAt: DateTime.now(),
    );

    testWidgets('DiscoverUsersScreen renders search and results', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            discoverUsersProvider.overrideWith(
              (ref) async => PagedUsersModel(
                items: [sampleUser],
                page: 1,
                pageSize: 20,
                totalCount: 1,
                hasMore: false,
              ),
            ),
          ],
          child: const MaterialApp(home: DiscoverUsersScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Discover Scholars'), findsOneWidget);
      expect(find.text('Bob Scholar'), findsOneWidget);
      expect(find.text('Add'), findsOneWidget);
    });

    testWidgets('FriendsHubScreen and UserProfilePreviewScreen render tabs and actions', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            friendsListProvider.overrideWith((ref) async => [sampleFriend]),
            incomingFriendRequestsProvider
                .overrideWith((ref) async => [sampleIncoming]),
            outgoingFriendRequestsProvider.overrideWith((ref) async => []),
            blockedUsersProvider.overrideWith((ref) async => []),
          ],
          child: const MaterialApp(home: FriendsHubScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Bob Scholar'), findsOneWidget);

      await tester.tap(find.text('Incoming'));
      await tester.pumpAndSettle();
      expect(find.text('Carol Learner'), findsOneWidget);
    });

    testWidgets('UserProfilePreviewScreen renders relationship and block actions', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(home: UserProfilePreviewScreen(user: sampleUser)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Send Friend Request'), findsOneWidget);
      expect(find.text('Block User'), findsOneWidget);
    });
  });
}

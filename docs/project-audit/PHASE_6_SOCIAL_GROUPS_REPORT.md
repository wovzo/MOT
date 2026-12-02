# Phase 6 — Friends, Public & Private Study Groups, and Social Features Report

**Project:** Mind On Track (MOT)  
**Date:** December 2, 2026  
**Stages Completed:** Phase 6A (User Discovery, Friends & Blocking), Phase 6B (Public/Private Study Groups), Phase 6C (Invitations, Join Requests & Member Management), Phase 6D (Real-Time Presence & Group Activity), Phase 6E (Group Study Sessions, Leaderboards & WebRTC Classroom Integration).

---

## 1. Backend & Database Architecture

### Domain Entities & Migrations
- **Extended `User`** ([`User.cs`](file:///d:/Project/MOT/backend/MOT.Domain/Entities/User.cs)): Added `PublicCode` (searchable public identifier without exposing email/password).
- **Phase 6A Entities**: [`Friendship.cs`](file:///d:/Project/MOT/backend/MOT.Domain/Entities/Friendship.cs) (`Pending`, `Accepted`, `Rejected`, `Cancelled`, unique `(RequesterId, AddresseeId)`) and [`UserBlock.cs`](file:///d:/Project/MOT/backend/MOT.Domain/Entities/UserBlock.cs) (unique `(BlockerId, BlockedUserId)`). Migration: `AddPhase6AFriendsAndBlocks`.
- **Phase 6B–6E Entities** ([`StudyGroup.cs`](file:///d:/Project/MOT/backend/MOT.Domain/Entities/StudyGroup.cs)): `StudyGroup` (`Public`/`Private`, `Open`/`ApprovalRequired`, `MaxMembers`, `ClassroomRoomCode`), `StudyGroupMember` (`Owner`/`Admin`/`Member`, `Active`/`Removed`/`Left`/`Banned`), `GroupInvitation`, `GroupJoinRequest`, and `GroupActivityEvent`. Migration: `AddPhase6StudyGroups`.

### APIs & SignalR Hub
- **Friends (`FriendsController`, `/api/friends`)**:
  - `GET /discover`, `GET /users/{userId}`, `GET /` (friends list), `GET /requests/incoming`, `GET /requests/outgoing`, `POST /requests`, `POST /requests/{id}/accept`, `POST /requests/{id}/reject`, `DELETE /requests/{id}`, `DELETE /{friendUserId}`, `GET /blocked`, `POST /block/{targetUserId}`, `DELETE /block/{targetUserId}`, `GET /presence`.
- **Study Groups (`StudyGroupsController`, `/api/studygroups`)**:
  - **6B:** `GET /discover` (Public only), `GET /my`, `GET /{groupId}` (Private requires active membership or pending invite), `POST /`, `POST /{groupId}/join`.
  - **6C:** `GET /invitations/me`, `GET /{groupId}/invitations`, `POST /{groupId}/invitations`, `POST /invitations/{id}/accept`, `POST /invitations/{id}/reject`, `DELETE /invitations/{id}`, `GET /{groupId}/join-requests`, `POST /join-requests/{id}/approve`, `POST /join-requests/{id}/reject`, `DELETE /{groupId}/join-requests/me`, `GET /{groupId}/members`, `PUT /{groupId}/members/{userId}/role`, `DELETE /{groupId}/members/{userId}`, `POST /{groupId}/leave`, `POST /{groupId}/transfer-ownership`.
  - **6D:** `GET /{groupId}/presence`, `GET /{groupId}/activity`.
  - **6E:** `GET /{groupId}/stats?period=Weekly|Monthly`, `POST /{groupId}/study-room/join`, `POST /{groupId}/activity/session-completed`.
- **SignalR (`ClassroomHub`, `/hubs/classroom`) & [`SocialPresenceTracker.cs`](file:///d:/Project/MOT/backend/MOT.Api/Hubs/SocialPresenceTracker.cs)**:
  - Multi-device connection tracking (`Online`, `InStudySession`, `InGroupStudyRoom`, `InLiveVideo`, `Offline`) — user remains online until last connection disconnects.
  - Authorized presence broadcasts (`PresenceUpdated`) to accepted friends and subscribed group members (`SubscribeGroupPresence`).
  - `JoinVideoRoom` validates active `StudyGroupMember` for `grp-*` study-group video rooms while preserving the 6-participant WebRTC limit.

---

## 2. Frontend (Flutter Mobile & Web)

- **Models & Repositories**: [`social_user_models.dart`](file:///d:/Project/MOT/frontend/lib/features/social/data/models/social_user_models.dart), [`study_group_models.dart`](file:///d:/Project/MOT/frontend/lib/features/social/data/models/study_group_models.dart), [`friends_repository.dart`](file:///d:/Project/MOT/frontend/lib/features/social/data/repositories/friends_repository.dart), [`study_groups_repository.dart`](file:///d:/Project/MOT/frontend/lib/features/social/data/repositories/study_groups_repository.dart).
- **Providers & Screens**: [`friends_providers.dart`](file:///d:/Project/MOT/frontend/lib/features/social/presentation/providers/friends_providers.dart), [`study_groups_providers.dart`](file:///d:/Project/MOT/frontend/lib/features/social/presentation/providers/study_groups_providers.dart), [`social_hub_screen.dart`](file:///d:/Project/MOT/frontend/lib/features/social/presentation/screens/social_hub_screen.dart), [`discover_users_screen.dart`](file:///d:/Project/MOT/frontend/lib/features/social/presentation/screens/discover_users_screen.dart), [`user_profile_preview_screen.dart`](file:///d:/Project/MOT/frontend/lib/features/social/presentation/screens/user_profile_preview_screen.dart), [`friends_hub_screen.dart`](file:///d:/Project/MOT/frontend/lib/features/social/presentation/screens/friends_hub_screen.dart), [`discover_groups_screen.dart`](file:///d:/Project/MOT/frontend/lib/features/social/presentation/screens/discover_groups_screen.dart), [`create_group_screen.dart`](file:///d:/Project/MOT/frontend/lib/features/social/presentation/screens/create_group_screen.dart), [`group_details_screen.dart`](file:///d:/Project/MOT/frontend/lib/features/social/presentation/screens/group_details_screen.dart), [`group_members_screen.dart`](file:///d:/Project/MOT/frontend/lib/features/social/presentation/screens/group_members_screen.dart), [`group_invitations_screen.dart`](file:///d:/Project/MOT/frontend/lib/features/social/presentation/screens/group_invitations_screen.dart), [`group_activity_screen.dart`](file:///d:/Project/MOT/frontend/lib/features/social/presentation/screens/group_activity_screen.dart), [`group_leaderboard_screen.dart`](file:///d:/Project/MOT/frontend/lib/features/social/presentation/screens/group_leaderboard_screen.dart).
- **Offline Behavior**: Cached friends list, joined groups, group details, and group activity via `PlannerLocalStore`; membership grants, invitation accepts, and real-time presence are never optimistically granted offline.

---

## 3. Verification & Pending Checks

- **Backend Unit Tests (`MOT.Tests`)**: **549/549 passed** (538 existing + 11 new Phase 6A–6E tests in `MOT.Tests/Social/`).
- **Flutter Static Analysis**: **0 errors, 0 warnings** (`flutter analyze --no-pub --suppress-analytics --no-fatal-infos`).
- **Flutter Tests**: **144/144 passed** (131 existing + 13 new tests across `phase6a_friends_test.dart`, `phase6b_groups_test.dart`, `phase6c_membership_test.dart`, `phase6de_presence_leaderboard_test.dart`).
- **Pending Manual Verification**:
  - Live multi-account end-to-end integration test against a running local MySQL/MariaDB + ASP.NET Core server (Account A/B/C friend requests, private group isolation, SignalR presence, and 2-client WebRTC video/audio).
  - Physical Android/iOS camera and microphone verification (Phase 4A/4B).
  - Push notifications & user content reporting (deferred to Notifications / moderation phase).

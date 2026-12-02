# Remaining Development Roadmap

**Audit Date:** December 2, 2026  
**Principle:** End-to-end vertical slices (`DB -> Backend -> API -> Mobile & Web UI -> Tests`) rather than disconnected screens.

---

## Phase 1 — Core Stabilization, Security & CI Alignment
**Objective:** Fix broken tests, critical Android/security gaps, backend bugs, and CI drift.
- **Backend Tasks:** Rotate historical DB/JWT/SMTP secrets; restrict CORS via config; add `AddRateLimiter` on auth endpoints; add `/health` endpoint; gate `Database.Migrate()` behind `ApplyMigrationsOnStartup`; fix `UpdateTaskCommand` XP award, `User.CurrentStreak`/timezone consistency, and missing FluentValidation validators; align EF Core 8.0.4 dependencies (`MSB3277`).
- **Database Tasks:** None (schema unchanged).
- **Mobile & Web Tasks:** Add `INTERNET` permission to `AndroidManifest.xml`; fix `gamification_ui_and_provider_test.dart` (`ProfileScreen` scroll/viewport); clean up `timer_screen.dart` 3 analyzer warnings; inject `networkClientProvider` consistently; bind `DashboardScreen` greeting to user's `displayName`.
- **Testing & CI Tasks:** Update `frontend.yml` to Flutter `3.47.x` + add `flutter analyze`, `flutter test`, `flutter build web`; add MySQL service container in `backend.yml` to run `MOT.IntegrationTests`.
- **Dependencies:** None (immediate start).
- **Acceptance Criteria:** 100% `MOT.Tests` + `MOT.IntegrationTests` + `flutter test` passing; `flutter analyze` 0 warnings; `MOT.Api` passes `/health` and rate-limit checks.
- **Estimated Effort:** 4–6 developer days.

---

## Phase 2 — Offline Timer, Refresh Tokens & Web/Mobile Parity
**Objective:** Make the core study timer resilient offline, add refresh tokens, and deliver true responsive Web UX.
- **Required Features:** Refresh token rotation + 401 Dio interceptor; offline study session queue (`Drift`/`SQLite` on mobile, `IndexedDB` on web); StudyMode persistence (`Normal`, `Pomodoro`, `DeepFocus`, `Exam`); Session Cancel/Discard; Responsive Web navigation (`NavigationRail` on tablet/desktop, `web/manifest.json` branding); `flutter_secure_storage` on mobile.
- **Backend & DB Tasks:** Add `RefreshTokens` table + `/api/auth/refresh` & `/logout` endpoints; add `StudyMode` + `TargetDurationSeconds` + `IsCancelled` to `StudySession` + `POST /api/studysessions/{id}/cancel` + client-timestamp sync support.
- **Mobile & Web Tasks:** Implement `LayoutBuilder` responsive shell in `HomeScreen` and `VirtualClassroomScreen`; implement local session persistence + background sync; wire `StudyMode` & Cancel button in `TimerScreen`.
- **Testing Tasks:** Unit/widget tests for 401 refresh, offline queue replay, cancel session, and Web viewport tests (`1280x800` & `390x844`).
- **Dependencies:** Phase 1.
- **Acceptance Criteria:** User can start/pause/resume/end a session offline and sync when online; Web renders desktop `NavigationRail`; tokens refresh silently.
- **Estimated Effort:** 10–14 developer days.

---

## Phase 3 — Camera & Presence-Assisted Study Module
**Objective:** Deliver privacy-first in-app Camera ON/OFF study mode on Mobile and Web with local presence detection.
- **Required Features:** Explicit camera consent dialog; Camera ON/OFF toggle in `TimerScreen` (default OFF); Mobile `camera` + `permission_handler` + front/rear switch; Web `getUserMedia` + track cleanup; local presence detection (ML Kit on Mobile, MediaPipe/TF.js on Web); verified focus duration metadata.
- **Backend & DB Tasks:** Add `IsCameraAssisted`, `PresenceSeconds`, `CameraConsentAt` to `StudySession` & `EndStudySessionCommand`.
- **Mobile & Web Tasks:** Declare `CAMERA` in `AndroidManifest.xml` & `NSCameraUsageDescription` in `Info.plist`; build platform-agnostic `CameraStudyService` (Mobile & Web implementations) with strict lifecycle disposal; display verified presence summary on session end.
- **Testing Tasks:** Widget/unit tests for camera state machine & permission denial; real-device Android/iOS camera tests; Chrome/Edge/Safari `getUserMedia` tests.
- **Dependencies:** Phase 2.
- **Acceptance Criteria:** Study timer works normally with camera OFF; toggling Camera ON requests permission, shows local preview, tracks presence locally without uploading video, and stops hardware stream cleanly on OFF/dispose.
- **Estimated Effort:** 10–15 developer days.

---

## Phase 4 — Analytics UI, Planner/Calendar, Exams & Syllabus
**Objective:** Complete solo-study productivity parity with YPT.
- **Required Features:** `AnalyticsScreen` (connecting existing `AnalyticsRepository` + adding subject distribution & calendar heatmap); Weekly/Monthly Calendar Planner, recurring tasks, task reminders (FCM + local notifications); Exams & Syllabus hierarchy (`Exam -> Subject -> Chapter -> Topic -> Revision`).
- **Backend & DB Tasks:** Add `Exams`, `ExamChapters`, `ExamTopics`, `RevisionLogs` tables + CRUD/progress endpoints; add `PlannerEvents` / recurring task fields; add subject-distribution & heatmap analytics queries; add `DailyTask.SubjectId` DTO support.
- **Mobile & Web Tasks:** Build `AnalyticsScreen`, `PlannerCalendarScreen`, `ExamsSyllabusScreen`, and onboarding preferences persistence (timezone, study category, target hours).
- **Testing Tasks:** Backend unit + MySQL integration tests for exam progress & heatmap queries; Flutter widget tests for all new screens.
- **Dependencies:** Phase 2.
- **Acceptance Criteria:** Users can track exam countdowns, syllabus completion %, calendar schedule, and view full study analytics on Mobile & Web.
- **Estimated Effort:** 14–18 developer days.

---

## Phase 5 — Social, Friends, Study Groups, SignalR & Leaderboards
**Objective:** Replace polling/external Jitsi with real-time SignalR study rooms, friends, and leaderboards.
- **Required Features:** User search, friend requests, block/report, privacy settings, friends' live study status; Study Groups CRUD (public/private, invites, group goals); SignalR `ClassroomHub` (live study/pause/break status, reconnection, Redis backplane); optional embedded WebRTC/LiveKit room video; Daily/Weekly/Monthly/Friends/Group Leaderboards & Challenges.
- **Backend & DB Tasks:** Add `Friendships`, `UserBlocks`, `StudyGroups`, `StudyGroupMembers`, `Challenges` tables; add SignalR Hub + Redis cache/backplane + leaderboard aggregation queries.
- **Mobile & Web Tasks:** Build `FriendsScreen`, `GroupsDirectoryScreen`, SignalR-powered `VirtualClassroomScreen`, and `LeaderboardScreen`.
- **Testing Tasks:** Multi-client SignalR integration tests; leaderboard ranking & anti-cheat tests; Flutter widget tests.
- **Dependencies:** Phase 2 (and Phase 3 if live video is embedded in rooms).
- **Acceptance Criteria:** Multi-device live study status updates in <1s via SignalR; friend requests and leaderboards work end-to-end.
- **Estimated Effort:** 18–24 developer days.

---

## Phase 6 — AI Study Assistant, Scanners & Production Hardening
**Objective:** Differentiated AI features, admin/moderation tools, and production launch readiness.
- **Required Features:** AI study assistant (plan generation, session insights, Q&A); document/question scanner (OCR + AI); email verification on registration; multi-device session management; admin/moderation endpoints; load testing & observability.
- **Estimated Effort:** 15–22 developer days.

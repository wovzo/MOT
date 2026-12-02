# Missing Features and Bugs / Technical Debt Register

**Audit Date:** December 2, 2026

---

## REPORT 5 — Missing Features

### Critical Missing Features (Blocking Core Ecosystem & Stated Requirements)
1. **In-App Camera & Video Study Mode:** Camera permission handling, preview, ON/OFF toggle in `TimerScreen`, `getUserMedia` on Web, lifecycle disposal, local presence detection, and camera metadata persistence.
2. **Offline Study Timer Persistence & Sync:** Local SQLite/Drift queue so study sessions can start/pause/resume/end offline and sync on reconnect.
3. **Refresh Tokens & 401 Interceptor:** Backend refresh token issuance/rotation + frontend silent token refresh.
4. **Responsive Web Layout:** `LayoutBuilder` / `NavigationRail` / multi-column desktop & tablet views for Flutter Web.
5. **Android `INTERNET` Permission:** Missing `<uses-permission android:name="android.permission.INTERNET" />` in `AndroidManifest.xml`.

### High-Priority Missing Features (Core YPT Parity)
6. **Real-Time Study Groups & SignalR:** Group creation, public/private discovery, invites, group goals, and SignalR live presence (replacing 10s/20s HTTP polling and external Jitsi links).
7. **Friends & Social Accountability:** User search, friend requests, accept/reject/remove, block/report, privacy settings, live friend study status.
8. **Leaderboards & Challenges:** Daily, weekly, monthly, friends, and group rankings.
9. **Exams & Syllabus Tracker:** Exam countdowns, subjects -> chapters -> topics, completion & revision tracking.
10. **Analytics UI (`AnalyticsScreen`):** Connecting existing `AnalyticsRepository` to Riverpod providers and charts + calendar heatmap + subject distribution.
11. **Study Modes Backend Persistence:** Persisting Normal, Pomodoro, Deep Focus, Exam, Group, Camera modes on `StudySession` + server-backed Pomodoro completion.
12. **Session Cancel / Discard:** Ability to cancel an accidental study session without saving XP/duration.

### Medium-Priority Missing Features
13. **Calendar & Weekly/Monthly Planner:** Timeline-based planning, recurring tasks, task reminders, revision scheduling.
14. **Onboarding Persistence & Preferences:** Country/timezone, study category, exam/subject selection, notification & camera preferences persisted to backend.
15. **Subject Enhancements:** Subject icons, priority, target hours, completed hours, activation/deactivation, and `DailyTask.SubjectId` wiring.
16. **Email Verification on Registration & Multi-Device Session Management.**
17. **Push & Local Notifications:** Firebase Cloud Messaging + `flutter_local_notifications` for Pomodoro/task reminders.

### Low-Priority / Future Enhancements
18. **Social Login** (Google / Apple).
19. **AI Study Assistant, Document Scanner, Question Scanner, Community Feed, Subscriptions, Admin Panel.**

---

## REPORT 6 — Bugs and Technical Debt

| Issue ID | Description | Affected Project | File Path / Endpoint | Severity | Impact | Recommended Fix |
|---|---|---|---|---|---|---|
| **BUG-01** | `gamification_ui_and_provider_test.dart` fails (`92/93`) because `Achievements` button is at `y=613.5` (off-screen in `800x600` viewport) | `frontend` | `test/gamification_ui_and_provider_test.dart:168`, `profile_screen.dart` | **HIGH** | CI/local test suite fails | Call `tester.ensureVisible(...)` before `tap()` or make `ProfileScreen` layout compact/scrollable |
| **BUG-02** | `AndroidManifest.xml` missing `INTERNET` permission | `frontend/android` | `android/app/src/main/AndroidManifest.xml` | **CRITICAL** | Release APK network calls fail on Android | Add `<uses-permission android:name="android.permission.INTERNET" />` |
| **BUG-03** | `UpdateTaskCommandHandler` allows setting `IsCompleted = true` without awarding XP or checking achievements | `MOT.Application` | `Tasks/Commands/UpdateTaskCommand.cs:48-51` (`PUT /api/tasks/{id}`) | **MEDIUM** | Users miss XP when completing tasks via edit | Call `IGamificationService` / `IAchievementService` when transitioning `false -> true` |
| **BUG-04** | Pomodoro mode resets to Stopwatch on reload/resync and stops locally at `0` without calling `endSession` | `frontend` | `timer_screen.dart:106, 239-240` | **MEDIUM** | Pomodoro sessions don't auto-complete or survive app restart | Persist `StudyMode` + target duration on backend `StudySession` |
| **BUG-05** | `User.CurrentStreak` is returned in `UserProfileDto` but never updated; Dashboard streak uses `UtcNow.Date` instead of timezone-adjusted `targetDate` | `MOT.Application` | `GetCurrentUserQuery.cs:55`, `GetDashboardSummaryQueryHandler.cs:157` | **MEDIUM** | Inconsistent streak values near midnight/non-UTC timezones | Compute streak with `targetDate` consistently and update or remove `User.CurrentStreak` |
| **BUG-06** | `DailyTask.SubjectId` exists in DB/Entity but is omitted from `CreateTaskCommand`, `UpdateTaskCommand`, and `DailyTaskDto` | `MOT.Application` | `Tasks/Commands/*`, `DTOs/DailyTaskDto.cs` | **LOW** | Tasks cannot be linked to subjects | Expose `SubjectId?` in task commands & DTOs |
| **DEBT-01** | Historical secrets committed in Git prior to `e5a0f14` | `MOT.Api` / Git | `backend/MOT.Api/appsettings.json` (history) | **CRITICAL** | Compromised DB, JWT, and SMTP credentials if history exposed | Rotate all DB/JWT/SMTP secrets immediately |
| **DEBT-02** | Wildcard CORS (`AllowAll` + custom `*` middleware) and missing Rate Limiting | `MOT.Api` | `Program.cs:55-63, 150-166` | **HIGH** | CSRF/origin exposure & auth brute-force risk | Restrict `WithOrigins(...)` via config and add `AddRateLimiter` |
| **DEBT-03** | Plaintext `SharedPreferences` JWT storage (`localStorage` on Web) & no refresh tokens | `frontend` / `MOT.Api` | `network_client.dart`, `auth_repository.dart` | **HIGH** | XSS token theft on Web; forced re-login on expiry | Use `flutter_secure_storage` (Mobile), HttpOnly cookies/refresh flow (Web) |
| **DEBT-04** | Flutter version mismatch (`3.19.x` in CI vs `3.47.1` local) & CI skips tests/analyze/web | `.github/workflows` | `.github/workflows/frontend.yml`, `theme.dart` | **HIGH** | Recurring `CardTheme`/`withOpacity` conflicts & unverified PRs | Upgrade CI to Flutter `3.47.x` and run `analyze`, `test`, `build web` |
| **DEBT-05** | `dbContext.Database.Migrate()` runs unconditionally on startup | `MOT.Api` | `Program.cs:142-146` | **MEDIUM** | Multi-instance race condition & startup coupling | Gate behind `ApplyMigrationsOnStartup` or dedicated migration job |
| **DEBT-06** | `MOT.Tests.csproj` emits `MSB3277` (`EF Core Relational 8.0.2` vs `8.0.4`); missing `.sln` omits `MOT.IntegrationTests` | `backend` | `MOT.Tests.csproj`, `setup_sln.sh` | **LOW** | Build warning & incomplete solution setup | Align EF Core package versions and add `MOT.IntegrationTests` to `setup_sln.sh` |
| **DEBT-07** | 7 frontend repositories/screens instantiate `NetworkClient()` directly instead of `networkClientProvider`; `go_router` & `google_fonts` unused | `frontend` | `lib/features/*`, `pubspec.yaml` | **LOW** | Harder mocking & bloated dependencies | Inject `networkClientProvider`; adopt or remove unused packages |
| **DEBT-08** | `timer_screen.dart` has 3 analyzer warnings & `DashboardScreen` hardcodes `'Scholar'` greeting | `frontend` | `timer_screen.dart:397,399`, `dashboard_screen.dart` | **LOW** | Analyzer noise & impersonal greeting | Clean up null assertions; bind `userProfileProvider` display name |

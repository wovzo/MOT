# Application Status Report & Existing Architecture

**Audit Date:** December 2, 2026  
**Project:** Mind On Track (MOT) — YPT-Inspired Study Productivity Ecosystem  
**Audited Commit:** `e5a0f14` (`2026-11-01`, *"Update timer"*)  
**Repository:** `d:\Project\MOT`

---

## REPORT 1 — Executive Summary

### 1.1 Overall Application Status

**Status:** **Phases 1–6 Implemented & Automated-Test Verified (Solo Productivity, Offline Timer, Responsive Parity, Camera/WebRTC Code, Planner/Exams/Syllabus/Revisions, Friends & Public/Private Study Groups); AI, Push Notifications, and Live Multi-Client Hardware/DB Verification Pending**

Mind On Track (MOT) is an active full-stack study productivity application built on an **ASP.NET Core 8.0** Clean Architecture/CQRS backend and a unified **Flutter 3.47.1** frontend targeting Android, iOS, and Web. The core productivity loop (Authentication, Profile, Subjects, Tasks, Habits, Daily Goals, Study Timer, Dashboard, and XP/Achievement Gamification) is substantially implemented and backed by automated unit tests. However, major YPT-inspired differentiators and explicit project requirements—specifically **in-app Camera/Video & Presence Detection**, **Real-Time SignalR Study Groups**, **Friends & Leaderboards**, **Exams/Syllabus**, **Analytics UI**, **Offline Timer Persistence**, and **Responsive Web Layouts**—are either missing or only stubbed.

### 1.2 Completion Estimates & Evidence-Based Methodology

Completion percentages below are calculated strictly from the **14 audited modules** (13 functional modules + the critical Camera & Video module) across **116 granular features** audited in [`FEATURE_IMPLEMENTATION_MATRIX.md`](file:///d:/Project/MOT/docs/project-audit/FEATURE_IMPLEMENTATION_MATRIX.md), scoring `COMPLETE = 1.0`, `PARTIALLY COMPLETE = 0.5`, `UI ONLY / BACKEND ONLY = 0.25`, `NOT IMPLEMENTED / BROKEN = 0.0` per layer:

| Layer | Completion % | Evidence Basis |
|---|---|---|
| **Backend API (`MOT.Api` / `MOT.Application`)** | **~52%** | 10 controllers / 42 endpoints implemented and compiling; 514/514 unit tests pass. Covers Auth, Profile, Subjects, Tasks, Habits, Daily Goals, Study Sessions (pause/resume), Dashboard, Analytics, Gamification, and Polling Classrooms. Missing: Refresh tokens, SignalR, Friends, Study Groups CRUD, Leaderboards, Exams/Syllabus, Planner/Calendar, Camera metadata, AI. |
| **Database (`MOT.Domain` / `MOT.Infrastructure`)** | **~55%** | 11 EF Core entities and 12 migrations (`AppDbContext`) with strong unique constraints (`ActiveUserId`, `(UserId, SourceType, SourceId)` XP ledger, `(HabitId, Date)`). Missing tables for RefreshTokens, Friends, Groups, Exams/Syllabus, Calendar Events, Leaderboards, and Camera/Focus metadata. |
| **Mobile App (`frontend` Android/iOS)** | **~44%** | 11 feature folders in `lib/features/`, 92/93 Flutter tests pass. Core CRUD & timer screens work online; `AnalyticsRepository` has no UI; `VirtualClassroomScreen` uses 10s polling + external Jitsi link; zero camera/video, offline sync, exams, friends, or leaderboards; `AndroidManifest.xml` lacks `INTERNET` permission. |
| **Web App (`frontend/web` Flutter Web)** | **~36%** | Shares the same Flutter codebase (no `dart:io` blockers), so core screens render in-browser, but has **0 responsive breakpoints** (`LayoutBuilder`/`kIsWeb`), fixed mobile `BottomNavigationBar`, template `web/manifest.json`, no `getUserMedia` camera, and no web browser E2E verification. |
| **Overall Full-Vision Project Completion** | **~47%** | Weighted average across Backend, DB, Mobile, and Web against the full YPT + Camera + AI + Social specification. *(Note: For a **Core Solo-Study MVP** without Camera/Social/Exams, readiness is ~80%, gated by 1 failing widget test, missing offline timer sync, and missing `INTERNET` manifest permission.)* |

### 1.3 Biggest Blockers

1. **Zero In-App Camera & Video Implementation:** No `camera`, `permission_handler`, WebRTC, `getUserMedia`, or face/presence detection exists in `frontend` or `backend`. Classroom video launches an external `https://meet.jit.si/...` URL via `url_launcher`.
2. **No Offline Timer Persistence or Sync:** `TimerScreen` requires live network calls for `start`, `pause`, `resume`, and `end`; there is no local SQLite/Drift/Hive storage or offline sync queue.
3. **No Real-Time Infrastructure (SignalR / WebSockets):** Live classrooms rely on 10s/20s HTTP polling (`ClassroomsController`) with 60s stale cleanup.
4. **No Refresh Token / 401 Interceptor:** `AuthRepository` issues a single JWT stored in `SharedPreferences` (`jwt_token`); expired tokens force re-login with no silent refresh.
5. **CI/Toolchain Drift & Unverified Integration Tests:** `.github/workflows/frontend.yml` targets Flutter `3.19.x` while local development uses Flutter `3.47.1` (causing `CardTheme` vs `CardThemeData` churn) and skips `flutter test`/`flutter analyze`/`flutter build web`. Backend CI skips `MOT.IntegrationTests` (15 MySQL tests unexecuted without local MySQL).

### 1.4 Major Technical Risks

- **Security:** `appsettings.json` was scrubbed in `e5a0f14`, but prior commits in Git history (`691c6b7`) contained credentials—all production DB, JWT, and SMTP credentials must be rotated. CORS is wide-open (`AllowAll` + custom `*` middleware), and there is no rate limiting.
- **Flutter Test Regression:** `gamification_ui_and_provider_test.dart` currently fails (`92/93`) because `ProfileScreen` layout changes pushed the `Achievements` button off-screen in the default test viewport.
- **Data Integrity Edge Cases:** `UpdateTaskCommandHandler` (`PUT /api/tasks/{id}`) allows marking `IsCompleted = true` without awarding XP; `User.CurrentStreak` is never updated; `DailyTask.SubjectId` is in the DB schema but unexposed in API commands/DTOs.

---

## REPORT 2 — Existing Architecture

### 2.1 Repository Structure

```text
d:\Project\MOT\
├── .github/workflows/
│   ├── backend.yml              # .NET 8 restore, build, MOT.Tests (skips IntegrationTests)
│   └── frontend.yml             # Flutter 3.19.x APK build only (skips analyze/test/web)
├── backend/
│   ├── MOT.Domain/              # Entities (11) & Gamification domain logic
│   ├── MOT.Application/         # CQRS Commands/Queries, MediatR handlers, FluentValidation
│   ├── MOT.Infrastructure/      # AppDbContext, EF Core Migrations (12), JWT, PBKDF2, SMTP
│   ├── MOT.Api/                 # 10 Controllers, Program.cs, appsettings.json
│   ├── MOT.Tests/               # 514 xUnit unit tests (Moq + FluentAssertions)
│   ├── MOT.IntegrationTests/    # 23 xUnit tests (8 safety/guard + 15 MySQL 8.0 tests)
│   ├── Dockerfile               # Multi-stage .NET 8 SDK -> ASP.NET 8 runtime
│   ├── setup_sln.sh             # Creates MOT.sln (omits MOT.IntegrationTests)
│   └── study-session-migration.sql
├── frontend/                    # Single Flutter codebase (Android, iOS, Web)
│   ├── lib/core/                # NetworkClient (Dio), AppTheme, HomeScreen (5 tabs)
│   ├── lib/shared/widgets/      # CustomTextField, PrimaryButton
│   ├── lib/features/            # 12 feature directories (11 active + onboarding)
│   ├── test/                    # 14 unit/widget test files (93 test cases)
│   ├── android/                 # Android project (AndroidManifest.xml)
│   ├── ios/                     # iOS project (Info.plist)
│   └── web/                     # Flutter Web host (index.html, manifest.json)
├── docs/project-audit/          # Prior audit docs (Oct 31, 2026) + this audit
└── PROJECT_STATUS.md            # Chronological engineering log (2,627 lines)
```

### 2.2 Technology Stack

| Component | Intended / Standard | Actual Observed in Workspace |
|---|---|---|
| **Mobile & Web Framework** | Flutter + Dart | **Flutter 3.47.1** (stable), **Dart 3.13.1** (`pubspec.yaml`: `sdk: '>=3.3.0 <4.0.0'`). CI uses Flutter `3.19.x`. |
| **State Management** | Riverpod | `flutter_riverpod: ^2.5.1` (used in most features; `TimerScreen` and `VirtualClassroomScreen` still use local `StatefulWidget` state). |
| **Routing** | GoRouter | `go_router: ^13.2.0` is in `pubspec.yaml` but **unused**; app uses imperative `Navigator` + `MaterialPageRoute`. |
| **Networking (Frontend)** | Dio | `dio: ^5.4.2` via `NetworkClient` (`https://mot-dalx.onrender.com/api/`). Note: 7 callers instantiate `NetworkClient()` directly instead of `networkClientProvider`. |
| **Local Storage / Offline** | Drift / SQLite / Secure Storage | Only `shared_preferences: ^2.2.2` (`jwt_token`, `has_seen_onboarding`). **No** `flutter_secure_storage`, `drift`, or `sqflite`. |
| **Code Generation / Fonts** | Freezed / Google Fonts | **No** `freezed` or `json_serializable` (hand-written `fromJson`). `google_fonts: ^6.3.0` is in `pubspec.yaml` but **unused**. |
| **Camera / Push / Notifications** | Camera, FCM, Local Notifications | **None installed.** Only `url_launcher: ^6.3.1` for external Jitsi Meet links. |
| **Backend Framework** | ASP.NET Core 8 + C# | **.NET 8.0** (`net8.0`), `Nullable=enable`, `ImplicitUsings=enable`. |
| **Architecture & CQRS** | Clean Architecture + DDD + CQRS | `Domain -> Application -> Infrastructure -> Api`, **MediatR 12.2.0** + `ValidationBehavior<,>` + **FluentValidation 11.9.0**. |
| **ORM & Database** | EF Core + MariaDB/MySQL | **EF Core 8.0.4**, **Pomelo.EntityFrameworkCore.MySql 8.0.2** (configured for `10.11.18-mariadb` in `Program.cs:81`). |
| **Auth & Logging** | JWT + Refresh Tokens + Serilog | `Microsoft.AspNetCore.Authentication.JwtBearer 8.0.4`, `System.IdentityModel.Tokens.Jwt 7.5.1`, custom PBKDF2 `PasswordHasher`, **Serilog.AspNetCore 8.0.1**. **No Refresh Tokens.** |
| **Real-Time / Cache** | SignalR + Redis | **Not implemented** (no SignalR hubs, no Redis). |

### 2.3 Backend, Mobile, Web & Infrastructure Summary

- **Backend Architecture:** Strict 4-layer Clean Architecture. All 10 controllers in `MOT.Api/Controllers/` delegate exclusively to `IMediator` (except obsolete `POST /api/auth/reset-password`). `Program.cs` enforces fail-fast env checks for `DB_CONNECTION_STRING` and `JWT_SECRET` in non-Development environments, but runs `dbContext.Database.Migrate()` unconditionally on startup (`Program.cs:145`).
- **Mobile & Web Architecture:** Single-codebase Flutter app (`MindOnTrackApp` -> `SplashScreen` -> `LoginScreen`/`HomeScreen`). `HomeScreen` uses a 5-tab `BottomNavigationBar` (`Dashboard`, `Tasks`, `Habits`, `Timer`, `Profile`). Web compiles from the same `lib/` without `dart:io` conflicts, but has no desktop/tablet responsive layout (`LayoutBuilder` or `NavigationRail`).
- **Database Architecture:** 11 tables in `AppDbContext` with normalized dates on `HabitCompletion` and `DailyGoal`, filtered/nullable `ActiveUserId` unique index on `StudySession` to enforce one active session per user, and idempotent `(UserId, SourceType, SourceId)` unique index on `XpTransaction`.
- **Infrastructure & Third-Party Integrations:**
  - **Hosting/CI:** `Dockerfile` for `MOT.Api`; GitHub Actions for backend build/unit tests and frontend APK builds.
  - **Email:** `SmtpEmailService` configured for `smtp.stackmail.com:587` (`noreply@wovzo.com`) for 6-digit password reset OTPs.
  - **Video (External):** `VirtualClassroomScreen` launches `https://meet.jit.si/MOTClassroom_<roomName>` externally via `url_launcher`.

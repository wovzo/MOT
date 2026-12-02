# Recommended Next Implementation Tasks

**Audit Date:** December 2, 2026  
**Completed Phases:** Phases 1–6 (Core Stabilization, Offline Timer, Responsive Mobile/Web Parity, Personal Camera + WebRTC Live Video, Planner & Exam Management, Friends & Public/Private Study Groups & Social Features).  
**Pending Manual Verification:** Physical camera/microphone hardware checks (Phase 4A), two-client live WebRTC video/audio verification (Phase 4B), and live multi-account social/presence integration against local MySQL + API (Phase 6).  
**Recommended Next Phase:** **Phase 7+ — Push Notifications, Content Reporting, and AI Study Assistant**.

---

## Top 5 Highest-Priority Implementation Tasks

### Task 1 — Fix Failing Flutter Test, Analyzer Warnings & Android `INTERNET` Permission
- **Why It Matters:** `flutter test` currently fails (`92/93`) on `ProfileScreen` navigation, `timer_screen.dart` has 3 analyzer warnings, and release Android builds lack `INTERNET` permission in `AndroidManifest.xml` (causing all API calls to fail on real Android devices).
- **Affected Files:**
  - `frontend/test/gamification_ui_and_provider_test.dart`
  - `frontend/lib/features/profile/presentation/screens/profile_screen.dart`
  - `frontend/lib/features/timer/presentation/screens/timer_screen.dart`
  - `frontend/android/app/src/main/AndroidManifest.xml`
- **Dependencies:** None.
- **Expected Result:** `flutter test` passes `93/93`, `flutter analyze` has 0 warnings, and Android release builds can reach the API.
- **Acceptance Criteria:**
  - `flutter test --no-pub` exits `0` with `93/93` passing.
  - `flutter analyze --no-pub` reports `0 errors, 0 warnings`.
  - `AndroidManifest.xml` includes `<uses-permission android:name="android.permission.INTERNET" />`.

---

### Task 2 — Backend Security Hardening (Secret Rotation, CORS, Rate Limiting & Startup Migration Guard)
- **Why It Matters:** Historical commits exposed DB/JWT/SMTP credentials; `Program.cs` currently allows wildcard CORS (`AllowAll` + custom `*` middleware), has no rate limiting on auth/OTP endpoints, and runs `Database.Migrate()` unconditionally on boot.
- **Affected Files:**
  - `backend/MOT.Api/Program.cs`
  - `backend/MOT.Api/appsettings.json` / `appsettings.Development.json`
  - Hosting environment variables (Render / DB / SMTP)
- **Dependencies:** None.
- **Expected Result:** Secrets rotated out-of-band, CORS locked to configured origins, auth endpoints rate-limited, `/health` endpoint live, and startup migrations gated by config.
- **Acceptance Criteria:**
  - `GET /health` returns `200 OK`.
  - Repeated calls to `POST /api/auth/login` and `/forgot-password` trigger `429 Too Many Requests` above threshold.
  - `Cors:AllowedOrigins` is enforced and wildcard inline middleware is removed.
  - `Database.Migrate()` only runs when `ApplyMigrationsOnStartup=true`.

---

### Task 3 — Align CI/CD Pipelines & Fix Backend Integrity Bugs (`UpdateTask` XP & Streak Timezone)
- **Why It Matters:** `frontend.yml` is pinned to Flutter `3.19.x` (causing `CardTheme`/`withOpacity` churn against local `3.47.1`) and skips `analyze`, `test`, and `build web`. Meanwhile, `UpdateTaskCommand` skips XP awards on completion, and `GetDashboardSummaryQueryHandler` computes streaks using `UtcNow.Date` instead of `targetDate`.
- **Affected Files:**
  - `.github/workflows/frontend.yml`, `.github/workflows/backend.yml`
  - `backend/MOT.Application/Tasks/Commands/UpdateTaskCommand.cs`
  - `backend/MOT.Application/Dashboard/Queries/GetDashboardSummaryQueryHandler.cs`
  - `backend/MOT.Application/StudySessions/Commands/EndStudySessionCommand.cs` (+ missing validators)
- **Dependencies:** Task 1.
- **Expected Result:** CI catches regressions on every PR, `PUT /api/tasks/{id}` awards XP consistently, and streak calculations respect user timezone.
- **Acceptance Criteria:**
  - `frontend.yml` runs on Flutter `3.47.x` and executes `flutter analyze`, `flutter test`, and `flutter build web`.
  - Unit tests verify `UpdateTaskCommand` awards XP when `IsCompleted` changes `false -> true` and `GetDashboardSummaryQueryHandler` uses `targetDate`.

---

### Task 4 — Implement Refresh Token Rotation & Frontend 401 Interceptor + Secure Storage
- **Why It Matters:** Currently, JWTs are stored in plaintext `SharedPreferences` (`localStorage` on Web) with no refresh token mechanism, causing abrupt session loss on expiry and XSS exposure on Web.
- **Affected Files:**
  - `backend/MOT.Domain/Entities/RefreshToken.cs` (new), `AppDbContext.cs` + new migration
  - `backend/MOT.Application/Handlers/*` (`Login`, `Refresh`, `Logout`)
  - `frontend/lib/core/network_client.dart`, `frontend/lib/features/auth/data/auth_repository.dart`
- **Dependencies:** Tasks 1–3.
- **Expected Result:** Short-lived access JWTs paired with rotating refresh tokens, queued 401 retry in Dio, and `flutter_secure_storage` on Mobile.
- **Acceptance Criteria:**
  - Expired access token triggers automatic `/api/auth/refresh` and retries the failed request transparently.
  - Revoked/reused refresh token invalidates the token family.

---

### Task 5 — Implement Offline-Capable Study Timer Sync & Responsive Web Shell
- **Why It Matters:** The study timer is the core product loop, but currently fails completely without live internet. Simultaneously, Flutter Web renders a mobile-only `BottomNavigationBar` on desktop screens.
- **Affected Files:**
  - `frontend/lib/features/timer/*` (local persistence via `drift`/`sqflite` + sync queue + Cancel/Discard + `StudyMode`)
  - `backend/MOT.Domain/Entities/StudySession.cs` + `StudySessionsController.cs` (`cancel` endpoint, `StudyMode`)
  - `frontend/lib/core/presentation/screens/home_screen.dart` (`LayoutBuilder` + `NavigationRail` for Web/Tablet)
  - `frontend/web/manifest.json`
- **Dependencies:** Task 4.
- **Expected Result:** Users can study reliably offline and sync when reconnected, and Web users get a proper responsive desktop/tablet layout.
- **Acceptance Criteria:**
  - Starting, pausing, resuming, and ending a session in airplane mode persists locally and reconciles with the backend upon reconnection without duplicate sessions.
  - Web renders `NavigationRail` at widths `>= 800px` and `BottomNavigationBar` below `800px`.

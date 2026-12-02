# Security, Performance, and Quality Audit

**Audit Date:** December 2, 2026

---

## 1. Security Audit

| Area | Status | Findings & Evidence | Risk |
|---|---|---|---|
| **Secrets Management** | **Needs Rotation** | `MOT.Api/appsettings.json` was scrubbed (`""`) in commit `e5a0f14`, and `Program.cs` enforces env vars `DB_CONNECTION_STRING` and `JWT_SECRET` in non-Development environments. However, prior commits in Git history (`691c6b7`) contained credentials. **Action:** Rotate DB, JWT, and SMTP credentials and purge Git history if repo is shared/public. | **HIGH** |
| **JWT & Refresh Tokens** | **Incomplete** | `JwtBearer` validates Issuer, Audience, Lifetime, and Symmetric key (`Program.cs:116-129`). **No refresh token mechanism or rotation exists**; expired tokens require full re-login. | **MEDIUM** |
| **Frontend Token Storage** | **Weak** | `AuthRepository` and `NetworkClient` store `jwt_token` in `SharedPreferences` (unencrypted on Android/iOS, `localStorage` on Web — vulnerable to XSS). | **HIGH** |
| **Password Hashing** | **Strong** | Custom PBKDF2 `PasswordHasher` in `MOT.Infrastructure`. | **LOW** |
| **CORS Policy** | **Overly Permissive** | `Program.cs:55-63, 150-166` configures `"AllowAll"` (`AllowAnyOrigin().AllowAnyMethod().AllowAnyHeader()`) plus inline middleware injecting `Access-Control-Allow-Origin: *`, overriding `Cors:AllowedOrigins` in `appsettings.Development.json`. | **HIGH** |
| **Rate Limiting** | **Missing** | No ASP.NET Core `AddRateLimiter` on `/api/auth/login`, `/register`, or `/forgot-password` (OTP brute-force / email spam risk). | **HIGH** |
| **Ownership Validation** | **Strong** | All user-scoped handlers filter by `ICurrentUserService.UserId`. | **LOW** |
| **Input Validation** | **Partial** | `ValidationBehavior` runs FluentValidation on most commands, but `SendPasswordResetOtpCommand`, `ResetPasswordWithOtpCommand`, `EndStudySessionCommand`, and `GetDashboardSummaryQuery` lack validators. | **MEDIUM** |
| **Logging & Audit** | **Basic** | Serilog writes to console (`Program.cs:20-26`). No structured security audit trail or `/health` endpoint. | **LOW** |
| **Camera Privacy** | **Implemented (Code)** | Explicit user toggle (default OFF), consent/permission handling, metadata-only (`WasCameraEnabled`, `CameraEnabledSeconds`) in Phase 4A; physical hardware check pending. | **LOW** |
| **Social & Group Privacy (Phase 6)** | **Strong (Automated Verified)** | Public user discovery omits email/password; `UserBlock` prevents requests & group invites; private groups hidden from discovery and require active membership/invitation for details, members, activity, stats, presence, and `grp-*` WebRTC rooms. User content reporting is deferred to a future moderation phase. | **LOW** |

---

## 2. Performance Audit

| Area | Findings & Evidence | Impact | Recommendation |
|---|---|---|---|
| **Dashboard Querying** | `GetDashboardSummaryQueryHandler` runs ~8 sequential EF Core queries and loads all `Tasks` and `Habits.Completions` into memory for aggregation. `GetFocusAnalyticsSummaryQueryHandler` also runs ~8 sequential queries. | Latency grows linearly with user history | Push aggregations (`Count`, `Sum`) to SQL and paginate/bound date ranges. |
| **Classroom Real-Time** | `VirtualClassroomScreen` polls `GET /participants` every 10s and `POST /ping` every 20s; `ClassroomsController` cleans up stale >60s rows on each call. | High HTTP overhead & 10–60s stale state lag | Replace with SignalR Hub + Redis backplane for multi-instance scaling. |
| **Unbounded Lists** | `GET /api/studysessions`, `GET /api/tasks`, `GET /api/habits` have no pagination (`page`, `pageSize`). | Slow payloads & mobile memory pressure over time | Add cursor or offset pagination (`page`, `pageSize`). |
| **Timer Accuracy & Battery** | `TimerScreen` uses server `AccumulatedSeconds` on load/resume + local 1s `Timer.periodic`. No continuous API polling during study (good), but `didChangeAppLifecycleState` only resyncs if `_activeSession != null`. | Low battery impact currently; will increase significantly once Camera + ML Kit is added | Throttle camera presence inference (e.g., 1 frame every 5–10s) rather than 30fps. |
| **Caching** | No Redis or `IMemoryCache` configured. | Repeated DB hits on dashboard & leaderboards | Add Redis for leaderboards, room presence, and distributed locks. |
| **Dio Instantiation** | 7 frontend callers construct `NetworkClient()` directly instead of using `networkClientProvider`. | Duplicate `Dio` instances & missed shared interceptors | Inject `networkClientProvider` via Riverpod everywhere. |

---

## 3. Code Quality & Static Analysis Summary

- **Backend:** Compiles with **0 Errors, 0 Warnings** (`MOT.Api`, `MOT.IntegrationTests`), though `MOT.Tests` emits `MSB3277` (`EF Core Relational 8.0.2` vs `8.0.4`).
- **Frontend (`flutter analyze --no-pub`):** **0 Errors, 3 Warnings, 87 Infos (90 total)**:
  - 3 warnings in `timer_screen.dart:397,399` (`unnecessary_null_comparison`, `unnecessary_non_null_assertion`).
  - `use_build_context_synchronously` infos in `daily_goals_screen.dart:167`, `subjects_screen.dart:177`, `task_dashboard_screen.dart:261`.
  - ~80 `withOpacity` deprecation infos across screens (`withValues()` replacement in Flutter 3.47.1, conflicted with CI's Flutter 3.19.x).

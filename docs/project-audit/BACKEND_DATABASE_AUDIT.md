# Backend and Database Audit

**Audit Date:** December 2, 2026 (Updated through Phase 5)  
**Scope:** `MOT.Domain`, `MOT.Application`, `MOT.Infrastructure`, `MOT.Api`, `MOT.Tests`, `MOT.IntegrationTests`.

> **Phase 5 Update:** Extended `DailyTask` (`Priority`, `DueDate`, `RecurrenceType`, `RecurrenceDays`, `RecurrenceEndDate`, `ClientTaskId`), added `Exam`, `SyllabusChapter`, `SyllabusTopic`, and `RevisionSchedule` entities + EF Core migration `AddPlannerExamsSyllabusRevisions`, and added `ExamsController`, `SyllabusController`, `RevisionsController`, and Phase 5 `DashboardSummaryDto` fields (`538/538` `MOT.Tests` passing).

---

## 1. Architecture & Configuration Findings

- **Clean Architecture + CQRS:** `MOT.Api` controllers dispatch exclusively through `IMediator` (`MediatR 12.2.0`) with `ValidationBehavior<,>` (`FluentValidation 11.9.0`).
- **Missing `.sln` & Incomplete `setup_sln.sh`:** No `.sln` file exists in `backend/`; `setup_sln.sh` creates `MOT.sln` with 5 projects but omits `MOT.IntegrationTests`.
- **NuGet Version Conflict (`MSB3277`):** `MOT.Tests` triggers `MSB3277` between `Microsoft.EntityFrameworkCore.Relational` `8.0.2` (pulled transitively by `Pomelo.EntityFrameworkCore.MySql 8.0.2`) and `8.0.4` (referenced directly by `MOT.Application`/`MOT.Infrastructure`/`MOT.Api`).
- **Unconditional Startup Migration (`Program.cs:142-146`):** `dbContext.Database.Migrate()` runs on every boot regardless of environment or `ApplyMigrationsOnStartup: false` in `appsettings.Development.json`.
- **No SignalR, Redis, HealthChecks, or Background Jobs:** None configured in `Program.cs`.

---

## 2. Complete API Endpoint Inventory (42 Endpoints across 10 Controllers)

*(Note: Web and Mobile share the same Flutter `Dio` repositories, so integration status applies to both platforms identically.)*

| Endpoint | Method | Feature | Auth | Backend Status | Mobile / Web Integration |
|---|---|---|---|---|---|
| `/api/auth/register` | POST | Auth | Anonymous | COMPLETE | Integrated (`AuthRepository.register`) |
| `/api/auth/login` | POST | Auth | Anonymous | COMPLETE | Integrated (`AuthRepository.login`) |
| `/api/auth/me` | GET | Profile | `[Authorize]` | COMPLETE | Integrated (`AuthRepository.getCurrentUser`) |
| `/api/auth/reset-password` | POST | Auth | Anonymous | BROKEN / OBSOLETE (returns 400 disabled) | Unused in UI (dead method in `AuthRepository`) |
| `/api/auth/forgot-password` | POST | Auth | Anonymous | COMPLETE | Integrated (`ForgotPasswordOtpDialog`) |
| `/api/auth/reset-password-otp` | POST | Auth | Anonymous | COMPLETE | Integrated (`ForgotPasswordOtpDialog`) |
| `/api/auth/change-password` | POST | Profile | `[Authorize]` | COMPLETE | Integrated (`SettingsScreen`) |
| `/api/auth/profile` & `/api/auth/me` | PUT | Profile | `[Authorize]` | COMPLETE | Integrated (`ProfileScreen`) |
| `/api/auth/account` & `/api/auth/me` | DELETE | Profile | `[Authorize]` | COMPLETE | Integrated (`SettingsScreen`) |
| `/api/analytics/summary` | GET | Analytics | `[Authorize]` | COMPLETE | Repo only (`AnalyticsRepository`, no UI) |
| `/api/analytics/daily` | GET | Analytics | `[Authorize]` | COMPLETE | Repo only (`AnalyticsRepository`, no UI) |
| `/api/analytics/weekly` | GET | Analytics | `[Authorize]` | COMPLETE | Repo only (`AnalyticsRepository`, no UI) |
| `/api/classrooms/{roomName}/participants` | GET | Classroom | `[Authorize]` | COMPLETE (polling) | Integrated (`VirtualClassroomScreen`, 10s poll) |
| `/api/classrooms/{roomName}/join` | POST | Classroom | `[Authorize]` | COMPLETE | Integrated (`VirtualClassroomScreen`) |
| `/api/classrooms/{roomName}/ping` | POST | Classroom | `[Authorize]` | COMPLETE | Integrated (`VirtualClassroomScreen`, 20s poll) |
| `/api/classrooms/{roomName}/leave` | POST | Classroom | `[Authorize]` | COMPLETE | Integrated (`VirtualClassroomScreen`) |
| `/api/dailygoals/progress` | GET | Daily Goals | `[Authorize]` | COMPLETE | Integrated (`DailyGoalsScreen`) |
| `/api/dailygoals` | POST | Daily Goals | `[Authorize]` | COMPLETE | Integrated (`DailyGoalsScreen`) |
| `/api/dashboard` | GET | Dashboard | `[Authorize]` | COMPLETE | Integrated (`DashboardScreen`) |
| `/api/gamification/summary` | GET | Gamification | `[Authorize]` | COMPLETE | Integrated (`ProfileScreen`, `DashboardScreen`) |
| `/api/gamification/achievements` | GET | Gamification | `[Authorize]` | COMPLETE | Integrated (`AchievementsScreen`) |
| `/api/gamification/history` | GET | Gamification | `[Authorize]` | COMPLETE | Integrated (`ProfileScreen`) |
| `/api/habits` | GET | Habits | `[Authorize]` | COMPLETE | Integrated (`HabitDashboardScreen`) |
| `/api/habits` | POST | Habits | `[Authorize]` | COMPLETE | Integrated (`HabitDashboardScreen`) |
| `/api/habits/{id}` | GET | Habits | `[Authorize]` | COMPLETE | Unused in UI |
| `/api/habits/{id}/toggle` | POST | Habits | `[Authorize]` | COMPLETE | Integrated (`HabitDashboardScreen`) |
| `/api/habits/{id}` | PUT | Habits | `[Authorize]` | COMPLETE | Integrated (`HabitDashboardScreen`) |
| `/api/habits/{id}` | DELETE | Habits | `[Authorize]` | COMPLETE | Integrated (`HabitDashboardScreen`) |
| `/api/studysessions` | GET | Sessions | `[Authorize]` | COMPLETE | Integrated (`TimerScreen`, `DashboardScreen`) |
| `/api/studysessions/active` | GET | Timer | `[Authorize]` | COMPLETE | Integrated (`TimerScreen`) |
| `/api/studysessions/start` | POST | Timer | `[Authorize]` | COMPLETE | Integrated (`TimerScreen`) |
| `/api/studysessions/{id}/pause` | POST | Timer | `[Authorize]` | COMPLETE | Integrated (`TimerScreen`) |
| `/api/studysessions/{id}/resume` | POST | Timer | `[Authorize]` | COMPLETE | Integrated (`TimerScreen`) |
| `/api/studysessions/{id}/end` | POST | Timer | `[Authorize]` | COMPLETE | Integrated (`TimerScreen`) |
| `/api/subjects` | GET | Subjects | `[Authorize]` | COMPLETE | Integrated (`SubjectsScreen`, `TimerScreen`) |
| `/api/subjects` | POST | Subjects | `[Authorize]` | COMPLETE | Integrated (`SubjectsScreen`) |
| `/api/subjects/{id}` | GET | Subjects | `[Authorize]` | COMPLETE | Unused in UI |
| `/api/subjects/{id}` | PUT | Subjects | `[Authorize]` | COMPLETE | Integrated (`SubjectsScreen`) |
| `/api/subjects/{id}` | DELETE | Subjects | `[Authorize]` | COMPLETE | Integrated (`SubjectsScreen`) |
| `/api/tasks` | GET | Tasks | `[Authorize]` | COMPLETE | Integrated (`TaskDashboardScreen`) |
| `/api/tasks` | POST | Tasks | `[Authorize]` | COMPLETE | Integrated (`TaskDashboardScreen`) |
| `/api/tasks/{id}` | GET | Tasks | `[Authorize]` | COMPLETE | Unused in UI |
| `/api/tasks/{id}/toggle` | PATCH | Tasks | `[Authorize]` | COMPLETE | Integrated (`TaskDashboardScreen`) |
| `/api/tasks/{id}` | PUT | Tasks | `[Authorize]` | PARTIAL (no XP award) | Integrated (`TaskDashboardScreen`) |
| `/api/tasks/{id}` | DELETE | Tasks | `[Authorize]` | COMPLETE | Integrated (`TaskDashboardScreen`) |

*(Note: `PUT /api/auth/profile` & `/api/auth/me` and `DELETE /api/auth/account` & `/api/auth/me` are dual-route aliases on the same action.)*

---

## 3. Database Schema & Migrations (`AppDbContext`)

- **11 Entities:** `User`, `DailyTask`, `Habit`, `HabitCompletion`, `StudySession`, `RoomParticipant`, `XpTransaction`, `UserAchievement`, `Subject`, `DailyGoal`, `PasswordResetOtp`.
- **12 EF Core Migrations:** `AddHabits` (`20260909`) through `AddPasswordResetOtps` (`20261031041007`).
- **Strengths:**
  - `StudySession.ActiveUserId` unique index enforces single active session per user at DB level.
  - `XpTransaction` unique index `(UserId, SourceType, SourceId)` prevents duplicate XP awards.
  - `HabitCompletion` unique index `(HabitId, Date)` and `DailyGoal` unique index `(UserId, Date)` prevent duplicate daily entries.
  - `Subject` unique index `(UserId, Name)` and `SetNull` FK on `DailyTask.SubjectId` and `StudySession.SubjectId`.

---

## 4. Backend & Database Defects / Missing Items

1. **Missing Validators:** `EndStudySessionCommand`, `SendPasswordResetOtpCommand`, `ResetPasswordWithOtpCommand`, and `GetDashboardSummaryQuery` (no `TimeZoneOffsetMinutes` range validation) lack FluentValidation validators.
2. **Task Completion XP Bypass (`MOT.Application/Tasks/Commands/UpdateTaskCommand.cs:48-51`):** `PUT /api/tasks/{id}` updates `IsCompleted` directly without calling `IGamificationService` or `IAchievementService` (unlike `ToggleTaskCommandHandler`).
3. **Stale `User.CurrentStreak` Field:** Returned in `UserProfileDto`, never updated; `GetDashboardSummaryQueryHandler` computes streaks dynamically from `HabitCompletions` using `DateTime.UtcNow.Date` (L157) instead of timezone-adjusted `targetDate`.
4. **Unexposed `DailyTask.SubjectId`:** Column and FK exist in `AppDbContext`, but `CreateTaskCommand`, `UpdateTaskCommand`, and `DailyTaskDto` omit `SubjectId`.
5. **Missing Endpoints & Tables:** Refresh tokens, `/health` endpoint, StudySession cancel/discard, StudyMode persistence, Friends, Study Groups CRUD, Leaderboards, Exams/Syllabus, Calendar Planner, Camera/Presence metadata, Notifications, and SignalR hubs.
6. **Pagination Missing:** `GET /api/studysessions`, `GET /api/tasks`, `GET /api/habits` return unbounded lists.

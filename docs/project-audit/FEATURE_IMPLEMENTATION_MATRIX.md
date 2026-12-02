# Feature Implementation Matrix

**Audit Date:** December 2, 2026 (Updated through Phase 5)  
**Allowed Statuses:** `COMPLETE` | `PARTIALLY COMPLETE` | `UI ONLY` | `BACKEND ONLY` | `NOT IMPLEMENTED` | `BROKEN` | `NEEDS VERIFICATION`

> **Phase 6 Update:** User Discovery, Friendships & Blocking, Public/Private Study Groups, Invitations, Join Requests, Member Roles/Ownership Transfer, SignalR Multi-Device Presence, Group Activity, Group Study Rooms, and Group Leaderboards are now **COMPLETE** across Mobile, Web, Backend, and Database (see [`PHASE_6_SOCIAL_GROUPS_REPORT.md`](file:///d:/Project/MOT/docs/project-audit/PHASE_6_SOCIAL_GROUPS_REPORT.md)). Live multi-account integration against MySQL, physical camera/mic (4A), and 2-client WebRTC live audio/video (4B) remain `NEEDS VERIFICATION`.

---

## Module 1 — Authentication

| Module | Feature | Mobile | Web | Backend | Database | Overall Status |
|---|---|---|---|---|---|---|
| Auth | Registration (`POST /api/auth/register`) | COMPLETE | PARTIALLY COMPLETE | COMPLETE | COMPLETE | PARTIALLY COMPLETE |
| Auth | Login (`POST /api/auth/login`) | COMPLETE | PARTIALLY COMPLETE | COMPLETE | COMPLETE | PARTIALLY COMPLETE |
| Auth | Logout (client token clear) | COMPLETE | COMPLETE | NOT IMPLEMENTED | NOT IMPLEMENTED | PARTIALLY COMPLETE |
| Auth | Forgot password (Email OTP `POST /api/auth/forgot-password`) | COMPLETE | PARTIALLY COMPLETE | COMPLETE | COMPLETE | PARTIALLY COMPLETE |
| Auth | Reset password (`POST /api/auth/reset-password-otp`) | COMPLETE | PARTIALLY COMPLETE | COMPLETE | COMPLETE | PARTIALLY COMPLETE |
| Auth | Email verification (on registration) | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |
| Auth | JWT authentication | COMPLETE | COMPLETE | COMPLETE | COMPLETE | COMPLETE |
| Auth | Refresh token & rotation | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |
| Auth | Token expiration / 401 auto-refresh | NOT IMPLEMENTED | NOT IMPLEMENTED | PARTIALLY COMPLETE | NOT IMPLEMENTED | PARTIALLY COMPLETE |
| Auth | Profile management (`GET/PUT /api/auth/profile`) | COMPLETE | PARTIALLY COMPLETE | COMPLETE | COMPLETE | PARTIALLY COMPLETE |
| Auth | Password change (`POST /api/auth/change-password`) | COMPLETE | PARTIALLY COMPLETE | COMPLETE | COMPLETE | PARTIALLY COMPLETE |
| Auth | Account deletion (`DELETE /api/auth/account`) | COMPLETE | PARTIALLY COMPLETE | COMPLETE | COMPLETE | PARTIALLY COMPLETE |
| Auth | Session management (multi-device/revoke) | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |
| Auth | Social login (Google/Apple) | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |

*(Web auth screens share Flutter UI and work functionally, marked `PARTIALLY COMPLETE` where `SharedPreferences` token storage and lack of responsive web layout/testing apply.)*

---

## Module 2 — User Profile and Onboarding

| Module | Feature | Mobile | Web | Backend | Database | Overall Status |
|---|---|---|---|---|---|---|
| Profile | User profile (`DisplayName`, `Email`, `XP`, `Level`) | COMPLETE | PARTIALLY COMPLETE | COMPLETE | COMPLETE | PARTIALLY COMPLETE |
| Profile | Profile picture | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |
| Profile | Display name edit | COMPLETE | COMPLETE | COMPLETE | COMPLETE | COMPLETE |
| Profile | Country and timezone | NOT IMPLEMENTED | NOT IMPLEMENTED | PARTIALLY COMPLETE | NOT IMPLEMENTED | PARTIALLY COMPLETE |
| Profile | Study category / Exam selection | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |
| Profile | Subject selection during onboarding | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |
| Profile | Daily study target (via `DailyGoalsScreen`) | COMPLETE | PARTIALLY COMPLETE | COMPLETE | COMPLETE | PARTIALLY COMPLETE |
| Profile | Preferred study schedule | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |
| Profile | Notification preferences | UI ONLY | UI ONLY | NOT IMPLEMENTED | NOT IMPLEMENTED | UI ONLY |
| Profile | Camera permission preferences | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |
| Onboarding | 3-page intro (`OnboardingScreen`) | PARTIALLY COMPLETE | PARTIALLY COMPLETE | NOT IMPLEMENTED | NOT IMPLEMENTED | PARTIALLY COMPLETE |

---

## Module 3 — Subject Management

| Module | Feature | Mobile | Web | Backend | Database | Overall Status |
|---|---|---|---|---|---|---|
| Subjects | Create subject (`POST /api/subjects`) | COMPLETE | PARTIALLY COMPLETE | COMPLETE | COMPLETE | PARTIALLY COMPLETE |
| Subjects | Update subject (`PUT /api/subjects/{id}`) | COMPLETE | PARTIALLY COMPLETE | COMPLETE | COMPLETE | PARTIALLY COMPLETE |
| Subjects | Delete subject (`DELETE /api/subjects/{id}`) | COMPLETE | PARTIALLY COMPLETE | COMPLETE | COMPLETE | PARTIALLY COMPLETE |
| Subjects | Subject icon | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |
| Subjects | Subject color (`ColorHex`) | COMPLETE | COMPLETE | COMPLETE | COMPLETE | COMPLETE |
| Subjects | Subject priority | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |
| Subjects | Subject target hours & completed hours | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |
| Subjects | Subject-wise study history | PARTIALLY COMPLETE | PARTIALLY COMPLETE | PARTIALLY COMPLETE | COMPLETE | PARTIALLY COMPLETE |
| Subjects | Custom subjects (user-scoped CRUD) | COMPLETE | COMPLETE | COMPLETE | COMPLETE | COMPLETE |
| Subjects | Subject activation/deactivation | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |

---

## Module 4 — Study Timer

| Module | Feature | Mobile | Web | Backend | Database | Overall Status |
|---|---|---|---|---|---|---|
| Timer | Start study session (`POST /api/studysessions/start`) | COMPLETE | PARTIALLY COMPLETE | COMPLETE | COMPLETE | PARTIALLY COMPLETE |
| Timer | Pause session (`POST /api/studysessions/{id}/pause`) | COMPLETE | PARTIALLY COMPLETE | COMPLETE | COMPLETE | PARTIALLY COMPLETE |
| Timer | Resume session (`POST /api/studysessions/{id}/resume`) | COMPLETE | PARTIALLY COMPLETE | COMPLETE | COMPLETE | PARTIALLY COMPLETE |
| Timer | End session (`POST /api/studysessions/{id}/end`) | COMPLETE | PARTIALLY COMPLETE | COMPLETE | COMPLETE | PARTIALLY COMPLETE |
| Timer | Cancel / discard session | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |
| Timer | Stopwatch accuracy (server `AccumulatedSeconds` + local tick) | COMPLETE | PARTIALLY COMPLETE | COMPLETE | COMPLETE | PARTIALLY COMPLETE |
| Timer | Subject selection (`SubjectId` picker) | COMPLETE | COMPLETE | COMPLETE | COMPLETE | COMPLETE |
| Timer | Session persistence (server-side) | COMPLETE | COMPLETE | COMPLETE | COMPLETE | COMPLETE |
| Timer | Background timer / app minimization (`WidgetsBindingObserver`) | PARTIALLY COMPLETE | PARTIALLY COMPLETE | COMPLETE | COMPLETE | PARTIALLY COMPLETE |
| Timer | Screen lock / OS background service | NOT IMPLEMENTED | NOT IMPLEMENTED | N/A | N/A | NOT IMPLEMENTED |
| Timer | Network interruption / offline queue | NOT IMPLEMENTED | NOT IMPLEMENTED | N/A | N/A | NOT IMPLEMENTED |
| Timer | Duplicate session prevention (`ActiveUserId` unique index) | COMPLETE | COMPLETE | COMPLETE | COMPLETE | COMPLETE |
| Timer | Session recovery after app restart (`GET /api/studysessions/active`) | COMPLETE | COMPLETE | COMPLETE | COMPLETE | COMPLETE |
| Timer | Timezone handling | PARTIALLY COMPLETE | PARTIALLY COMPLETE | PARTIALLY COMPLETE | COMPLETE | PARTIALLY COMPLETE |

---

## Module 5 — Study Session Management

| Module | Feature | Mobile | Web | Backend | Database | Overall Status |
|---|---|---|---|---|---|---|
| Sessions | Session creation, status, start/end/paused duration | COMPLETE | PARTIALLY COMPLETE | COMPLETE | COMPLETE | PARTIALLY COMPLETE |
| Sessions | Study mode persistence on session | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |
| Sessions | Subject association (`SubjectId`) | COMPLETE | COMPLETE | COMPLETE | COMPLETE | COMPLETE |
| Sessions | Session history (`GET /api/studysessions`) | COMPLETE | PARTIALLY COMPLETE | COMPLETE | COMPLETE | PARTIALLY COMPLETE |
| Sessions | Daily & weekly totals | COMPLETE | PARTIALLY COMPLETE | COMPLETE | COMPLETE | PARTIALLY COMPLETE |
| Sessions | Offline support & sync | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |

---

## Module 6 — Study Modes

| Module | Feature | Mobile | Web | Backend | Database | Overall Status |
|---|---|---|---|---|---|---|
| Modes | Normal (Stopwatch) mode | COMPLETE | COMPLETE | COMPLETE | COMPLETE | COMPLETE |
| Modes | Pomodoro mode (25m local countdown; not persisted/auto-ended) | PARTIALLY COMPLETE | PARTIALLY COMPLETE | NOT IMPLEMENTED | NOT IMPLEMENTED | PARTIALLY COMPLETE |
| Modes | Deep Focus mode | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |
| Modes | Exam mode | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |
| Modes | Group Study mode (`VirtualClassroomScreen`) | PARTIALLY COMPLETE | PARTIALLY COMPLETE | PARTIALLY COMPLETE | PARTIALLY COMPLETE | PARTIALLY COMPLETE |
| Modes | Camera Study mode | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |

---

## Module 7 — Dashboard

| Module | Feature | Mobile | Web | Backend | Database | Overall Status |
|---|---|---|---|---|---|---|
| Dashboard | Today's study time & daily target & progress % | COMPLETE | PARTIALLY COMPLETE | COMPLETE | COMPLETE | PARTIALLY COMPLETE |
| Dashboard | Current streak (habit-based) | PARTIALLY COMPLETE | PARTIALLY COMPLETE | PARTIALLY COMPLETE | COMPLETE | PARTIALLY COMPLETE |
| Dashboard | Subject-wise progress | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |
| Dashboard | Recent sessions | COMPLETE | PARTIALLY COMPLETE | COMPLETE | COMPLETE | PARTIALLY COMPLETE |
| Dashboard | Upcoming tasks | COMPLETE | PARTIALLY COMPLETE | COMPLETE | COMPLETE | PARTIALLY COMPLETE |
| Dashboard | Upcoming exams | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |
| Dashboard | Friends studying | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |
| Dashboard | Current ranking | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |
| Dashboard | Quick-start functionality (Active session banner / Start tab) | COMPLETE | PARTIALLY COMPLETE | COMPLETE | COMPLETE | PARTIALLY COMPLETE |

---

## Module 8 — Planner and Tasks

| Module | Feature | Mobile | Web | Backend | Database | Overall Status |
|---|---|---|---|---|---|---|
| Planner | Daily planner (Tasks + Habits + Daily Goals) | PARTIALLY COMPLETE | PARTIALLY COMPLETE | PARTIALLY COMPLETE | PARTIALLY COMPLETE | PARTIALLY COMPLETE |
| Planner | Weekly / Monthly planner & Calendar view | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |
| Planner | Task creation, editing, deletion, completion | COMPLETE | PARTIALLY COMPLETE | PARTIALLY COMPLETE | COMPLETE | PARTIALLY COMPLETE |
| Planner | Task reminders & recurring tasks | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |
| Planner | Study goals (`DailyGoalsController`) | COMPLETE | PARTIALLY COMPLETE | COMPLETE | COMPLETE | PARTIALLY COMPLETE |
| Planner | Revision scheduling | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |

---

## Module 9 — Exams and Syllabus

| Module | Feature | Mobile | Web | Backend | Database | Overall Status |
|---|---|---|---|---|---|---|
| Exams | Exam creation, date, countdown | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |
| Exams | Exam subjects, chapters, topics, completion | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |
| Exams | Revision status, history, remaining syllabus, targets | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |

---

## Module 10 — Friends and Social Features

| Module | Feature | Mobile | Web | Backend | Database | Overall Status |
|---|---|---|---|---|---|---|
| Social | User search, friend requests, accept/reject, remove | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |
| Social | Block users, report users, privacy settings | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |
| Social | Friends' study status & statistics | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |

---

## Module 11 — Study Groups and Live Rooms

| Module | Feature | Mobile | Web | Backend | Database | Overall Status |
|---|---|---|---|---|---|---|
| Groups | Create/list study groups, public/private, invites, goals | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |
| Groups | Join/leave/ping room (`ClassroomsController`) | PARTIALLY COMPLETE | PARTIALLY COMPLETE | PARTIALLY COMPLETE | PARTIALLY COMPLETE | PARTIALLY COMPLETE |
| Groups | Live member status (50-seat grid via 10s polling) | PARTIALLY COMPLETE | PARTIALLY COMPLETE | PARTIALLY COMPLETE | PARTIALLY COMPLETE | PARTIALLY COMPLETE |
| Groups | Real-time updates & SignalR & reconnection | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |

---

## Module 12 — Leaderboards and Gamification

| Module | Feature | Mobile | Web | Backend | Database | Overall Status |
|---|---|---|---|---|---|---|
| Gamification | Daily/Weekly/Monthly/Friends/Group Leaderboards | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |
| Gamification | XP & Levels (`XpTransaction` ledger, `LevelCalculator`) | COMPLETE | PARTIALLY COMPLETE | COMPLETE | COMPLETE | PARTIALLY COMPLETE |
| Gamification | Achievements & Badges (8 achievements) | BROKEN | BROKEN | COMPLETE | COMPLETE | PARTIALLY COMPLETE |
| Gamification | Study streaks & Goal streaks | PARTIALLY COMPLETE | PARTIALLY COMPLETE | PARTIALLY COMPLETE | PARTIALLY COMPLETE | PARTIALLY COMPLETE |
| Gamification | Challenges & Ranking calculations | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |

*(Achievements marked `BROKEN` on Mobile/Web due to `gamification_ui_and_provider_test.dart` failing on `ProfileScreen` navigation hit-test in `800x600` viewport; backend & `AchievementsScreen` itself work.)*

---

## Module 13 — Analytics

| Module | Feature | Mobile | Web | Backend | Database | Overall Status |
|---|---|---|---|---|---|---|
| Analytics | Daily / Weekly / Summary statistics | BACKEND ONLY | BACKEND ONLY | COMPLETE | COMPLETE | BACKEND ONLY |
| Analytics | Monthly statistics, longest session, break stats | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |
| Analytics | Subject distribution & calendar heatmap | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |
| Analytics | Study consistency & goal completion | BACKEND ONLY | BACKEND ONLY | PARTIALLY COMPLETE | COMPLETE | BACKEND ONLY |

*(Note: `frontend/lib/features/analytics/` has `AnalyticsRepository` & models, but zero Riverpod providers and zero UI screens.)*

---

## Critical Module — Camera and Video Functionality

| Module | Feature | Mobile | Web | Backend | Database | Overall Status |
|---|---|---|---|---|---|---|
| Camera | Camera permissions, preview, ON/OFF, switch, lifecycle | NOT IMPLEMENTED | NOT IMPLEMENTED | N/A | N/A | NOT IMPLEMENTED |
| Camera | Camera state persistence & session sync | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |
| Video | Live video stream (only external `meet.jit.si` link + `IsVideoOn` bool) | PARTIALLY COMPLETE | PARTIALLY COMPLETE | PARTIALLY COMPLETE | PARTIALLY COMPLETE | PARTIALLY COMPLETE |
| Camera | Face/presence detection & verified focus duration | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |
| Camera | Privacy controls, consent & metadata storage | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED | NOT IMPLEMENTED |

# Mobile vs Web Feature Parity Report

**Audit Date:** December 2, 2026  
**Architecture Note:** Both Mobile (Android/iOS) and Web share a single Flutter codebase (`d:\Project\MOT\frontend`). While this guarantees business logic and API parity at the Dart level, **Web lacks responsive layouts, PWA metadata, and browser-specific testing**, and **Mobile lacks platform manifest permissions (`INTERNET`, `CAMERA`)**.

---

## 1. Feature Parity Comparison Matrix

| Feature | Mobile Status | Web Status | Backend Status | Database Status | API Integration | Missing Functionality | Required Action |
|---|---|---|---|---|---|---|---|
| **Authentication (Login/Register/OTP)** | Complete | Partial (no secure storage) | Complete | Complete | Complete | Token stored in `SharedPreferences` (plaintext `localStorage` on web); no refresh tokens | Add `flutter_secure_storage` on mobile, HttpOnly cookie or memory+refresh on web, and 401 interceptor |
| **Onboarding** | Partial | Partial | None | None | None | Only shown after registration; `SplashScreen` never checks `has_seen_onboarding`; no exam/subject setup | Persist onboarding preferences to backend user profile |
| **Profile & Settings** | Complete (except coming-soon tiles) | Partial | Complete | Complete | Complete | Notifications & Theme tiles are placeholders; `Achievements` button off-screen in `800x600` | Fix `ProfileScreen` scroll/viewport layout; implement notification/theme settings |
| **Subjects CRUD** | Complete | Partial (mobile UI) | Complete | Complete | Complete | No icon, priority, target hours, or active/inactive toggle | Extend `Subject` entity + UI for target hours & activation |
| **Study Timer (Stopwatch)** | Complete (online) | Partial (online) | Complete | Complete | Complete | No offline queue; no cancel/discard; no screen-lock/background service | Add local persistence (Drift/SQLite) + sync queue + cancel endpoint |
| **Pomodoro Mode** | Partial (local 25m) | Partial (local 25m) | Not Implemented | Not Implemented | None | Mode not sent to `/studysessions/start`; auto-stop doesn't call `/end`; resets on reload | Persist `StudyMode` on `StudySession` and auto-end or notify on completion |
| **Dashboard** | Complete | Partial (mobile UI) | Complete | Complete | Complete | Header hardcodes `'Scholar'`; no subject progress, exams, friends, or ranking | Bind display name; add responsive multi-column grid on Web/Tablet |
| **Tasks & Habits & Daily Goals** | Complete | Complete (responsive) | Complete | Complete | Complete | Priority/due-date/recurrence, filtering, and Planner calendar views implemented in Phase 5 | — |
| **Analytics** | Complete | Complete | Complete | Complete | Complete | `AnalyticsScreen` + `7D/14D/30D` charts implemented in Phase 3 | — |
| **Virtual Classrooms** | Automated Tests Passed (2-client live test pending) | Automated Tests Passed (2-client live test pending) | Complete | Complete | Complete | SignalR + WebRTC implemented in Phase 4B; 2-client live audio/video test pending | Run 2-client live test |
| **Gamification (XP/Achievements)** | Complete | Complete | Complete | Complete | Complete | Leaderboards/challenges deferred to Social phase | Add Leaderboards |
| **Exams & Syllabus & Revisions** | Complete | Complete | Complete | Complete | Complete | Implemented in Phase 5 (`PlannerScreen`, `ExamsScreen`, `SyllabusScreen`, `RevisionsScreen`, offline sync) | — |
| **Friends & Study Groups & Social** | Complete | Complete (responsive) | Complete | Complete | Complete | Implemented in Phase 6A–6E (`SocialHubScreen`, `FriendsHubScreen`, `DiscoverStudyGroupsScreen`, `GroupDetailsScreen`, `GroupLeaderboardScreen`, SignalR presence) | Run multi-account live E2E |
| **Friends & Social** | Not Implemented | Not Implemented | Not Implemented | Not Implemented | None | Entire module missing | Build full stack (DB -> API -> Flutter UI) |
| **In-App Camera & Presence** | Not Implemented | Not Implemented | Not Implemented | Not Implemented | None | Entire module missing | Implement `camera` (Mobile) + `getUserMedia` (Web) + local presence |

---

## 2. Platform-Specific Gaps & Inconsistencies

### 2.1 Web-Specific Deficiencies (`frontend/web/`)
1. **Zero Responsive Design:** Codebase search across `frontend/lib/` found **0** occurrences of `LayoutBuilder`, `NavigationRail`, `kIsWeb`, or responsive breakpoints. All 4 `MediaQuery` calls only read `viewInsets.bottom` for mobile keyboards.
   - `HomeScreen` forces a mobile `BottomNavigationBar` on 1920px desktop screens.
   - `VirtualClassroomScreen` hardcodes `crossAxisCount: 5` in `GridView.builder`, stretching 50 seats awkwardly on wide monitors.
2. **Default Template `web/manifest.json`:** Still contains `"name": "frontend"`, `"short_name": "frontend"`, `"description": "A new Flutter project."`, `"background_color": "#0175C2"`.
3. **Web Browser Compatibility Untested:** `frontend.yml` only builds Android APKs; `flutter build web` and browser tests (Chrome/Edge/Safari/Mobile Web) are not in CI.
4. **No `dart:io` / `dart:html` Blockers:** Positively, 0 files import `dart:io` or `dart:html` directly, meaning the codebase compiles cleanly for Web.

### 2.2 Mobile-Specific Deficiencies (`frontend/android/` & `frontend/ios/`)
1. **Missing `INTERNET` Permission on Android:** `frontend/android/app/src/main/AndroidManifest.xml` declares **no** `<uses-permission android:name="android.permission.INTERNET" />`. Release Android builds will fail all API calls unless injected by a plugin/manifest merge.
2. **Missing Camera/Mic Permissions:** Neither `AndroidManifest.xml` (`CAMERA`, `RECORD_AUDIO`, `POST_NOTIFICATIONS`) nor `ios/Runner/Info.plist` (`NSCameraUsageDescription`, `NSMicrophoneUsageDescription`) has required privacy keys.
3. **Unused Packages:** `go_router` and `google_fonts` are in `pubspec.yaml` but unused anywhere in `lib/`.
4. **Inconsistent `NetworkClient` Instantiation:** 7 repositories/screens instantiate `NetworkClient()` directly instead of reading `networkClientProvider`, bypassing shared Dio lifecycle/interception.

# Project Completion Estimate & Timeline

**Audit Date:** December 2, 2026

---

## 1. Estimation Assumptions

Because team size and velocity are not specified in the repository, estimates are provided under two explicit staffing scenarios (1 developer day = 6 productive engineering hours; 5-day workweek; includes backend, DB, mobile, web, and automated testing):
- **Solo Full-Stack Developer (1x):** 1 experienced full-stack engineer working sequentially (~30 productive hours/week).
- **Small Team (2.5x):** 1 Backend/.NET engineer + 1 Flutter (Mobile/Web) engineer + shared QA/DevOps (~2.2–2.5x effective parallel throughput after coordination overhead).

---

## 2. Milestone-by-Milestone Estimates

| Milestone | Scope Included | Remaining Effort (Dev Days) | Calendar Weeks (1x Solo) | Calendar Weeks (2.5x Team) |
|---|---|---|---|---|
| **1. Mobile MVP (Stabilized)** | Phase 1 (fix failing test, `INTERNET` permission, security/CORS/rate-limit, `UpdateTask` XP) + Phase 2 core (offline timer + refresh tokens) | **12–16 days** | **2.5 – 3.5 weeks** | **1.5 – 2 weeks** |
| **2. Web MVP** | Phase 1 + Phase 2 responsive Web shell (`NavigationRail`, desktop/tablet grids, `manifest.json`, browser E2E) | **14–20 days** *(cumulative with #1)* | **3 – 4 weeks** | **1.5 – 2 weeks** |
| **3. Camera & Presence Functionality** | Phase 3 (Mobile `camera` + ML Kit, Web `getUserMedia` + MediaPipe, consent/privacy UI, `StudySession` metadata) | **10–15 days** *(incremental)* | **+2 – 3 weeks** | **+1 – 1.5 weeks** |
| **4. Planner, Exams & Analytics** | Phase 4 (Analytics UI + heatmap, Calendar planner, recurring tasks/reminders, Exams & Syllabus) | **14–18 days** *(incremental)* | **+3 – 3.5 weeks** | **+1.5 – 2 weeks** |
| **5. Study Groups & Real-Time** | Phase 5 (Friends, Study Groups CRUD, SignalR `ClassroomHub` + Redis, Leaderboards, optional LiveKit video) | **18–24 days** *(incremental)* | **+3.5 – 5 weeks** | **+2 – 2.5 weeks** |
| **6. Complete YPT-Inspired Feature Set** | Milestones 1 through 5 combined | **56–77 days** *(total)* | **11.5 – 15.5 weeks** | **5 – 7 weeks** |
| **7. Production-Ready Release** | Milestone 6 + Phase 6 (AI assistant/scanners, email verification, load testing, store compliance, observability) | **71–99 days** *(total)* | **14.5 – 20 weeks** | **6.5 – 9 weeks** |

---

## 3. Critical Path & Risk Buffers

1. **Camera & WebRTC Cross-Device Testing:** iOS/Android physical device testing and Safari/iOS Web `getUserMedia` quirks typically add 20–30% QA buffer.
2. **Real-Time Infrastructure:** Introducing Redis + SignalR requires updating deployment infrastructure (Render/Docker Compose) beyond a single stateless container.
3. **Database Migrations:** Switching `Database.Migrate()` out of app startup requires a CI/CD migration step before production traffic shifts.

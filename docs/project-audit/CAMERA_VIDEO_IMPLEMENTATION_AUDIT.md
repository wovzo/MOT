# Camera and Video Implementation Audit

**Audit Date:** December 2, 2026  
**Scope:** Mobile (`frontend/android`, `frontend/ios`, `frontend/lib`), Web (`frontend/web`, `frontend/lib`), Backend (`MOT.Api`, `MOT.Application`, `MOT.Domain`), and Database (`AppDbContext`).

---

## 1. Executive Verdict

**In-App Camera & Video Status: `NOT IMPLEMENTED` (0% In-App Camera / Presence)**  
**External Video Call Link Status: `PARTIALLY COMPLETE` (External Jitsi Meet URL Launch Only)**

There is **no** in-app camera capture, preview, permission handling, ON/OFF toggle during study sessions, WebRTC streaming, or face/presence detection anywhere in the codebase.

---

## 2. Detailed Audit Against Requirements

### 2.1 Mobile Camera Audit (Flutter)
- **Packages:** `camera`, `permission_handler`, `flutter_webrtc`, `google_mlkit_face_detection` — **none installed** in `pubspec.yaml`.
- **Android (`AndroidManifest.xml`):** No `android.permission.CAMERA` or `android.permission.RECORD_AUDIO`.
- **iOS (`Info.plist`):** No `NSCameraUsageDescription` or `NSMicrophoneUsageDescription`.
- **Lifecycle / Disposal:** No `CameraController` or camera lifecycle observer exists. (`TimerScreen` uses `WidgetsBindingObserver` only for timer resync.)

### 2.2 Web Camera Audit (Flutter Web)
- **`getUserMedia` / `navigator.mediaDevices`:** **0 matches** across `frontend/lib/` and `frontend/web/`.
- **WebRTC Signaling / Peer Connections:** **0 matches** across frontend and backend.
- **HTTPS / Tab Visibility / Device Disconnect Handling:** Not implemented.

### 2.3 Video Controls & Study Classroom (`VirtualClassroomScreen`)
- **`RoomParticipant.isVideoOn` (`MOT.Domain/Entities/RoomParticipant.cs:12`):** Exists as a boolean flag in the database and `JoinRequest` (`POST /api/classrooms/{roomName}/join`).
- **Actual Behavior (`frontend/lib/features/classroom/presentation/screens/virtual_classroom_screen.dart`):**
  - `_joinVideoCall()` calls `joinRoom(widget.roomName, true)` and launches `https://meet.jit.si/MOTClassroom_${widget.roomName}` in an external browser/app via `url_launcher` (`LaunchMode.externalApplication`).
  - There is **no** embedded video widget, no verification that the user's camera is actually on in Jitsi, and no way to toggle camera ON/OFF inside `TimerScreen` or `VirtualClassroomScreen` without leaving the app.

### 2.4 Camera Study & Presence Detection Features
- Face detection: **NOT IMPLEMENTED**
- Presence / absence detection: **NOT IMPLEMENTED**
- Presence duration / verified study duration: **NOT IMPLEMENTED**
- Camera-derived session metadata: **NOT IMPLEMENTED** (`StudySession` has no `CameraEnabled`, `PresenceSeconds`, or `VerifiedFocusSeconds` columns)

### 2.5 Privacy & Security Controls
- Explicit camera consent modal / explanation: **NOT IMPLEMENTED**
- Camera ON/OFF visual indicator during study: **NOT IMPLEMENTED**
- Local-only processing guarantee / metadata-only policy: **NOT IMPLEMENTED**

---

## 3. Gap Summary Table

| Requirement | Mobile | Web | Backend | Gap |
|---|---|---|---|---|
| Camera Permission Request & Denial Handling | Missing | Missing | N/A | Add `permission_handler` (Mobile) & `getUserMedia` error handling (Web) |
| Camera Preview + ON/OFF Toggle in `TimerScreen` | Missing | Missing | N/A | Add embedded preview widget, default OFF, toggleable mid-session |
| Front/Rear Camera Switching & Lifecycle Disposal | Missing | Missing | N/A | Dispose `CameraController` / `MediaStream` tracks on pause/end/dispose |
| Local Presence Detection & Verified Duration | Missing | Missing | Missing | Add on-device face/presence check (ML Kit on Mobile, MediaPipe/TF.js on Web) |
| Session Camera Metadata Persistence | Missing | Missing | Missing | Add `CameraUsed`, `PresenceSeconds` to `StudySession` & `EndStudySessionCommand` |
| In-App Live Room Video (Optional) | External Jitsi | External Jitsi | `IsVideoOn` bool | Replace external Jitsi link with WebRTC/LiveKit SDK if in-app live video is required |

---

## 4. Recommended Implementation Approach

1. **Phase A — Local Camera Study Mode (Privacy-First, No Video Upload):**
   - **Mobile:** Add `camera` + `permission_handler` + `google_mlkit_face_detection` (Android/iOS). Default camera OFF when starting `TimerScreen`; user taps **Camera ON** -> consent prompt -> OS permission -> local preview + periodic on-device presence check (e.g., every 5–10s, **no frames stored or uploaded**).
   - **Web:** Create a conditional/platform-agnostic camera service (`dart:js_interop` / `package:web` or `camera_web`) calling `navigator.mediaDevices.getUserMedia({ video: { facingMode: 'user' } })` with proper `track.stop()` on OFF/unmount.
   - **Backend/DB:** Add `IsCameraAssisted` (`bool`), `PresenceSeconds` (`int`), and `CameraConsentAt` (`DateTime?`) to `StudySession` and `EndStudySessionCommand`.
2. **Phase B — Live Video Study Rooms (If Required Beyond Local Camera):**
   - Replace external `meet.jit.si` launch with an embedded **LiveKit** or **Agora/WebRTC** room token endpoint (`POST /api/classrooms/{roomName}/rtc-token`) + SignalR presence hub, keeping video opt-in per participant.

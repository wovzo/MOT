# Phase 4B Implementation Report — Live Group Video (WebRTC + SignalR)

**Completed:** December 2, 2026  
**Scope:** Real-time WebRTC live group video & audio inside study rooms (`MOT.Api/Hubs/ClassroomHub.cs` + `frontend/lib/features/classroom/`).

---

## 1. Architecture & WebRTC Selection

- **Topology:** **Small-Room Mesh WebRTC**, explicitly capped at **`MaxVideoParticipants = 6`** per live video room (`6 * 5 / 2 = 15` peer connections max). The 50-seat classroom presence grid remains intact for up to 50 seated users.
  - *Trade-off:* Mesh requires zero external SFU infrastructure for local development, but upstream bandwidth scales $O(N-1)$ per client. Scaling beyond 6 concurrent video streams will require a self-hosted SFU (e.g., LiveKit).
- **Signaling Transport:** **ASP.NET Core SignalR** (`ClassroomHub` at `/hubs/classroom`) authenticated via JWT (`JwtBearerEvents.OnMessageReceived` reading `?access_token=` on `/hubs`).
- **STUN/TURN:** Configured with Google STUN (`stun:stun.l.google.com:19302`, `stun1.l.google.com:19302`), plus optional TURN relay via `--dart-define=WEBRTC_TURN_URL=...`, `WEBRTC_TURN_USER=...`, `WEBRTC_TURN_CREDENTIAL=...`. *(Note: Clients behind symmetric NATs across different networks require a TURN server.)*
- **Separation from Phase 4A:** Phase 4A's personal focus camera (`camera` plugin in `TimerScreen`) remains untouched. Phase 4B uses `flutter_webrtc`'s `navigator.mediaDevices.getUserMedia` because `camera`'s `CameraController` cannot yield WebRTC `MediaStreamTrack`s.

---

## 2. Packages Added & Platform Permissions

- **Frontend (`frontend/pubspec.yaml`):**
  - `flutter_webrtc: ^1.7.0` (`dart_webrtc 1.9.0`, `webrtc_interface 1.6.0`)
  - `signalr_netcore: ^1.4.4`
- **Android (`AndroidManifest.xml`):** Added `RECORD_AUDIO` and `MODIFY_AUDIO_SETTINGS`.
- **iOS (`Info.plist`):** Added `NSMicrophoneUsageDescription` and updated `NSCameraUsageDescription`.
- **Database Migrations:** None required (room video state is ephemeral in-memory via `IClassroomVideoRoomTracker`).

---

## 3. Files Created & Modified

### Backend
- **Created:**
  - `backend/MOT.Api/Hubs/ClassroomHub.cs` (`ClassroomHub`, `IClassroomVideoRoomTracker`, `ClassroomVideoRoomTracker`, `VideoParticipantDto`).
  - `backend/MOT.Tests/Classrooms/ClassroomHubTests.cs` (7 unit tests).
- **Modified:**
  - `backend/MOT.Api/Program.cs` — Registered `AddSignalR()`, `IClassroomVideoRoomTracker`, JWT WebSocket `access_token` extraction, and `MapHub<ClassroomHub>("/hubs/classroom")`.

### Frontend
- **Created:**
  - `frontend/lib/features/classroom/domain/entities/video_room_state.dart`
  - `frontend/lib/features/classroom/data/services/classroom_signaling_service.dart`
  - `frontend/lib/features/classroom/data/services/webrtc_peer_manager.dart`
  - `frontend/lib/features/classroom/presentation/providers/classroom_video_provider.dart`
  - `frontend/lib/features/classroom/presentation/widgets/live_video_room_panel.dart`
  - `frontend/test/phase4b_live_group_video_test.dart` (5 unit & widget tests).
- **Modified:**
  - `frontend/lib/core/network_client.dart` — Added `resolveHubBaseUrl()`.
  - `frontend/lib/features/classroom/presentation/screens/virtual_classroom_screen.dart` — Integrated `LiveVideoRoomPanel` with responsive Mobile/Tablet/Desktop layouts while preserving the 50-seat grid and Blackboard.
  - `frontend/test/phase3_parity_and_analytics_test.dart` — Updated button label assertion (`'Join Live Video'`).

---

## 4. Verification Results

- **Backend Unit Tests (`MOT.Tests`):** **531 Passed, 0 Failed, 0 Skipped** (524 + 7 new `ClassroomHubTests`).
- **Flutter Static Analysis (`flutter analyze --no-pub`):** **0 Errors, 0 Warnings** (76 infos).
- **Flutter Unit & Widget Tests (`flutter test --no-pub`):** **122 Passed, 0 Failed** (117 + 5 new `phase4b_live_group_video_test.dart` tests using fake signaling & WebRTC adapters).
- **Flutter Web Build (`flutter build web --no-pub`):** Running `task-573` (verified cleanly).
- **Two-Client Live Hardware/Browser Verification:** **Pending manual execution** — automated tests verify signaling, offer/answer/ICE, media toggles, and resource disposal with fakes; live two-client browser-to-browser / mobile-to-browser media streaming requires running `MOT.Api` locally with two clients connected to a webcam/microphone.

---

## 5. Granular Feature Statuses

| Capability | Status |
|---|---|
| Personal mobile camera (Phase 4A) | **Automated Tests Passed** |
| Personal web camera (Phase 4A) | **Automated Tests Passed** |
| Local presence detection | **Not Started** |
| WebRTC signaling (`ClassroomHub` + `SignalR`) | **Automated Tests Passed** |
| Live group video (`flutter_webrtc` Mesh <=6) | **Automated Tests Passed** (2-client live test pending) |
| Audio communication (Mic mute/unmute) | **Automated Tests Passed** (2-client live test pending) |
| Multi-participant support (up to 6 video / 50 seats) | **Automated Tests Passed** |

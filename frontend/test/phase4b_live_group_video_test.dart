import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:mind_on_track/features/classroom/data/services/classroom_signaling_service.dart';
import 'package:mind_on_track/features/classroom/data/services/webrtc_peer_manager.dart';
import 'package:mind_on_track/features/classroom/domain/entities/video_room_state.dart';
import 'package:mind_on_track/features/classroom/presentation/providers/classroom_video_provider.dart';
import 'package:mind_on_track/features/classroom/presentation/widgets/live_video_room_panel.dart';

class _FakeSignalingClient implements ClassroomSignalingClient {
  @override
  Function(SignalingParticipant participant)? onParticipantJoined;
  @override
  Function(String connectionId)? onParticipantLeft;
  @override
  Function(SignalingParticipant participant)? onParticipantMediaUpdated;
  @override
  Function(String senderConnectionId, String sdp, String type)? onReceiveOffer;
  @override
  Function(String senderConnectionId, String sdp, String type)? onReceiveAnswer;
  @override
  Function(String senderConnectionId, String candidate, String sdpMid,
      int sdpMLineIndex)? onReceiveIceCandidate;
  @override
  Function()? onReconnecting;
  @override
  Function()? onReconnected;
  @override
  Function(String? error)? onDisconnected;

  bool shouldFailConnect = false;
  List<SignalingParticipant> initialParticipants = [];
  bool connected = false;
  int leaveCount = 0;
  int disconnectCount = 0;
  final List<(String target, String sdp, String type)> sentOffers = [];
  final List<(String target, String sdp, String type)> sentAnswers = [];
  final List<(String target, String candidate)> sentCandidates = [];
  final List<(bool video, bool audio)> mediaUpdates = [];

  @override
  Future<void> connect() async {
    if (shouldFailConnect) throw Exception('SignalR connection failed');
    connected = true;
  }

  @override
  Future<List<SignalingParticipant>> joinVideoRoom(
      String roomName, bool isVideoOn, bool isAudioOn) async {
    return initialParticipants;
  }

  @override
  Future<void> leaveVideoRoom(String roomName) async {
    leaveCount++;
  }

  @override
  Future<void> updateMediaState(
      String roomName, bool isVideoOn, bool isAudioOn) async {
    mediaUpdates.add((isVideoOn, isAudioOn));
  }

  @override
  Future<void> sendOffer(
      String roomName, String targetConnectionId, String sdp, String type) async {
    sentOffers.add((targetConnectionId, sdp, type));
  }

  @override
  Future<void> sendAnswer(
      String roomName, String targetConnectionId, String sdp, String type) async {
    sentAnswers.add((targetConnectionId, sdp, type));
  }

  @override
  Future<void> sendIceCandidate(String roomName, String targetConnectionId,
      String candidate, String sdpMid, int sdpMLineIndex) async {
    sentCandidates.add((targetConnectionId, candidate));
  }

  @override
  Future<void> disconnect() async {
    connected = false;
    disconnectCount++;
  }
}

class _FakeWebRtcAdapter implements WebRtcAdapter {
  bool hasVideo = true;
  bool hasAudio = true;
  bool videoEnabled = true;
  bool audioEnabled = true;
  int disposeAllCalls = 0;
  final Set<String> activePeers = {};
  final List<(String peer, String sdp, String type)> remoteDescriptions = [];
  final List<(String peer, String candidate)> addedCandidates = [];

  @override
  Future<LocalMediaAcquisitionResult> acquireLocalMedia({
    required bool requestVideo,
    required bool requestAudio,
  }) async {
    return LocalMediaAcquisitionResult(
      hasVideo: hasVideo && requestVideo,
      hasAudio: hasAudio && requestAudio,
    );
  }

  @override
  Future<void> setVideoEnabled(bool enabled) async {
    videoEnabled = enabled;
  }

  @override
  Future<void> setAudioEnabled(bool enabled) async {
    audioEnabled = enabled;
  }

  @override
  Future<void> switchCamera() async {}

  @override
  Future<void> createPeerConnection({
    required String remoteConnectionId,
    required Function(RTCIceCandidate candidate) onIceCandidate,
    required Function(RTCVideoRenderer renderer, bool hasVideo) onRemoteStream,
    required Function(PeerConnectionHealth health) onConnectionState,
  }) async {
    activePeers.add(remoteConnectionId);
  }

  @override
  Future<RTCSessionDescription> createOffer(String remoteConnectionId) async {
    return RTCSessionDescription('offer-sdp', 'offer');
  }

  @override
  Future<RTCSessionDescription> createAnswer(String remoteConnectionId) async {
    return RTCSessionDescription('answer-sdp', 'answer');
  }

  @override
  Future<void> setRemoteDescription(
      String remoteConnectionId, String sdp, String type) async {
    remoteDescriptions.add((remoteConnectionId, sdp, type));
  }

  @override
  Future<void> addIceCandidate(String remoteConnectionId, String candidate,
      String sdpMid, int sdpMLineIndex) async {
    addedCandidates.add((remoteConnectionId, candidate));
  }

  @override
  Future<void> closePeerConnection(String remoteConnectionId) async {
    activePeers.remove(remoteConnectionId);
  }

  @override
  Future<void> disposeAll() async {
    disposeAllCalls++;
    activePeers.clear();
  }
}

void main() {
  group('ClassroomVideoNotifier Phase 4B Tests', () {
    test('joins room, sends offers to existing peers, and handles offer/answer/ICE',
        () async {
      final signaling = _FakeSignalingClient()
        ..initialParticipants = [
          const SignalingParticipant(
            connectionId: 'conn-existing',
            userId: 'u2',
            username: 'Bob',
            isVideoOn: true,
            isAudioOn: true,
          ),
        ];
      final webrtc = _FakeWebRtcAdapter();

      final notifier = ClassroomVideoNotifier(
        roomName: 'CS101',
        signaling: signaling,
        webrtc: webrtc,
      );

      await notifier.joinVideoSession();

      expect(notifier.state.status, VideoRoomConnectionStatus.connected);
      expect(notifier.state.participants.containsKey('conn-existing'), isTrue);
      expect(webrtc.activePeers.contains('conn-existing'), isTrue);
      expect(signaling.sentOffers.length, 1);
      expect(signaling.sentOffers.first.$1, 'conn-existing');

      // Receive answer & ICE candidate
      await signaling.onReceiveAnswer?.call('conn-existing', 'ans-sdp', 'answer');
      await signaling.onReceiveIceCandidate
          ?.call('conn-existing', 'cand-1', '0', 0);

      expect(webrtc.remoteDescriptions.length, 1);
      expect(webrtc.addedCandidates.length, 1);

      // New participant joins and sends offer
      await signaling.onParticipantJoined?.call(const SignalingParticipant(
        connectionId: 'conn-new',
        userId: 'u3',
        username: 'Charlie',
        isVideoOn: true,
        isAudioOn: false,
      ));
      await signaling.onReceiveOffer?.call('conn-new', 'new-offer-sdp', 'offer');

      expect(signaling.sentAnswers.length, 1);
      expect(signaling.sentAnswers.first.$1, 'conn-new');

      notifier.dispose();
    });

    test('toggles camera and microphone and updates signaling', () async {
      final signaling = _FakeSignalingClient();
      final webrtc = _FakeWebRtcAdapter();

      final notifier = ClassroomVideoNotifier(
        roomName: 'CS101',
        signaling: signaling,
        webrtc: webrtc,
      );

      await notifier.joinVideoSession();
      await notifier.toggleVideo();
      await notifier.toggleAudio();

      expect(notifier.state.isVideoOn, isFalse);
      expect(notifier.state.isAudioOn, isFalse);
      expect(webrtc.videoEnabled, isFalse);
      expect(webrtc.audioEnabled, isFalse);
      expect(signaling.mediaUpdates, [(false, true), (false, false)]);

      notifier.dispose();
    });

    test('removes participant on leave and disposes all resources on leaveVideoSession',
        () async {
      final signaling = _FakeSignalingClient()
        ..initialParticipants = [
          const SignalingParticipant(
            connectionId: 'conn-2',
            userId: 'u2',
            username: 'Bob',
            isVideoOn: true,
            isAudioOn: true,
          ),
        ];
      final webrtc = _FakeWebRtcAdapter();

      final notifier = ClassroomVideoNotifier(
        roomName: 'CS101',
        signaling: signaling,
        webrtc: webrtc,
      );

      await notifier.joinVideoSession();
      await signaling.onParticipantLeft?.call('conn-2');
      expect(notifier.state.participants, isEmpty);
      expect(webrtc.activePeers, isEmpty);

      await notifier.leaveVideoSession();
      expect(notifier.state.status, VideoRoomConnectionStatus.disconnected);
      expect(signaling.leaveCount, 1);
      expect(signaling.disconnectCount, 1);
      expect(webrtc.disposeAllCalls, 1);

      notifier.dispose();
    });

    test('handles connection failure and reconnection states', () async {
      final signaling = _FakeSignalingClient()..shouldFailConnect = true;
      final webrtc = _FakeWebRtcAdapter();

      final notifier = ClassroomVideoNotifier(
        roomName: 'CS101',
        signaling: signaling,
        webrtc: webrtc,
      );

      await notifier.joinVideoSession();
      expect(notifier.state.status, VideoRoomConnectionStatus.error);
      expect(webrtc.disposeAllCalls, 1);

      // Retry succeeds
      signaling.shouldFailConnect = false;
      await notifier.joinVideoSession();
      expect(notifier.state.status, VideoRoomConnectionStatus.connected);

      signaling.onReconnecting?.call();
      expect(notifier.state.status, VideoRoomConnectionStatus.reconnecting);

      await signaling.onReconnected?.call();
      expect(notifier.state.status, VideoRoomConnectionStatus.connected);

      notifier.dispose();
    });
  });

  group('LiveVideoRoomPanel Widget Tests', () {
    testWidgets('renders offline state and connected multi-participant grid',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                LiveVideoRoomPanel(
                  videoState: const VideoRoomState(roomName: 'CS101'),
                  onJoinVideo: () {},
                  onLeaveVideo: () {},
                  onToggleVideo: () {},
                  onToggleAudio: () {},
                  onSwitchCamera: () {},
                ),
                LiveVideoRoomPanel(
                  videoState: const VideoRoomState(
                    roomName: 'CS101',
                    status: VideoRoomConnectionStatus.connected,
                    isVideoOn: true,
                    isAudioOn: true,
                    hasLocalVideoTrack: true,
                    hasLocalAudioTrack: true,
                    participants: {
                      'c2': RemoteVideoParticipant(
                        connectionId: 'c2',
                        userId: 'u2',
                        username: 'Alice',
                        isVideoOn: false,
                        isAudioOn: true,
                        health: PeerConnectionHealth.connected,
                      ),
                    },
                  ),
                  onJoinVideo: () {},
                  onLeaveVideo: () {},
                  onToggleVideo: () {},
                  onToggleAudio: () {},
                  onSwitchCamera: () {},
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Join Live Video'), findsOneWidget);
      expect(find.text('Live Study Video (2/6)'), findsOneWidget);
      expect(find.text('You'), findsOneWidget);
      expect(find.text('Alice'), findsOneWidget);
      expect(find.byKey(const Key('liveVideoToggleCamButton')), findsOneWidget);
      expect(find.byKey(const Key('liveVideoToggleMicButton')), findsOneWidget);
      expect(find.byKey(const Key('leaveLiveVideoButton')), findsOneWidget);
    });
  });
}

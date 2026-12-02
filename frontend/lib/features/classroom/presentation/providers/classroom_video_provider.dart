import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/entities/video_room_state.dart';
import '../../data/services/classroom_signaling_service.dart';
import '../../data/services/webrtc_peer_manager.dart';

final classroomSignalingClientProvider =
    Provider.autoDispose<ClassroomSignalingClient>((ref) {
  return SignalRClassroomSignalingClient();
});

final webRtcAdapterProvider = Provider.autoDispose<WebRtcAdapter>((ref) {
  return FlutterWebRtcAdapter();
});

final classroomVideoProvider = StateNotifierProvider.autoDispose
    .family<ClassroomVideoNotifier, VideoRoomState, String>((ref, roomName) {
  final signaling = ref.watch(classroomSignalingClientProvider);
  final webrtc = ref.watch(webRtcAdapterProvider);
  return ClassroomVideoNotifier(
    roomName: roomName,
    signaling: signaling,
    webrtc: webrtc,
  );
});

class ClassroomVideoNotifier extends StateNotifier<VideoRoomState> {
  final ClassroomSignalingClient _signaling;
  final WebRtcAdapter _webrtc;
  bool _disposed = false;

  ClassroomVideoNotifier({
    required String roomName,
    required ClassroomSignalingClient signaling,
    required WebRtcAdapter webrtc,
  })  : _signaling = signaling,
        _webrtc = webrtc,
        super(VideoRoomState(roomName: roomName));

  Future<void> joinVideoSession({
    bool enableVideo = true,
    bool enableAudio = true,
  }) async {
    if (state.status == VideoRoomConnectionStatus.connecting ||
        state.status == VideoRoomConnectionStatus.connected) {
      return;
    }

    state = state.copyWith(
      status: VideoRoomConnectionStatus.connecting,
      clearErrorMessage: true,
    );

    try {
      final media = await _webrtc.acquireLocalMedia(
        requestVideo: enableVideo,
        requestAudio: enableAudio,
      );
      if (_disposed) {
        await _webrtc.disposeAll();
        return;
      }

      final videoOn = media.hasVideo && enableVideo;
      final audioOn = media.hasAudio && enableAudio;

      _bindSignalingHandlers();
      await _signaling.connect();

      final existingParticipants = await _signaling.joinVideoRoom(
        state.roomName,
        videoOn,
        audioOn,
      );

      if (_disposed) {
        await leaveVideoSession();
        return;
      }

      state = state.copyWith(
        status: VideoRoomConnectionStatus.connected,
        isVideoOn: videoOn,
        isAudioOn: audioOn,
        hasLocalVideoTrack: media.hasVideo,
        hasLocalAudioTrack: media.hasAudio,
        localRenderer: media.renderer,
        errorMessage: media.warningMessage,
      );

      // Initiate offers to all existing participants in the room
      for (final p in existingParticipants) {
        await _setupPeerAndOffer(p);
      }
    } catch (e) {
      await _webrtc.disposeAll();
      await _signaling.disconnect();
      if (_disposed) return;
      state = state.copyWith(
        status: VideoRoomConnectionStatus.error,
        isVideoOn: false,
        isAudioOn: false,
        hasLocalVideoTrack: false,
        hasLocalAudioTrack: false,
        clearLocalRenderer: true,
        participants: const {},
        errorMessage: e.toString().replaceFirst('Exception: ', ''),
      );
    }
  }

  void _bindSignalingHandlers() {
    _signaling.onParticipantJoined = (participant) async {
      if (_disposed) return;
      final updated = Map<String, RemoteVideoParticipant>.from(state.participants);
      updated[participant.connectionId] = RemoteVideoParticipant(
        connectionId: participant.connectionId,
        userId: participant.userId,
        username: participant.username,
        isVideoOn: participant.isVideoOn,
        isAudioOn: participant.isAudioOn,
      );
      state = state.copyWith(participants: updated);
      // Wait for offer from the newly joined participant
      await _createPeerConnectionFor(participant.connectionId);
    };

    _signaling.onParticipantLeft = (connectionId) async {
      await _webrtc.closePeerConnection(connectionId);
      if (_disposed) return;
      final updated = Map<String, RemoteVideoParticipant>.from(state.participants);
      updated.remove(connectionId);
      state = state.copyWith(participants: updated);
    };

    _signaling.onParticipantMediaUpdated = (participant) {
      if (_disposed) return;
      final existing = state.participants[participant.connectionId];
      if (existing == null) return;
      final updated = Map<String, RemoteVideoParticipant>.from(state.participants);
      updated[participant.connectionId] = existing.copyWith(
        isVideoOn: participant.isVideoOn,
        isAudioOn: participant.isAudioOn,
      );
      state = state.copyWith(participants: updated);
    };

    _signaling.onReceiveOffer = (senderConnectionId, sdp, type) async {
      if (_disposed) return;
      if (!state.participants.containsKey(senderConnectionId)) {
        final updated =
            Map<String, RemoteVideoParticipant>.from(state.participants);
        updated[senderConnectionId] = RemoteVideoParticipant(
          connectionId: senderConnectionId,
          userId: '',
          username: 'Participant',
        );
        state = state.copyWith(participants: updated);
      }
      await _createPeerConnectionFor(senderConnectionId);
      await _webrtc.setRemoteDescription(senderConnectionId, sdp, type);
      final answer = await _webrtc.createAnswer(senderConnectionId);
      await _signaling.sendAnswer(
        state.roomName,
        senderConnectionId,
        answer.sdp ?? '',
        answer.type ?? 'answer',
      );
    };

    _signaling.onReceiveAnswer = (senderConnectionId, sdp, type) async {
      if (_disposed) return;
      await _webrtc.setRemoteDescription(senderConnectionId, sdp, type);
    };

    _signaling.onReceiveIceCandidate =
        (senderConnectionId, candidate, sdpMid, sdpMLineIndex) async {
      if (_disposed) return;
      await _webrtc.addIceCandidate(
          senderConnectionId, candidate, sdpMid, sdpMLineIndex);
    };

    _signaling.onReconnecting = () {
      if (_disposed) return;
      state = state.copyWith(status: VideoRoomConnectionStatus.reconnecting);
    };

    _signaling.onReconnected = () async {
      if (_disposed) return;
      try {
        final existing = await _signaling.joinVideoRoom(
          state.roomName,
          state.isVideoOn,
          state.isAudioOn,
        );
        if (_disposed) return;
        state = state.copyWith(status: VideoRoomConnectionStatus.connected);
        for (final p in existing) {
          if (!state.participants.containsKey(p.connectionId)) {
            await _setupPeerAndOffer(p);
          }
        }
      } catch (_) {}
    };

    _signaling.onDisconnected = (err) {
      if (_disposed) return;
      if (state.status != VideoRoomConnectionStatus.disconnected) {
        state = state.copyWith(
          status: VideoRoomConnectionStatus.error,
          errorMessage: err ?? 'Video signaling disconnected.',
        );
      }
    };
  }

  Future<void> _setupPeerAndOffer(SignalingParticipant p) async {
    final updated = Map<String, RemoteVideoParticipant>.from(state.participants);
    updated[p.connectionId] = RemoteVideoParticipant(
      connectionId: p.connectionId,
      userId: p.userId,
      username: p.username,
      isVideoOn: p.isVideoOn,
      isAudioOn: p.isAudioOn,
    );
    state = state.copyWith(participants: updated);

    await _createPeerConnectionFor(p.connectionId);
    final offer = await _webrtc.createOffer(p.connectionId);
    await _signaling.sendOffer(
      state.roomName,
      p.connectionId,
      offer.sdp ?? '',
      offer.type ?? 'offer',
    );
  }

  Future<void> _createPeerConnectionFor(String remoteConnectionId) async {
    await _webrtc.createPeerConnection(
      remoteConnectionId: remoteConnectionId,
      onIceCandidate: (candidate) {
        _signaling.sendIceCandidate(
          state.roomName,
          remoteConnectionId,
          candidate.candidate ?? '',
          candidate.sdpMid ?? '0',
          candidate.sdpMLineIndex ?? 0,
        );
      },
      onRemoteStream: (renderer, hasVideo) {
        if (_disposed) return;
        final current = state.participants[remoteConnectionId];
        if (current == null) return;
        final updated =
            Map<String, RemoteVideoParticipant>.from(state.participants);
        updated[remoteConnectionId] = current.copyWith(
          renderer: renderer,
          hasRemoteVideo: hasVideo,
        );
        state = state.copyWith(participants: updated);
      },
      onConnectionState: (health) {
        if (_disposed) return;
        final current = state.participants[remoteConnectionId];
        if (current == null) return;
        final updated =
            Map<String, RemoteVideoParticipant>.from(state.participants);
        updated[remoteConnectionId] = current.copyWith(health: health);
        state = state.copyWith(participants: updated);
      },
    );
  }

  Future<void> toggleVideo() async {
    if (!state.isJoined || !state.hasLocalVideoTrack) return;
    final next = !state.isVideoOn;
    await _webrtc.setVideoEnabled(next);
    await _signaling.updateMediaState(state.roomName, next, state.isAudioOn);
    state = state.copyWith(isVideoOn: next);
  }

  Future<void> toggleAudio() async {
    if (!state.isJoined || !state.hasLocalAudioTrack) return;
    final next = !state.isAudioOn;
    await _webrtc.setAudioEnabled(next);
    await _signaling.updateMediaState(state.roomName, state.isVideoOn, next);
    state = state.copyWith(isAudioOn: next);
  }

  Future<void> switchCamera() async {
    if (!state.isJoined || !state.hasLocalVideoTrack) return;
    await _webrtc.switchCamera();
  }

  Future<void> leaveVideoSession() async {
    await _signaling.leaveVideoRoom(state.roomName);
    await _signaling.disconnect();
    await _webrtc.disposeAll();
    if (_disposed) return;
    state = VideoRoomState(roomName: state.roomName);
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_signaling.leaveVideoRoom(state.roomName));
    unawaited(_signaling.disconnect());
    unawaited(_webrtc.disposeAll());
    super.dispose();
  }
}

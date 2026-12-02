import 'package:flutter_webrtc/flutter_webrtc.dart';

enum VideoRoomConnectionStatus {
  disconnected,
  connecting,
  connected,
  reconnecting,
  error,
}

enum PeerConnectionHealth {
  connecting,
  connected,
  disconnected,
  failed,
}

class RemoteVideoParticipant {
  final String connectionId;
  final String userId;
  final String username;
  final bool isVideoOn;
  final bool isAudioOn;
  final PeerConnectionHealth health;
  final RTCVideoRenderer? renderer;
  final bool hasRemoteVideo;

  const RemoteVideoParticipant({
    required this.connectionId,
    required this.userId,
    required this.username,
    this.isVideoOn = false,
    this.isAudioOn = false,
    this.health = PeerConnectionHealth.connecting,
    this.renderer,
    this.hasRemoteVideo = false,
  });

  RemoteVideoParticipant copyWith({
    bool? isVideoOn,
    bool? isAudioOn,
    PeerConnectionHealth? health,
    RTCVideoRenderer? renderer,
    bool? hasRemoteVideo,
  }) {
    return RemoteVideoParticipant(
      connectionId: connectionId,
      userId: userId,
      username: username,
      isVideoOn: isVideoOn ?? this.isVideoOn,
      isAudioOn: isAudioOn ?? this.isAudioOn,
      health: health ?? this.health,
      renderer: renderer ?? this.renderer,
      hasRemoteVideo: hasRemoteVideo ?? this.hasRemoteVideo,
    );
  }
}

class VideoRoomState {
  final String roomName;
  final VideoRoomConnectionStatus status;
  final bool isVideoOn;
  final bool isAudioOn;
  final bool hasLocalVideoTrack;
  final bool hasLocalAudioTrack;
  final RTCVideoRenderer? localRenderer;
  final Map<String, RemoteVideoParticipant> participants;
  final String? errorMessage;

  const VideoRoomState({
    required this.roomName,
    this.status = VideoRoomConnectionStatus.disconnected,
    this.isVideoOn = false,
    this.isAudioOn = false,
    this.hasLocalVideoTrack = false,
    this.hasLocalAudioTrack = false,
    this.localRenderer,
    this.participants = const {},
    this.errorMessage,
  });

  bool get isJoined =>
      status == VideoRoomConnectionStatus.connected ||
      status == VideoRoomConnectionStatus.connecting ||
      status == VideoRoomConnectionStatus.reconnecting;

  VideoRoomState copyWith({
    VideoRoomConnectionStatus? status,
    bool? isVideoOn,
    bool? isAudioOn,
    bool? hasLocalVideoTrack,
    bool? hasLocalAudioTrack,
    RTCVideoRenderer? localRenderer,
    bool clearLocalRenderer = false,
    Map<String, RemoteVideoParticipant>? participants,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return VideoRoomState(
      roomName: roomName,
      status: status ?? this.status,
      isVideoOn: isVideoOn ?? this.isVideoOn,
      isAudioOn: isAudioOn ?? this.isAudioOn,
      hasLocalVideoTrack: hasLocalVideoTrack ?? this.hasLocalVideoTrack,
      hasLocalAudioTrack: hasLocalAudioTrack ?? this.hasLocalAudioTrack,
      localRenderer:
          clearLocalRenderer ? null : (localRenderer ?? this.localRenderer),
      participants: participants ?? this.participants,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

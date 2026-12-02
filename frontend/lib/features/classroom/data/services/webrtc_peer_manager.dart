import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../domain/entities/video_room_state.dart';

class LocalMediaAcquisitionResult {
  final MediaStream? stream;
  final RTCVideoRenderer? renderer;
  final bool hasVideo;
  final bool hasAudio;
  final String? warningMessage;

  const LocalMediaAcquisitionResult({
    this.stream,
    this.renderer,
    required this.hasVideo,
    required this.hasAudio,
    this.warningMessage,
  });
}

abstract class WebRtcAdapter {
  Future<LocalMediaAcquisitionResult> acquireLocalMedia({
    required bool requestVideo,
    required bool requestAudio,
  });
  Future<void> setVideoEnabled(bool enabled);
  Future<void> setAudioEnabled(bool enabled);
  Future<void> switchCamera();

  Future<void> createPeerConnection({
    required String remoteConnectionId,
    required Function(RTCIceCandidate candidate) onIceCandidate,
    required Function(RTCVideoRenderer renderer, bool hasVideo) onRemoteStream,
    required Function(PeerConnectionHealth health) onConnectionState,
  });

  Future<RTCSessionDescription> createOffer(String remoteConnectionId);
  Future<RTCSessionDescription> createAnswer(String remoteConnectionId);
  Future<void> setRemoteDescription(
      String remoteConnectionId, String sdp, String type);
  Future<void> addIceCandidate(String remoteConnectionId, String candidate,
      String sdpMid, int sdpMLineIndex);
  Future<void> closePeerConnection(String remoteConnectionId);
  Future<void> disposeAll();
}

class FlutterWebRtcAdapter implements WebRtcAdapter {
  static const String _turnUrl = String.fromEnvironment('WEBRTC_TURN_URL');
  static const String _turnUser = String.fromEnvironment('WEBRTC_TURN_USER');
  static const String _turnCredential =
      String.fromEnvironment('WEBRTC_TURN_CREDENTIAL');

  MediaStream? _localStream;
  RTCVideoRenderer? _localRenderer;
  final Map<String, RTCPeerConnection> _peers = {};
  final Map<String, RTCVideoRenderer> _remoteRenderers = {};

  Map<String, dynamic> get _iceConfiguration {
    final iceServers = <Map<String, dynamic>>[
      {
        'urls': [
          'stun:stun.l.google.com:19302',
          'stun:stun1.l.google.com:19302',
        ],
      },
    ];
    if (_turnUrl.isNotEmpty) {
      iceServers.add({
        'urls': _turnUrl,
        if (_turnUser.isNotEmpty) 'username': _turnUser,
        if (_turnCredential.isNotEmpty) 'credential': _turnCredential,
      });
    }
    return {
      'iceServers': iceServers,
      'sdpSemantics': 'unified-plan',
    };
  }

  @override
  Future<LocalMediaAcquisitionResult> acquireLocalMedia({
    required bool requestVideo,
    required bool requestAudio,
  }) async {
    bool allowVideo = requestVideo;
    bool allowAudio = requestAudio;
    final warnings = <String>[];

    if (kIsWeb) {
      final uri = Uri.base;
      final isSecure = uri.scheme == 'https' ||
          uri.host == 'localhost' ||
          uri.host == '127.0.0.1' ||
          uri.host.isEmpty;
      if (!isSecure) {
        return const LocalMediaAcquisitionResult(
          hasVideo: false,
          hasAudio: false,
          warningMessage:
              'Browser camera/microphone require HTTPS or localhost.',
        );
      }
    } else {
      if (allowVideo) {
        final camStatus = await Permission.camera.request();
        if (!camStatus.isGranted && !camStatus.isLimited) {
          allowVideo = false;
          warnings.add('Camera permission denied');
        }
      }
      if (allowAudio) {
        final micStatus = await Permission.microphone.request();
        if (!micStatus.isGranted && !micStatus.isLimited) {
          allowAudio = false;
          warnings.add('Microphone permission denied');
        }
      }
    }

    if (!allowVideo && !allowAudio) {
      return LocalMediaAcquisitionResult(
        hasVideo: false,
        hasAudio: false,
        warningMessage: warnings.isNotEmpty
            ? warnings.join('. ')
            : 'Camera and microphone disabled.',
      );
    }

    MediaStream? stream;
    bool gotVideo = false;
    bool gotAudio = false;

    try {
      stream = await navigator.mediaDevices.getUserMedia({
        'audio': allowAudio,
        'video': allowVideo
            ? {'facingMode': 'user', 'width': 640, 'height': 480}
            : false,
      });
      gotVideo = stream.getVideoTracks().isNotEmpty;
      gotAudio = stream.getAudioTracks().isNotEmpty;
    } catch (e) {
      // Fallback: try audio-only if video device is unavailable/denied
      if (allowVideo && allowAudio) {
        try {
          stream = await navigator.mediaDevices.getUserMedia({
            'audio': true,
            'video': false,
          });
          gotAudio = stream.getAudioTracks().isNotEmpty;
          warnings.add('Camera unavailable; joined with audio only');
        } catch (_) {
          warnings.add('Could not access camera or microphone');
        }
      } else {
        warnings.add('Media device unavailable: $e');
      }
    }

    _localStream = stream;
    if (stream != null && gotVideo) {
      final renderer = RTCVideoRenderer();
      await renderer.initialize();
      renderer.srcObject = stream;
      _localRenderer = renderer;
    }

    return LocalMediaAcquisitionResult(
      stream: _localStream,
      renderer: _localRenderer,
      hasVideo: gotVideo,
      hasAudio: gotAudio,
      warningMessage: warnings.isEmpty ? null : warnings.join('. '),
    );
  }

  @override
  Future<void> setVideoEnabled(bool enabled) async {
    final tracks = _localStream?.getVideoTracks() ?? [];
    for (final track in tracks) {
      track.enabled = enabled;
    }
  }

  @override
  Future<void> setAudioEnabled(bool enabled) async {
    final tracks = _localStream?.getAudioTracks() ?? [];
    for (final track in tracks) {
      track.enabled = enabled;
    }
  }

  @override
  Future<void> switchCamera() async {
    final tracks = _localStream?.getVideoTracks() ?? [];
    if (tracks.isNotEmpty) {
      await Helper.switchCamera(tracks.first);
    }
  }

  @override
  Future<void> createPeerConnection({
    required String remoteConnectionId,
    required Function(RTCIceCandidate candidate) onIceCandidate,
    required Function(RTCVideoRenderer renderer, bool hasVideo) onRemoteStream,
    required Function(PeerConnectionHealth health) onConnectionState,
  }) async {
    await closePeerConnection(remoteConnectionId);

    final pc = await createPeerConnectionWithConfig(_iceConfiguration);
    _peers[remoteConnectionId] = pc;

    final local = _localStream;
    if (local != null) {
      for (final track in local.getTracks()) {
        await pc.addTrack(track, local);
      }
    }

    pc.onIceCandidate = (RTCIceCandidate candidate) {
      if (candidate.candidate != null && candidate.candidate!.isNotEmpty) {
        onIceCandidate(candidate);
      }
    };

    pc.onTrack = (RTCTrackEvent event) async {
      if (event.streams.isEmpty) return;
      final stream = event.streams.first;
      var renderer = _remoteRenderers[remoteConnectionId];
      if (renderer == null) {
        renderer = RTCVideoRenderer();
        await renderer.initialize();
        _remoteRenderers[remoteConnectionId] = renderer;
      }
      renderer.srcObject = stream;
      final hasVideo = stream.getVideoTracks().isNotEmpty;
      onRemoteStream(renderer, hasVideo);
    };

    pc.onConnectionState = (RTCPeerConnectionState state) {
      final health = switch (state) {
        RTCPeerConnectionState.RTCPeerConnectionStateConnected =>
          PeerConnectionHealth.connected,
        RTCPeerConnectionState.RTCPeerConnectionStateFailed =>
          PeerConnectionHealth.failed,
        RTCPeerConnectionState.RTCPeerConnectionStateDisconnected ||
        RTCPeerConnectionState.RTCPeerConnectionStateClosed =>
          PeerConnectionHealth.disconnected,
        _ => PeerConnectionHealth.connecting,
      };
      onConnectionState(health);
    };
  }

  Future<RTCPeerConnection> createPeerConnectionWithConfig(
      Map<String, dynamic> config) {
    return createPeerConnectionConfigImpl(config);
  }

  @override
  Future<RTCSessionDescription> createOffer(String remoteConnectionId) async {
    final pc = _peers[remoteConnectionId]!;
    final offer = await pc.createOffer();
    await pc.setLocalDescription(offer);
    return offer;
  }

  @override
  Future<RTCSessionDescription> createAnswer(String remoteConnectionId) async {
    final pc = _peers[remoteConnectionId]!;
    final answer = await pc.createAnswer();
    await pc.setLocalDescription(answer);
    return answer;
  }

  @override
  Future<void> setRemoteDescription(
      String remoteConnectionId, String sdp, String type) async {
    final pc = _peers[remoteConnectionId];
    if (pc == null) return;
    await pc.setRemoteDescription(RTCSessionDescription(sdp, type));
  }

  @override
  Future<void> addIceCandidate(String remoteConnectionId, String candidate,
      String sdpMid, int sdpMLineIndex) async {
    final pc = _peers[remoteConnectionId];
    if (pc == null) return;
    await pc.addCandidate(RTCIceCandidate(candidate, sdpMid, sdpMLineIndex));
  }

  @override
  Future<void> closePeerConnection(String remoteConnectionId) async {
    final pc = _peers.remove(remoteConnectionId);
    if (pc != null) {
      try {
        await pc.close();
      } catch (_) {}
    }
    final renderer = _remoteRenderers.remove(remoteConnectionId);
    if (renderer != null) {
      try {
        renderer.srcObject = null;
        await renderer.dispose();
      } catch (_) {}
    }
  }

  @override
  Future<void> disposeAll() async {
    for (final key in _peers.keys.toList()) {
      await closePeerConnection(key);
    }
    final local = _localStream;
    _localStream = null;
    if (local != null) {
      for (final track in local.getTracks()) {
        try {
          await track.stop();
        } catch (_) {}
      }
      try {
        await local.dispose();
      } catch (_) {}
    }
    final localRend = _localRenderer;
    _localRenderer = null;
    if (localRend != null) {
      try {
        localRend.srcObject = null;
        await localRend.dispose();
      } catch (_) {}
    }
  }
}

Future<RTCPeerConnection> createPeerConnectionConfigImpl(
    Map<String, dynamic> config) {
  return createPeerConnection(config);
}

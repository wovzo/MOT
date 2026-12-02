import 'dart:async';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:signalr_netcore/signalr_client.dart';
import '../../../../core/network_client.dart';

class SignalingParticipant {
  final String connectionId;
  final String userId;
  final String username;
  final bool isVideoOn;
  final bool isAudioOn;

  const SignalingParticipant({
    required this.connectionId,
    required this.userId,
    required this.username,
    required this.isVideoOn,
    required this.isAudioOn,
  });

  factory SignalingParticipant.fromJson(Map<String, dynamic> json) {
    return SignalingParticipant(
      connectionId: (json['connectionId'] ?? '').toString(),
      userId: (json['userId'] ?? '').toString(),
      username: (json['username'] ?? 'Scholar').toString(),
      isVideoOn: json['isVideoOn'] == true,
      isAudioOn: json['isAudioOn'] == true,
    );
  }
}

abstract class ClassroomSignalingClient {
  Function(SignalingParticipant participant)? onParticipantJoined;
  Function(String connectionId)? onParticipantLeft;
  Function(SignalingParticipant participant)? onParticipantMediaUpdated;
  Function(String senderConnectionId, String sdp, String type)? onReceiveOffer;
  Function(String senderConnectionId, String sdp, String type)? onReceiveAnswer;
  Function(String senderConnectionId, String candidate, String sdpMid, int sdpMLineIndex)?
      onReceiveIceCandidate;
  Function()? onReconnecting;
  Function()? onReconnected;
  Function(String? error)? onDisconnected;

  Future<void> connect();
  Future<List<SignalingParticipant>> joinVideoRoom(
      String roomName, bool isVideoOn, bool isAudioOn);
  Future<void> leaveVideoRoom(String roomName);
  Future<void> updateMediaState(String roomName, bool isVideoOn, bool isAudioOn);
  Future<void> sendOffer(
      String roomName, String targetConnectionId, String sdp, String type);
  Future<void> sendAnswer(
      String roomName, String targetConnectionId, String sdp, String type);
  Future<void> sendIceCandidate(String roomName, String targetConnectionId,
      String candidate, String sdpMid, int sdpMLineIndex);
  Future<void> disconnect();
}

class SignalRClassroomSignalingClient implements ClassroomSignalingClient {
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

  HubConnection? _connection;

  @override
  Future<void> connect() async {
    if (_connection != null &&
        _connection!.state == HubConnectionState.Connected) {
      return;
    }

    final hubUrl = '${NetworkClient.resolveHubBaseUrl()}hubs/classroom';
    final options = HttpConnectionOptions(
      accessTokenFactory: () async {
        final prefs = await SharedPreferences.getInstance();
        return prefs.getString('jwt_token') ?? '';
      },
    );

    final conn = HubConnectionBuilder()
        .withUrl(hubUrl, options: options)
        .withAutomaticReconnect()
        .build();

    conn.on('ParticipantJoined', (args) {
      if (args != null && args.isNotEmpty && args[0] is Map) {
        onParticipantJoined?.call(
          SignalingParticipant.fromJson(Map<String, dynamic>.from(args[0] as Map)),
        );
      }
    });

    conn.on('ParticipantLeft', (args) {
      if (args != null && args.isNotEmpty) {
        onParticipantLeft?.call(args[0].toString());
      }
    });

    conn.on('ParticipantMediaUpdated', (args) {
      if (args != null && args.isNotEmpty && args[0] is Map) {
        onParticipantMediaUpdated?.call(
          SignalingParticipant.fromJson(Map<String, dynamic>.from(args[0] as Map)),
        );
      }
    });

    conn.on('ReceiveOffer', (args) {
      if (args != null && args.length >= 3) {
        onReceiveOffer?.call(
          args[0].toString(),
          args[1].toString(),
          args[2].toString(),
        );
      }
    });

    conn.on('ReceiveAnswer', (args) {
      if (args != null && args.length >= 3) {
        onReceiveAnswer?.call(
          args[0].toString(),
          args[1].toString(),
          args[2].toString(),
        );
      }
    });

    conn.on('ReceiveIceCandidate', (args) {
      if (args != null && args.length >= 4) {
        final mLine = args[3] is int
            ? args[3] as int
            : int.tryParse(args[3].toString()) ?? 0;
        onReceiveIceCandidate?.call(
          args[0].toString(),
          args[1].toString(),
          args[2].toString(),
          mLine,
        );
      }
    });

    conn.onreconnecting(({error}) => onReconnecting?.call());
    conn.onreconnected(({connectionId}) => onReconnected?.call());
    conn.onclose(({error}) => onDisconnected?.call(error?.toString()));

    _connection = conn;
    await conn.start();
  }

  @override
  Future<List<SignalingParticipant>> joinVideoRoom(
      String roomName, bool isVideoOn, bool isAudioOn) async {
    final result = await _connection?.invoke(
      'JoinVideoRoom',
      args: [roomName, isVideoOn, isAudioOn],
    );
    if (result is List) {
      return result
          .whereType<Map>()
          .map((m) => SignalingParticipant.fromJson(Map<String, dynamic>.from(m)))
          .toList();
    }
    return [];
  }

  @override
  Future<void> leaveVideoRoom(String roomName) async {
    try {
      if (_connection?.state == HubConnectionState.Connected) {
        await _connection?.invoke('LeaveVideoRoom', args: [roomName]);
      }
    } catch (_) {}
  }

  @override
  Future<void> updateMediaState(
      String roomName, bool isVideoOn, bool isAudioOn) async {
    if (_connection?.state == HubConnectionState.Connected) {
      await _connection?.invoke(
        'UpdateMediaState',
        args: [roomName, isVideoOn, isAudioOn],
      );
    }
  }

  @override
  Future<void> sendOffer(
      String roomName, String targetConnectionId, String sdp, String type) async {
    await _connection?.invoke(
      'SendOffer',
      args: [roomName, targetConnectionId, sdp, type],
    );
  }

  @override
  Future<void> sendAnswer(
      String roomName, String targetConnectionId, String sdp, String type) async {
    await _connection?.invoke(
      'SendAnswer',
      args: [roomName, targetConnectionId, sdp, type],
    );
  }

  @override
  Future<void> sendIceCandidate(String roomName, String targetConnectionId,
      String candidate, String sdpMid, int sdpMLineIndex) async {
    await _connection?.invoke(
      'SendIceCandidate',
      args: [roomName, targetConnectionId, candidate, sdpMid, sdpMLineIndex],
    );
  }

  @override
  Future<void> disconnect() async {
    onParticipantJoined = null;
    onParticipantLeft = null;
    onParticipantMediaUpdated = null;
    onReceiveOffer = null;
    onReceiveAnswer = null;
    onReceiveIceCandidate = null;
    onReconnecting = null;
    onReconnected = null;
    onDisconnected = null;
    final conn = _connection;
    _connection = null;
    if (conn != null) {
      try {
        await conn.stop();
      } catch (_) {}
    }
  }
}

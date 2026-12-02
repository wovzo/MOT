import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../../domain/entities/video_room_state.dart';

class LiveVideoRoomPanel extends StatelessWidget {
  final VideoRoomState videoState;
  final VoidCallback onJoinVideo;
  final VoidCallback onLeaveVideo;
  final VoidCallback onToggleVideo;
  final VoidCallback onToggleAudio;
  final VoidCallback onSwitchCamera;

  const LiveVideoRoomPanel({
    super.key,
    required this.videoState,
    required this.onJoinVideo,
    required this.onLeaveVideo,
    required this.onToggleVideo,
    required this.onToggleAudio,
    required this.onSwitchCamera,
  });

  @override
  Widget build(BuildContext context) {
    final totalParticipants =
        (videoState.isJoined ? 1 : 0) + videoState.participants.length;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF181533),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeader(totalParticipants),
          if (videoState.errorMessage != null &&
              videoState.errorMessage!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.redAccent.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                videoState.errorMessage!,
                style: const TextStyle(color: Colors.redAccent, fontSize: 12),
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (!videoState.isJoined)
            _buildDisconnectedState()
          else ...[
            _buildVideoGrid(context),
            const SizedBox(height: 12),
            _buildMediaControls(),
          ],
        ],
      ),
    );
  }

  Widget _buildHeader(int totalParticipants) {
    final (statusText, statusColor) = switch (videoState.status) {
      VideoRoomConnectionStatus.connected => ('Connected', const Color(0xFF00D9C0)),
      VideoRoomConnectionStatus.connecting => ('Connecting...', Colors.amber),
      VideoRoomConnectionStatus.reconnecting => ('Reconnecting...', Colors.amber),
      VideoRoomConnectionStatus.error => ('Error', Colors.redAccent),
      VideoRoomConnectionStatus.disconnected => ('Offline', Colors.white54),
    };

    return Row(
      children: [
        const Icon(Icons.groups_rounded, color: Color(0xFF00D9C0), size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'Live Study Video ($totalParticipants/6)',
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: statusColor.withValues(alpha: 0.18),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            statusText,
            style: TextStyle(
              color: statusColor,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDisconnectedState() {
    return Column(
      children: [
        const Text(
          'Join the WebRTC room to share live camera & audio with up to 6 study partners.',
          style: TextStyle(color: Colors.white60, fontSize: 12),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        ElevatedButton.icon(
          key: const Key('joinLiveVideoButton'),
          onPressed: onJoinVideo,
          icon: const Icon(Icons.video_call),
          label: const Text('Join Live Video'),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF6C5CE7),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildVideoGrid(BuildContext context) {
    final remotes = videoState.participants.values.toList();
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final crossAxisCount = width >= 900 ? 3 : (width >= 520 ? 2 : 1);

        final tiles = <Widget>[
          _buildTile(
            name: 'You',
            isVideoOn: videoState.isVideoOn,
            isAudioOn: videoState.isAudioOn,
            renderer: videoState.localRenderer,
            mirror: true,
            health: PeerConnectionHealth.connected,
          ),
          ...remotes.map(
            (r) => _buildTile(
              name: r.username,
              isVideoOn: r.isVideoOn && r.hasRemoteVideo,
              isAudioOn: r.isAudioOn,
              renderer: r.renderer,
              mirror: false,
              health: r.health,
            ),
          ),
        ];

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: tiles.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            childAspectRatio: 4 / 3,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
          ),
          itemBuilder: (_, idx) => tiles[idx],
        );
      },
    );
  }

  Widget _buildTile({
    required String name,
    required bool isVideoOn,
    required bool isAudioOn,
    required RTCVideoRenderer? renderer,
    required bool mirror,
    required PeerConnectionHealth health,
  }) {
    final showVideo = isVideoOn && renderer != null;
    final healthColor = switch (health) {
      PeerConnectionHealth.connected => const Color(0xFF00D9C0),
      PeerConnectionHealth.connecting => Colors.amber,
      PeerConnectionHealth.disconnected ||
      PeerConnectionHealth.failed =>
        Colors.redAccent,
    };

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF121026),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (showVideo)
            RTCVideoView(
              renderer,
              mirror: mirror,
              objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
            )
          else
            Center(
              child: CircleAvatar(
                radius: 24,
                backgroundColor: const Color(0xFF6C5CE7),
                child: Text(
                  name.isNotEmpty ? name[0].toUpperCase() : '?',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          Positioned(
            bottom: 6,
            left: 8,
            right: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(Icons.circle, color: healthColor, size: 8),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      name,
                      style: const TextStyle(color: Colors.white, fontSize: 11),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Icon(
                    isAudioOn ? Icons.mic : Icons.mic_off,
                    color: isAudioOn ? const Color(0xFF00D9C0) : Colors.redAccent,
                    size: 14,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMediaControls() {
    return Wrap(
      spacing: 10,
      runSpacing: 8,
      alignment: WrapAlignment.center,
      children: [
        IconButton.filled(
          key: const Key('liveVideoToggleCamButton'),
          onPressed: videoState.hasLocalVideoTrack ? onToggleVideo : null,
          style: IconButton.styleFrom(
            backgroundColor: videoState.isVideoOn
                ? const Color(0xFF6C5CE7)
                : Colors.white12,
          ),
          icon: Icon(
            videoState.isVideoOn ? Icons.videocam : Icons.videocam_off,
            color: Colors.white,
          ),
          tooltip: videoState.isVideoOn ? 'Turn Camera Off' : 'Turn Camera On',
        ),
        IconButton.filled(
          key: const Key('liveVideoToggleMicButton'),
          onPressed: videoState.hasLocalAudioTrack ? onToggleAudio : null,
          style: IconButton.styleFrom(
            backgroundColor: videoState.isAudioOn
                ? const Color(0xFF00D9C0)
                : Colors.white12,
          ),
          icon: Icon(
            videoState.isAudioOn ? Icons.mic : Icons.mic_off,
            color: videoState.isAudioOn ? Colors.black : Colors.white,
          ),
          tooltip: videoState.isAudioOn ? 'Mute Mic' : 'Unmute Mic',
        ),
        IconButton.filled(
          key: const Key('liveVideoSwitchCamButton'),
          onPressed: videoState.isVideoOn ? onSwitchCamera : null,
          style: IconButton.styleFrom(backgroundColor: Colors.white12),
          icon: const Icon(Icons.cameraswitch_outlined, color: Colors.white),
          tooltip: 'Switch Camera',
        ),
        ElevatedButton.icon(
          key: const Key('leaveLiveVideoButton'),
          onPressed: onLeaveVideo,
          icon: const Icon(Icons.call_end, size: 18),
          label: const Text('Leave'),
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.redAccent,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
          ),
        ),
      ],
    );
  }
}

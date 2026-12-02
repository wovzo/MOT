import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/models/room_participant.dart';
import '../../data/repositories/classroom_repository.dart';
import '../providers/classroom_video_provider.dart';
import '../widgets/live_video_room_panel.dart';

class VirtualClassroomScreen extends ConsumerStatefulWidget {
  final String roomName;
  final ClassroomRepository? repository;

  const VirtualClassroomScreen({
    super.key,
    required this.roomName,
    this.repository,
  });

  @override
  ConsumerState<VirtualClassroomScreen> createState() =>
      _VirtualClassroomScreenState();
}

class _VirtualClassroomScreenState
    extends ConsumerState<VirtualClassroomScreen> {
  late final ClassroomRepository _repository;
  List<RoomParticipant> _participants = [];
  Timer? _pollTimer;
  Timer? _pingTimer;
  bool _joined = false;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _repository =
        widget.repository ?? ClassroomRepository(ref.read(networkClientProvider));
    _loadParticipants();

    // Poll for classroom seat participants every 10 seconds
    _pollTimer = Timer.periodic(
        const Duration(seconds: 10), (_) => _loadParticipants());
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _pingTimer?.cancel();
    if (_joined) {
      _repository.leaveRoom(widget.roomName);
    }
    super.dispose();
  }

  Future<void> _loadParticipants() async {
    try {
      final participants = await _repository.getParticipants(widget.roomName);
      if (mounted) {
        setState(() {
          _participants = participants;
        });
      }
    } catch (e) {
      debugPrint('Error loading participants: $e');
    }
  }

  Future<void> _takeSeat() async {
    setState(() => _isLoading = true);
    try {
      await _repository.joinRoom(widget.roomName, false);
      setState(() => _joined = true);
      _pingTimer = Timer.periodic(const Duration(seconds: 20),
          (_) => _repository.pingRoom(widget.roomName));
      await _loadParticipants();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed to join: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _joinLiveVideo() async {
    if (!_joined) {
      await _takeSeat();
    }
    await ref
        .read(classroomVideoProvider(widget.roomName).notifier)
        .joinVideoSession(enableVideo: true, enableAudio: true);
    try {
      await _repository.joinRoom(widget.roomName, true);
      await _loadParticipants();
    } catch (_) {}
  }

  Future<void> _leaveLiveVideo() async {
    await ref
        .read(classroomVideoProvider(widget.roomName).notifier)
        .leaveVideoSession();
    if (_joined) {
      try {
        await _repository.joinRoom(widget.roomName, false);
        await _loadParticipants();
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    final videoState = ref.watch(classroomVideoProvider(widget.roomName));
    final videoNotifier =
        ref.read(classroomVideoProvider(widget.roomName).notifier);

    final liveVideoPanel = LiveVideoRoomPanel(
      videoState: videoState,
      onJoinVideo: _joinLiveVideo,
      onLeaveVideo: _leaveLiveVideo,
      onToggleVideo: videoNotifier.toggleVideo,
      onToggleAudio: videoNotifier.toggleAudio,
      onSwitchCamera: videoNotifier.switchCamera,
    );

    return Scaffold(
      backgroundColor: const Color(0xFF121026),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text('${widget.roomName} Study Room',
            style: const TextStyle(color: Colors.white)),
        actions: [
          if (!_joined)
            TextButton.icon(
              onPressed: _isLoading ? null : _takeSeat,
              icon: const Icon(Icons.event_seat, color: Color(0xFF00D9C0)),
              label: const Text('Take a Seat',
                  style: TextStyle(color: Color(0xFF00D9C0))),
            )
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final isDesktop = width >= 1024;
          final crossAxisCount = isDesktop ? 10 : (width >= 600 ? 8 : 5);

          if (isDesktop) {
            return Row(
              children: [
                Expanded(
                  flex: 3,
                  child: Column(
                    children: [
                      _buildHeaderBar(),
                      Expanded(child: _buildSeatsGrid(crossAxisCount)),
                    ],
                  ),
                ),
                const VerticalDivider(width: 1, color: Colors.white12),
                Expanded(
                  flex: 2,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        liveVideoPanel,
                        const SizedBox(height: 16),
                        _buildBlackboardPanel(videoState.isJoined),
                      ],
                    ),
                  ),
                ),
              ],
            );
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 24),
            child: Column(
              children: [
                _buildHeaderBar(),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: liveVideoPanel,
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 300,
                  child: _buildSeatsGrid(crossAxisCount),
                ),
                _buildBlackboardPanel(videoState.isJoined),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildHeaderBar() {
    return Container(
      padding: const EdgeInsets.all(12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.school, color: Colors.white54, size: 22),
          const SizedBox(width: 10),
          Text(
            'Virtual Classroom • ${_participants.length}/50 Seated',
            style: const TextStyle(color: Colors.white54, fontSize: 14),
          ),
        ],
      ),
    );
  }

  Widget _buildSeatsGrid(int crossAxisCount) {
    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        childAspectRatio: 1.0,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemCount: 50,
      itemBuilder: (context, index) {
        final participant = _participants.cast<RoomParticipant?>().firstWhere(
              (p) => p?.seatNumber == index,
              orElse: () => null,
            );
        return _buildSeat(index, participant);
      },
    );
  }

  Widget _buildBlackboardPanel(bool isVideoActive) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black45,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'BLACKBOARD',
            style: TextStyle(
              color: Colors.white54,
              fontWeight: FontWeight.bold,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            isVideoActive
                ? 'Live WebRTC video session active in ${widget.roomName}.'
                : 'Quiet focus room • Join Live Video above to study together.',
            style: const TextStyle(color: Colors.white54, fontSize: 12),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildSeat(int index, RoomParticipant? participant) {
    if (participant == null) {
      return Container(
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.05),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white12),
        ),
        child: const Center(
          child: Icon(Icons.chair_alt, color: Colors.white24, size: 24),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF6C5CE7).withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF6C5CE7), width: 2),
      ),
      child: Stack(
        children: [
          Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircleAvatar(
                  radius: 13,
                  backgroundColor: participant.isVideoOn
                      ? const Color(0xFF00D9C0)
                      : const Color(0xFF6C5CE7),
                  child: Text(
                    participant.username.isNotEmpty
                        ? participant.username[0].toUpperCase()
                        : '?',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  participant.username.split(' ').first,
                  style: const TextStyle(color: Colors.white, fontSize: 10),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (participant.isVideoOn)
            const Positioned(
              top: 2,
              right: 2,
              child: Icon(Icons.videocam, color: Color(0xFF00D9C0), size: 12),
            ),
        ],
      ),
    );
  }
}

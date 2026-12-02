import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme.dart';
import '../../data/models/social_user_models.dart';
import '../providers/friends_providers.dart';

class UserProfilePreviewScreen extends ConsumerStatefulWidget {
  final PublicUserModel user;

  const UserProfilePreviewScreen({super.key, required this.user});

  @override
  ConsumerState<UserProfilePreviewScreen> createState() =>
      _UserProfilePreviewScreenState();
}

class _UserProfilePreviewScreenState
    extends ConsumerState<UserProfilePreviewScreen> {
  late PublicUserModel _user;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _user = widget.user;
  }

  Future<void> _refreshProfile() async {
    try {
      final updated = await ref
          .read(friendsRepositoryProvider)
          .getPublicProfile(_user.userId);
      if (mounted) setState(() => _user = updated);
    } catch (_) {}
  }

  void _invalidateAll() {
    ref.invalidate(friendsListProvider);
    ref.invalidate(incomingFriendRequestsProvider);
    ref.invalidate(outgoingFriendRequestsProvider);
    ref.invalidate(discoverUsersProvider);
    ref.invalidate(blockedUsersProvider);
  }

  Future<void> _runAction(Future<void> Function() action) async {
    setState(() => _isBusy = true);
    try {
      await action();
      _invalidateAll();
      await _refreshProfile();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = _user.relationshipStatus;
    return Scaffold(
      backgroundColor: AppTheme.midnightBase,
      appBar: AppBar(
        title: const Text('Scholar Profile'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceCard,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: AppTheme.focusPurple.withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 36,
                      backgroundColor: AppTheme.focusPurple,
                      child: Text(
                        _user.displayName.isNotEmpty
                            ? _user.displayName[0].toUpperCase()
                            : '?',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _user.displayName,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'ID: ${_user.publicCode}',
                      style: const TextStyle(color: AppTheme.growthTeal),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _stat('Level', '${_user.level}'),
                        _stat('XP', '${_user.xp}'),
                        _stat('Streak', '${_user.currentStreak}d'),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              if (_isBusy)
                const Center(child: CircularProgressIndicator())
              else ...[
                if (status == 'None')
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.focusPurple,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    icon: const Icon(Icons.person_add, color: Colors.white),
                    label: const Text(
                      'Send Friend Request',
                      style: TextStyle(color: Colors.white),
                    ),
                    onPressed: () => _runAction(
                      () => ref
                          .read(friendsRepositoryProvider)
                          .sendFriendRequest(_user.userId),
                    ),
                  )
                else if (status == 'RequestSent' && _user.friendshipId != null)
                  OutlinedButton.icon(
                    icon: const Icon(Icons.cancel_outlined,
                        color: AppTheme.streakAmber),
                    label: const Text(
                      'Cancel Sent Request',
                      style: TextStyle(color: AppTheme.streakAmber),
                    ),
                    onPressed: () => _runAction(
                      () => ref
                          .read(friendsRepositoryProvider)
                          .cancelRequest(_user.friendshipId!),
                    ),
                  )
                else if (status == 'RequestReceived' &&
                    _user.friendshipId != null)
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.growthTeal,
                          ),
                          icon: const Icon(Icons.check, color: Colors.black),
                          label: const Text(
                            'Accept',
                            style: TextStyle(color: Colors.black),
                          ),
                          onPressed: () => _runAction(
                            () => ref
                                .read(friendsRepositoryProvider)
                                .acceptRequest(_user.friendshipId!),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.close, color: AppTheme.alertRed),
                          label: const Text(
                            'Reject',
                            style: TextStyle(color: AppTheme.alertRed),
                          ),
                          onPressed: () => _runAction(
                            () => ref
                                .read(friendsRepositoryProvider)
                                .rejectRequest(_user.friendshipId!),
                          ),
                        ),
                      ),
                    ],
                  )
                else if (status == 'Friends')
                  OutlinedButton.icon(
                    icon: const Icon(Icons.person_remove,
                        color: AppTheme.alertRed),
                    label: const Text(
                      'Remove Friend',
                      style: TextStyle(color: AppTheme.alertRed),
                    ),
                    onPressed: () => _runAction(
                      () => ref
                          .read(friendsRepositoryProvider)
                          .removeFriend(_user.userId),
                    ),
                  ),
                const SizedBox(height: 12),
                if (status == 'Blocked')
                  TextButton.icon(
                    icon: const Icon(Icons.lock_open, color: AppTheme.growthTeal),
                    label: const Text(
                      'Unblock User',
                      style: TextStyle(color: AppTheme.growthTeal),
                    ),
                    onPressed: () => _runAction(
                      () => ref
                          .read(friendsRepositoryProvider)
                          .unblockUser(_user.userId),
                    ),
                  )
                else
                  TextButton.icon(
                    icon: const Icon(Icons.block, color: Colors.white54),
                    label: const Text(
                      'Block User',
                      style: TextStyle(color: Colors.white54),
                    ),
                    onPressed: () => _runAction(
                      () => ref
                          .read(friendsRepositoryProvider)
                          .blockUser(_user.userId),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _stat(String label, String value) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        Text(
          label,
          style: const TextStyle(color: Colors.white54, fontSize: 12),
        ),
      ],
    );
  }
}

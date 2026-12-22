// File: lib/user_profile_view.dart
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'services/match_service.dart';
import 'theme/app_theme.dart';
import 'widgets/liquid_glass.dart';
import 'widgets/stream_error_state.dart';
import 'widgets/user_avatar.dart';

class UserProfileView extends StatefulWidget {
  final String userId;

  const UserProfileView({super.key, required this.userId});

  @override
  State<UserProfileView> createState() => _UserProfileViewState();
}

class _UserProfileViewState extends State<UserProfileView> {
  final String _currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
  bool _isBlocked = false;

  @override
  void initState() {
    super.initState();
    _checkBlockedStatus();
  }

  Future<void> _checkBlockedStatus() async {
    final blocked = await MatchService().getBlockedUserIds();
    if (mounted) {
      setState(() => _isBlocked = blocked.contains(widget.userId));
    }
  }

  Future<void> _toggleBlock() async {
    try {
      if (_isBlocked) {
        await MatchService().unblockUser(widget.userId);
      } else {
        await MatchService().blockUser(widget.userId);
      }
      if (mounted) {
        setState(() => _isBlocked = !_isBlocked);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_isBlocked ? 'User blocked' : 'User unblocked'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: AppTheme.danger),
        );
      }
    }
  }

  Future<void> _reportUser() async {
    final String? reason = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Report Player'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'Inappropriate profile'),
            child: const Text('Inappropriate profile'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'Harassment or spam'),
            child: const Text('Harassment or spam'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'Fake or impersonation account'),
            child: const Text('Fake or impersonation account'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
        ],
      ),
    );
    if (reason == null) return;

    try {
      await MatchService().reportContent(
        targetType: 'user',
        targetId: widget.userId,
        reason: reason,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('User reported. Thank you.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: AppTheme.danger),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final Color textColor = isDarkMode ? Colors.white : const Color(0xFF0F172A);
    final Color subColor = isDarkMode ? Colors.white70 : const Color(0xFF475569);
    final bool isSelf = widget.userId == _currentUserId;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Player Profile'),
        actions: [
          if (!isSelf)
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'block') _toggleBlock();
                if (value == 'report') _reportUser();
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'block',
                  child: Text(_isBlocked ? 'Unblock User' : 'Block User'),
                ),
                const PopupMenuItem(
                  value: 'report',
                  child: Text('Report User'),
                ),
              ],
            ),
        ],
      ),
      body: LiquidGlassBackground(
        child: SafeArea(
          child: StreamBuilder<DocumentSnapshot>(
            stream: FirebaseFirestore.instance
                .collection('users')
                .doc(widget.userId)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return StreamErrorState(
                  message: 'Could not load player profile.',
                  onRetry: () => setState(() {}),
                );
              }
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (!snapshot.hasData || !snapshot.data!.exists) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: LiquidGlassCard(
                      borderRadius: 24,
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.person_off_rounded,
                            size: 52,
                            color: subColor,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Profile Unavailable',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'This player profile could not be found or was removed.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 13.5, color: subColor),
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Go Back'),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }

              final userData =
                  (snapshot.data!.data() as Map<String, dynamic>?) ?? {};
              final String name = (userData['name'] ?? 'Player').toString();
              final String bio =
                  (userData['bio'] ?? 'Sports Enthusiast').toString();
              final String photoUrl = (userData['photoUrl'] ?? '').toString();

              return SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    LiquidGlassCard(
                      borderRadius: 28,
                      padding: const EdgeInsets.all(22),
                      child: Row(
                        children: [
                          UserAvatar(
                            photoUrl: photoUrl,
                            size: 74,
                            borderColor: AppTheme.accent,
                            borderWidth: 2.5,
                          ),
                          const SizedBox(width: 18),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w800,
                                    color: textColor,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  bio,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13.5,
                                    color: subColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    StreamBuilder<QuerySnapshot>(
                      stream: FirebaseFirestore.instance
                          .collection('matches')
                          .where('joinedUserIds', arrayContains: widget.userId)
                          .snapshots(),
                      builder: (context, matchSnap) {
                        final bool hasError = matchSnap.hasError;
                        final docs = matchSnap.data?.docs ?? const [];
                        final int played = docs.length;
                        final int hosted = docs.where((d) {
                          final data = d.data() as Map<String, dynamic>?;
                          return data?['hostId'] == widget.userId;
                        }).length;

                        return Row(
                          children: [
                            Expanded(
                              child: _buildInfoTile(
                                context,
                                Icons.sports_score_rounded,
                                'Joined',
                                hasError ? '-' : '$played',
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _buildInfoTile(
                                context,
                                Icons.star_rounded,
                                'Hosted',
                                hasError ? '-' : '$hosted',
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: StreamBuilder<QuerySnapshot>(
                                stream: FirebaseFirestore.instance
                                    .collection('kudos')
                                    .where('targetUserId',
                                        isEqualTo: widget.userId)
                                    .snapshots(),
                                builder: (context, kudosSnap) {
                                  final kudosCount = kudosSnap.hasError
                                      ? '-'
                                      : '${kudosSnap.data?.docs.length ?? 0}';
                                  return _buildInfoTile(
                                    context,
                                    Icons.thumb_up_alt_rounded,
                                    'Kudos',
                                    kudosCount,
                                  );
                                },
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 14),
                    _buildInfoTile(
                      context,
                      Icons.info_outline_rounded,
                      'About',
                      bio,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildInfoTile(
    BuildContext context,
    IconData icon,
    String label,
    String value,
  ) {
    final bool isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final Color textColor = isDarkMode ? Colors.white : const Color(0xFF0F172A);
    final Color subColor = isDarkMode ? Colors.white70 : const Color(0xFF475569);

    return LiquidGlassCard(
      borderRadius: 22,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              icon,
              color: isDarkMode ? AppTheme.primaryDarkMode : AppTheme.primary,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontSize: 12, color: subColor)),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

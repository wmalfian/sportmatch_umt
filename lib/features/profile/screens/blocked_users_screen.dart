import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:sportmatch_umt/core/routing/fancy_route.dart';
import 'package:sportmatch_umt/features/matches/services/match_service.dart';
import 'package:sportmatch_umt/core/theme/app_theme.dart';
import 'package:sportmatch_umt/features/profile/screens/user_profile_view.dart';
import 'package:sportmatch_umt/core/widgets/liquid_glass.dart';
import 'package:sportmatch_umt/core/widgets/liquid_glass_confirm_dialog.dart';
import 'package:sportmatch_umt/core/widgets/stream_error_state.dart';
import 'package:sportmatch_umt/core/widgets/user_avatar.dart';

/// Dedicated screen displaying users blocked by the current account with
/// one-tap unblock controls.
class BlockedUsersScreen extends StatefulWidget {
  const BlockedUsersScreen({super.key});

  @override
  State<BlockedUsersScreen> createState() => _BlockedUsersScreenState();
}

class _BlockedUsersScreenState extends State<BlockedUsersScreen> {
  final String _currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
  late Stream<DocumentSnapshot>? _userStream = _createUserStream();
  String _lastIdsKey = '';
  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>>? _profilesFuture;

  Stream<DocumentSnapshot>? _createUserStream() {
    if (_currentUserId.isEmpty) return null;
    return FirebaseFirestore.instance
        .collection('users')
        .doc(_currentUserId)
        .snapshots();
  }

  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> _getProfilesFuture(
    List<String> ids,
  ) {
    final key = ids.join(',');
    if (_profilesFuture == null || _lastIdsKey != key) {
      _lastIdsKey = key;
      _profilesFuture = MatchService().fetchUsersByIds(ids);
    }
    return _profilesFuture!;
  }

  Future<void> _unblockUser(String uid, String name) async {
    final bool confirm = await showLiquidGlassConfirmModal(
      context,
      title: 'Unblock $name?',
      message: 'They will appear again in your match feeds and group chats.',
      confirmLabel: 'Unblock',
      icon: Icons.lock_open_rounded,
      tone: ConfirmTone.warning,
    );
    if (!confirm || !mounted) return;

    try {
      await MatchService().unblockUser(uid);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Unblocked $name.'),
            backgroundColor: AppTheme.accentDeep,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not unblock user: $e'),
            backgroundColor: AppTheme.danger,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color subColor = isDark ? Colors.white70 : const Color(0xFF475569);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('Blocked Users')),
      body: LiquidGlassBackground(
        child: SafeArea(
          child: _userStream == null
              ? const Center(child: Text('Please log in first.'))
              : StreamBuilder<DocumentSnapshot>(
                  stream: _userStream,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return StreamErrorState(
                        message: 'Could not load blocked users.',
                        onRetry: () => setState(() {
                          _userStream = _createUserStream();
                        }),
                      );
                    }
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    final data =
                        (snapshot.data?.data() as Map<String, dynamic>?) ?? {};
                    final blockedIds = ((data['blockedUserIds'] as List?) ??
                            const [])
                        .map((e) => e.toString())
                        .where((e) => e.isNotEmpty)
                        .toList();

                    if (blockedIds.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: LiquidGlassCard(
                            borderRadius: 24,
                            padding: const EdgeInsets.all(28),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.verified_user_outlined,
                                  size: 56,
                                  color: AppTheme.accent,
                                ),
                                const SizedBox(height: 14),
                                Text(
                                  'No Blocked Users',
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: textColor,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Players you block will not appear in your feed or match chats.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: subColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }

                    return FutureBuilder<
                        List<QueryDocumentSnapshot<Map<String, dynamic>>>>(
                      future: _getProfilesFuture(blockedIds),
                      builder: (context, usersSnap) {
                        if (usersSnap.connectionState ==
                            ConnectionState.waiting) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }

                        final docsById = {
                          for (final d in (usersSnap.data ?? const []))
                            d.id: d.data(),
                        };

                        return ListView.separated(
                          padding: const EdgeInsets.fromLTRB(18, 12, 18, 32),
                          itemCount: blockedIds.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final uid = blockedIds[index];
                            final profile = docsById[uid];
                            final name =
                                (profile?['name'] ?? 'Deleted User').toString();
                            final bio = (profile?['bio'] ?? 'Blocked player')
                                .toString();
                            final photoUrl =
                                (profile?['photoUrl'] ?? '').toString();

                            return LiquidGlassCard(
                              borderRadius: 20,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              onTap: profile == null
                                  ? null
                                  : () {
                                      Navigator.push(
                                        context,
                                        FancyRoute(
                                          page: UserProfileView(userId: uid),
                                        ),
                                      );
                                    },
                              child: Row(
                                children: [
                                  UserAvatar(
                                    photoUrl: photoUrl,
                                    size: 46,
                                    fallbackInitial: name.isNotEmpty
                                        ? name[0].toUpperCase()
                                        : '?',
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w700,
                                            color: textColor,
                                          ),
                                        ),
                                        Text(
                                          bio,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: subColor,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  TextButton(
                                    onPressed: () => _unblockUser(uid, name),
                                    style: TextButton.styleFrom(
                                      foregroundColor: AppTheme.danger,
                                      backgroundColor: AppTheme.danger
                                          .withValues(alpha: 0.1),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                    child: const Text(
                                      'Unblock',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        );
                      },
                    );
                  },
                ),
        ),
      ),
    );
  }
}

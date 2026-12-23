// File: lib/features/profile/screens/user_profile_view.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:sportmatch_umt/features/matches/widgets/match_card.dart';
import 'package:sportmatch_umt/core/models/match_model.dart';
import 'package:sportmatch_umt/features/matches/services/match_service.dart';
import 'package:sportmatch_umt/core/services/user_profile_cache.dart';
import 'package:sportmatch_umt/core/theme/app_theme.dart';
import 'package:sportmatch_umt/core/widgets/liquid_glass.dart';
import 'package:sportmatch_umt/core/widgets/liquid_glass_confirm_dialog.dart';
import 'package:sportmatch_umt/core/widgets/stream_error_state.dart';
import 'package:sportmatch_umt/core/widgets/user_avatar.dart';

class UserProfileView extends StatefulWidget {
  final String userId;

  const UserProfileView({super.key, required this.userId});

  @override
  State<UserProfileView> createState() => _UserProfileViewState();
}

class _UserProfileViewState extends State<UserProfileView> {
  final String _currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
  bool _isBlocked = false;

  late Stream<DocumentSnapshot> _userStream = _createUserStream();
  late Stream<QuerySnapshot> _matchesStream = _createMatchesStream();
  late Stream<QuerySnapshot> _kudosStream = _createKudosStream();

  Stream<DocumentSnapshot> _createUserStream() => FirebaseFirestore.instance
      .collection('users')
      .doc(widget.userId)
      .snapshots();

  Stream<QuerySnapshot> _createMatchesStream() => FirebaseFirestore.instance
      .collection('matches')
      .where('joinedUserIds', arrayContains: widget.userId)
      .snapshots();

  Stream<QuerySnapshot> _createKudosStream() => FirebaseFirestore.instance
      .collection('kudos')
      .where('targetUserId', isEqualTo: widget.userId)
      .snapshots();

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
    final bool willBlock = !_isBlocked;
    final bool confirm = await showLiquidGlassConfirmModal(
      context,
      title: willBlock ? 'Block Player?' : 'Unblock Player?',
      message: willBlock
          ? 'Matches hosted by this player and their chat messages will be hidden from you.'
          : 'This player will reappear in your match feeds and group chats.',
      confirmLabel: willBlock ? 'Block' : 'Unblock',
      icon: willBlock ? Icons.block_rounded : Icons.lock_open_rounded,
      tone: willBlock ? ConfirmTone.danger : ConfirmTone.warning,
    );
    if (!confirm || !mounted) return;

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
            onPressed: () =>
                Navigator.pop(context, 'Fake or impersonation account'),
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
            stream: _userStream,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return StreamErrorState(
                  message: 'Could not load player profile.',
                  onRetry: () => setState(() {
                    _userStream = _createUserStream();
                    _matchesStream = _createMatchesStream();
                    _kudosStream = _createKudosStream();
                  }),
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
              final String rawBio = (userData['bio'] ?? '').toString().trim();
              final String bio = (rawBio.isEmpty ||
                      rawBio.toLowerCase() == 'umt student')
                  ? 'Ready to play!'
                  : rawBio;
              final String photoUrl = (userData['photoUrl'] ?? '').toString();
              UserProfileCache.update(
                widget.userId,
                name: name,
                photoUrl: photoUrl,
              );
              final String gender =
                  (userData['gender'] ?? '').toString().trim();
              final String skillLevel =
                  (userData['skillLevel'] ?? '').toString().trim();
              final String homeCity =
                  (userData['homeCity'] ?? '').toString().trim();
              final String phone =
                  (userData['phone'] ?? '').toString().trim();
              final List<String> favoriteSports =
                  userData['favoriteSports'] is List
                      ? List<String>.from(userData['favoriteSports'] as List)
                      : const [];
              final Timestamp? createdAtTs = userData['createdAt'] as Timestamp?;
              final String memberSince = createdAtTs != null
                  ? DateFormat('MMM yyyy').format(createdAtTs.toDate())
                  : '';

              // Privacy preferences (defaults keep profile helpful while phone is opt-in)
              final bool showPhone =
                  isSelf || userData['showPhoneOnProfile'] == true;
              final bool showStats =
                  isSelf || userData['showStatsOnProfile'] != false;
              final bool showLocation =
                  isSelf || userData['showLocationOnProfile'] != false;
              final bool showUpcomingGames =
                  isSelf || userData['showUpcomingGamesOnProfile'] != false;

              final List<String> heroMeta = [
                if (skillLevel.isNotEmpty) skillLevel,
                if (showLocation && homeCity.isNotEmpty) homeCity,
                if (memberSince.isNotEmpty) 'Member since $memberSince',
              ];

              final List<Widget> detailsRows = [];
              if (gender.isNotEmpty) {
                detailsRows.add(
                  _buildDetailRow(
                    context,
                    icon: Icons.wc_rounded,
                    iconColor: isDarkMode ? AppTheme.accent : AppTheme.accentDeep,
                    label: 'Gender',
                    value: gender,
                  ),
                );
              }
              if (skillLevel.isNotEmpty) {
                detailsRows.add(
                  _buildDetailRow(
                    context,
                    icon: Icons.trending_up_rounded,
                    iconColor:
                        isDarkMode ? AppTheme.primaryDarkMode : AppTheme.primary,
                    label: 'Typical Skill Level',
                    value: skillLevel,
                  ),
                );
              }
              if (showLocation && homeCity.isNotEmpty) {
                detailsRows.add(
                  _buildDetailRow(
                    context,
                    icon: Icons.location_city_rounded,
                    iconColor: AppTheme.accent,
                    label: 'Home Area',
                    value: homeCity,
                  ),
                );
              }
              if (memberSince.isNotEmpty) {
                detailsRows.add(
                  _buildDetailRow(
                    context,
                    icon: Icons.calendar_today_rounded,
                    iconColor:
                        isDarkMode ? AppTheme.primaryDarkMode : AppTheme.primary,
                    label: 'Member Since',
                    value: memberSince,
                  ),
                );
              }
              if (showPhone && phone.isNotEmpty) {
                detailsRows.add(
                  _buildDetailRow(
                    context,
                    icon: Icons.phone_rounded,
                    iconColor: AppTheme.success,
                    label: 'Phone',
                    value: phone,
                    onCopy: () {
                      Clipboard.setData(ClipboardData(text: phone));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Phone number copied to clipboard'),
                        ),
                      );
                    },
                  ),
                );
              }

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 36),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Hero Profile Card
                    LiquidGlassCard(
                      borderRadius: 28,
                      padding: const EdgeInsets.all(20),
                      child: Row(
                        children: [
                          UserAvatar(
                            photoUrl: photoUrl,
                            size: 74,
                            borderColor: AppTheme.accent,
                            borderWidth: 2.5,
                          ),
                          const SizedBox(width: 16),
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
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13.5,
                                    color: subColor,
                                  ),
                                ),
                                if (heroMeta.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    heroMeta.join(' • '),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: subColor.withValues(alpha: 0.78),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (showStats || showUpcomingGames) ...[
                      StreamBuilder<QuerySnapshot>(
                        stream: _matchesStream,
                        builder: (context, matchSnap) {
                          final bool hasError = matchSnap.hasError;
                          final docs = matchSnap.data?.docs ?? const [];
                          final int played = docs.length;
                          final int hosted = docs.where((d) {
                            final data = d.data() as Map<String, dynamic>?;
                            return data?['hostId'] == widget.userId;
                          }).length;

                          final List<MatchModel> upcomingHosted = [];
                          if (showUpcomingGames && !hasError) {
                            for (final doc in docs) {
                              try {
                                final m = MatchModel.fromFirestore(doc);
                                if (m.hostId == widget.userId &&
                                    !m.isEnded &&
                                    !m.isPrivate) {
                                  upcomingHosted.add(m);
                                }
                              } catch (_) {}
                            }
                            upcomingHosted.sort(
                              (a, b) =>
                                  (a.effectiveDateTime ?? DateTime(2099))
                                      .compareTo(
                                b.effectiveDateTime ?? DateTime(2099),
                              ),
                            );
                          }

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (showStats) ...[
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    Expanded(
                                      child: _buildStatCard(
                                        context,
                                        Icons.sports_score_rounded,
                                        hasError ? '-' : '$played',
                                        'Joined',
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: _buildStatCard(
                                        context,
                                        Icons.star_rounded,
                                        hasError ? '-' : '$hosted',
                                        'Hosted',
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: StreamBuilder<QuerySnapshot>(
                                        stream: _kudosStream,
                                        builder: (context, kudosSnap) {
                                          final kudosCount = kudosSnap.hasError
                                              ? '-'
                                              : '${kudosSnap.data?.docs.length ?? 0}';
                                          return _buildStatCard(
                                            context,
                                            Icons.thumb_up_alt_rounded,
                                            kudosCount,
                                            'Kudos',
                                          );
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                              if (favoriteSports.isNotEmpty) ...[
                                const SizedBox(height: 14),
                                _buildFavoriteSportsCard(
                                  favoriteSports,
                                  isDarkMode,
                                  subColor,
                                ),
                              ],
                              if (detailsRows.isNotEmpty) ...[
                                const SizedBox(height: 14),
                                _buildDetailsCard(detailsRows),
                              ],
                              if (showUpcomingGames &&
                                  upcomingHosted.isNotEmpty) ...[
                                const SizedBox(height: 20),
                                Text(
                                  'Upcoming Hosted Games',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: textColor,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                ...upcomingHosted.take(5).map(
                                      (m) => MatchCard(
                                        match: m,
                                        heroScope: 'user_profile_${widget.userId}',
                                      ),
                                    ),
                              ],
                            ],
                          );
                        },
                      ),
                    ] else ...[
                      if (favoriteSports.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        _buildFavoriteSportsCard(
                          favoriteSports,
                          isDarkMode,
                          subColor,
                        ),
                      ],
                      if (detailsRows.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        _buildDetailsCard(detailsRows),
                      ],
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildFavoriteSportsCard(
    List<String> favoriteSports,
    bool isDarkMode,
    Color subColor,
  ) {
    return SizedBox(
      width: double.infinity,
      child: LiquidGlassCard(
        borderRadius: 22,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Favorite Sports',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: subColor,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: favoriteSports
                  .map(
                    (s) => Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.accent.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        s,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: isDarkMode
                              ? AppTheme.accent
                              : AppTheme.accentDeep,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailsCard(List<Widget> rows) {
    final List<Widget> spaced = [];
    for (int i = 0; i < rows.length; i++) {
      spaced.add(rows[i]);
      if (i < rows.length - 1) {
        spaced.add(
          Divider(height: 1, color: Colors.grey.withValues(alpha: 0.18)),
        );
      }
    }
    return LiquidGlassCard(
      borderRadius: 22,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Column(children: spaced),
    );
  }

  Widget _buildDetailRow(
    BuildContext context, {
    required IconData icon,
    required Color iconColor,
    required String label,
    required String value,
    VoidCallback? onCopy,
  }) {
    final bool isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final Color textColor = isDarkMode ? Colors.white : const Color(0xFF0F172A);
    final Color subColor = isDarkMode ? Colors.white70 : const Color(0xFF475569);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, size: 19, color: iconColor),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(fontSize: 11.5, color: subColor)),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: textColor,
                  ),
                ),
              ],
            ),
          ),
          if (onCopy != null)
            IconButton(
              tooltip: 'Copy',
              icon: Icon(Icons.copy_rounded, size: 18, color: subColor),
              onPressed: onCopy,
            ),
        ],
      ),
    );
  }

  Widget _buildStatCard(
    BuildContext context,
    IconData icon,
    String value,
    String label,
  ) {
    final bool isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final Color textColor = isDarkMode ? Colors.white : const Color(0xFF0F172A);
    final Color subColor = isDarkMode ? Colors.white70 : const Color(0xFF475569);

    return LiquidGlassCard(
      borderRadius: 18,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      child: Column(
        children: [
          Icon(
            icon,
            color: isDarkMode ? AppTheme.accent : AppTheme.primary,
            size: 20,
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: textColor,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: subColor,
            ),
          ),
        ],
      ),
    );
  }
}

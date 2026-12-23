// File: lib/features/profile/screens/profile_screen.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:sportmatch_umt/features/auth/services/auth_service.dart';
import 'package:sportmatch_umt/features/profile/screens/edit_profile_screen.dart';
import 'package:sportmatch_umt/core/routing/fancy_route.dart';
import 'package:sportmatch_umt/features/profile/screens/feedback_screen.dart';
import 'package:sportmatch_umt/features/auth/screens/login_screen.dart';
import 'package:sportmatch_umt/features/profile/screens/settings_screens.dart';
import 'package:sportmatch_umt/core/theme/app_theme.dart';
import 'package:sportmatch_umt/core/widgets/liquid_glass.dart';
import 'package:sportmatch_umt/core/widgets/liquid_glass_confirm_dialog.dart';
import 'package:sportmatch_umt/core/widgets/user_avatar.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with AutomaticKeepAliveClientMixin {
  late final String _currentUserId =
      FirebaseAuth.instance.currentUser?.uid ?? '';
  late Stream<DocumentSnapshot>? _userStream = _createUserStream();
  late Stream<QuerySnapshot>? _myMatchesStream = _createMyMatchesStream();
  bool _migratedLegacyBio = false;

  Stream<DocumentSnapshot>? _createUserStream() {
    if (_currentUserId.isEmpty) return null;
    return FirebaseFirestore.instance
        .collection('users')
        .doc(_currentUserId)
        .snapshots();
  }

  Stream<QuerySnapshot>? _createMyMatchesStream() {
    if (_currentUserId.isEmpty) return null;
    return FirebaseFirestore.instance
        .collection('matches')
        .where('joinedUserIds', arrayContains: _currentUserId)
        .snapshots();
  }

  @override
  bool get wantKeepAlive => true;

  Future<void> _migrateLegacyBioIfNeeded() async {
    if (_migratedLegacyBio || _currentUserId.isEmpty) return;
    _migratedLegacyBio = true;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(_currentUserId)
          .set({'bio': 'Ready to play!'}, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Legacy bio migration skipped: $e');
    }
  }

  Future<void> _restoreMissingProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'name': (user.displayName ?? '').trim().isNotEmpty
            ? user.displayName!.trim()
            : 'Player',
        'email': user.email ?? '',
        'bio': 'Ready to play!',
        'photoUrl': user.photoURL ?? '',
        'phone': '',
        'gender': '',
        'skillLevel': '',
        'homeCity': '',
        'blockedUserIds': [],
        'createdAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not restore profile: $e'),
            backgroundColor: AppTheme.danger,
          ),
        );
      }
    }
  }

  Future<void> _resendVerification() async {
    try {
      await FirebaseAuth.instance.currentUser?.reload();
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser?.emailVerified == true) {
        if (_currentUserId.isNotEmpty && currentUser?.email != null) {
          await FirebaseFirestore.instance
              .collection('users')
              .doc(_currentUserId)
              .set({'email': currentUser!.email}, SetOptions(merge: true));
        }
        if (!mounted) return;
        setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Email is now verified!'),
            backgroundColor: AppTheme.accentDeep,
          ),
        );
        return;
      }
    } catch (_) {}

    final err = await AuthService().resendEmailVerification();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(err ?? 'Verification email sent! Check your inbox.'),
        backgroundColor: err == null ? AppTheme.accentDeep : AppTheme.danger,
      ),
    );
  }

  Widget _buildProfileFallback(
    BuildContext context, {
    required String title,
    required String subtitle,
    required bool canRestore,
  }) {
    final bool isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final Color textColor = isDarkMode ? Colors.white : const Color(0xFF0F172A);
    final Color subColor = isDarkMode ? Colors.white70 : const Color(0xFF475569);

    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: LiquidGlassCard(
            borderRadius: 24,
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.person_off_rounded, size: 54, color: subColor),
                const SizedBox(height: 12),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: textColor,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13.5, color: subColor),
                ),
                const SizedBox(height: 18),
                if (canRestore)
                  LiquidGlassButton(
                    label: 'Restore Profile',
                    icon: Icons.refresh_rounded,
                    onPressed: _restoreMissingProfile,
                  )
                else
                  LiquidGlassButton(
                    label: 'Retry',
                    icon: Icons.refresh_rounded,
                    onPressed: () => setState(() {
                      _userStream = _createUserStream();
                      _myMatchesStream = _createMyMatchesStream();
                    }),
                  ),
                const SizedBox(height: 12),
                TextButton.icon(
                  onPressed: () async {
                    final confirm = await showLiquidGlassConfirmModal(
                      context,
                      title: 'Log Out?',
                      message: 'Are you sure you want to log out?',
                      confirmLabel: 'Log Out',
                      icon: Icons.logout_rounded,
                      tone: ConfirmTone.danger,
                    );
                    if (!confirm || !context.mounted) return;
                    await AuthService().signOut();
                    if (context.mounted) {
                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(
                          builder: (context) => const LoginScreen(),
                        ),
                        (route) => false,
                      );
                    }
                  },
                  icon: const Icon(Icons.logout_rounded, color: AppTheme.danger),
                  label: const Text(
                    'Log Out',
                    style: TextStyle(
                      color: AppTheme.danger,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_currentUserId.isEmpty || _userStream == null) {
      return const Scaffold(body: Center(child: Text('Please login first')));
    }

    final bool isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final Color textColor = isDarkMode ? Colors.white : const Color(0xFF0F172A);
    final Color subColor = isDarkMode ? Colors.white70 : const Color(0xFF475569);

    return Scaffold(
      body: LiquidGlassBackground(
        child: StreamBuilder<DocumentSnapshot>(
          stream: _userStream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _buildProfileFallback(
                context,
                title: 'Could Not Load Profile',
                subtitle: 'Check your connection and try again, or log out.',
                canRestore: false,
              );
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (!snapshot.hasData || !snapshot.data!.exists) {
              return _buildProfileFallback(
                context,
                title: 'Profile Not Found',
                subtitle:
                    'Your profile record is missing. Tap below to restore it.',
                canRestore: true,
              );
            }

            final userData =
                (snapshot.data!.data() as Map<String, dynamic>?) ?? {};
            final String name = (userData['name'] ?? 'Player').toString();
            final String email = (userData['email'] ?? '').toString();
            final String rawPhone = (userData['phone'] ?? '').toString().trim();
            final String rawBio = (userData['bio'] ?? '').toString().trim();
            final bool isLegacyBio = rawBio.toLowerCase() == 'umt student';
            if (isLegacyBio && !_migratedLegacyBio && _currentUserId.isNotEmpty) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) _migrateLegacyBioIfNeeded();
              });
            }
            final String bio =
                (rawBio.isEmpty || isLegacyBio) ? 'Ready to play!' : rawBio;
            final String photoUrl = (userData['photoUrl'] ?? '').toString();
            final String gender = (userData['gender'] ?? '').toString().trim();
            final String skillLevel =
                (userData['skillLevel'] ?? '').toString().trim();
            final String homeCity =
                (userData['homeCity'] ?? '').toString().trim();
            final List<String> favoriteSports =
                userData['favoriteSports'] is List
                    ? List<String>.from(userData['favoriteSports'] as List)
                    : const [];
            final int blockedCount =
                ((userData['blockedUserIds'] as List?) ?? const []).length;
            final bool isEmailVerified =
                FirebaseAuth.instance.currentUser?.emailVerified == true;

            void openEditProfile() {
              Navigator.push(
                context,
                FancyRoute(
                  page: EditProfileScreen(
                    currentName: name,
                    currentPhone: rawPhone,
                    currentBio: bio,
                    currentPhotoUrl: photoUrl,
                    currentEmail: email,
                    currentGender: gender,
                    currentSkillLevel: skillLevel,
                    currentHomeCity: homeCity,
                    currentFavoriteSports: favoriteSports,
                  ),
                ),
              );
            }

            return SafeArea(
              bottom: false,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 130),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'My Profile',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.6,
                        color: textColor,
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Profile Hero Glass Card
                    LiquidGlassCard(
                      borderRadius: 28,
                      padding: const EdgeInsets.all(20),
                      onTap: openEditProfile,
                      child: Row(
                        children: [
                          UserAvatar(
                            photoUrl: photoUrl,
                            size: 72,
                            borderColor: AppTheme.accent,
                            borderWidth: 2.5,
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.w800,
                                          color: textColor,
                                        ),
                                      ),
                                    ),
                                    if (isEmailVerified) ...[
                                      const SizedBox(width: 6),
                                      const Tooltip(
                                        message: 'Verified Email',
                                        child: Icon(
                                          Icons.verified_rounded,
                                          size: 18,
                                          color: AppTheme.accent,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  bio,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13.5,
                                    color: subColor,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  [
                                    if (skillLevel.isNotEmpty) skillLevel,
                                    if (homeCity.isNotEmpty) homeCity,
                                    if (skillLevel.isEmpty && homeCity.isEmpty)
                                      email,
                                  ].join(' • '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: subColor.withValues(alpha: 0.78),
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppTheme.accent.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.edit_outlined,
                              color: AppTheme.accentDeep,
                              size: 20,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),

                    // Player Stats Row
                    StreamBuilder<QuerySnapshot>(
                      stream: _myMatchesStream,
                      builder: (context, matchSnap) {
                        final bool hasError = matchSnap.hasError;
                        final docs = matchSnap.data?.docs ?? const [];
                        final int played = docs.length;
                        final int hosted = docs.where((d) {
                          final data = d.data() as Map<String, dynamic>?;
                          return data?['hostId'] == _currentUserId;
                        }).length;

                        return Row(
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
                                stream: FirebaseFirestore.instance
                                    .collection('kudos')
                                    .where(
                                      'targetUserId',
                                      isEqualTo: _currentUserId,
                                    )
                                    .snapshots(),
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
                        );
                      },
                    ),

                    if (favoriteSports.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      SizedBox(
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
                                          color: AppTheme.accent
                                              .withValues(alpha: 0.16),
                                          borderRadius:
                                              BorderRadius.circular(14),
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
                      ),
                    ],

                    if (gender.isEmpty) ...[
                      const SizedBox(height: 14),
                      LiquidGlassCard(
                        borderRadius: 22,
                        padding: const EdgeInsets.all(14),
                        tintColor: AppTheme.warning,
                        onTap: openEditProfile,
                        child: const Row(
                          children: [
                            Icon(
                              Icons.warning_amber_rounded,
                              color: AppTheme.warning,
                            ),
                            SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Gender required: Tap here to set your gender in Edit Profile before hosting or joining matches.',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Icon(Icons.chevron_right_rounded),
                          ],
                        ),
                      ),
                    ],

                    if (!isEmailVerified) ...[
                      const SizedBox(height: 14),
                      LiquidGlassCard(
                        borderRadius: 18,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        tintColor: AppTheme.warning,
                        onTap: _resendVerification,
                        child: Row(
                          children: [
                            const Icon(
                              Icons.mark_email_unread_outlined,
                              color: AppTheme.warning,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'Email not verified — tap to resend link',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                  color: textColor,
                                ),
                              ),
                            ),
                            const Icon(
                              Icons.send_rounded,
                              size: 18,
                              color: AppTheme.warning,
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 16),

                    // Clean Page -> Subpage Categories
                    LiquidGlassCard(
                      borderRadius: 22,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      child: Column(
                        children: [
                          _buildCategoryTile(
                            context,
                            icon: Icons.manage_accounts_outlined,
                            iconColor: isDarkMode
                                ? AppTheme.primaryDarkMode
                                : AppTheme.primary,
                            title: 'Account & Security',
                            subtitle: 'Profile, password, sign-in & delete',
                            onTap: () {
                              Navigator.push(
                                context,
                                FancyRoute(
                                  page: const AccountSettingsScreen(),
                                ),
                              );
                            },
                          ),
                          Divider(
                            height: 1,
                            color: Colors.grey.withValues(alpha: 0.16),
                          ),
                          _buildCategoryTile(
                            context,
                            icon: Icons.tune_rounded,
                            iconColor: AppTheme.accent,
                            title: 'Preferences & Alerts',
                            subtitle: 'Theme, discovery defaults, reminders',
                            onTap: () {
                              Navigator.push(
                                context,
                                FancyRoute(
                                  page: const PreferencesSettingsScreen(),
                                ),
                              );
                            },
                          ),
                          Divider(
                            height: 1,
                            color: Colors.grey.withValues(alpha: 0.16),
                          ),
                          _buildCategoryTile(
                            context,
                            icon: Icons.shield_outlined,
                            iconColor: AppTheme.warning,
                            title: 'Safety & Privacy',
                            subtitle: blockedCount > 0
                                ? '$blockedCount blocked • profile privacy & legal'
                                : 'Blocked users, profile privacy & legal',
                            onTap: () {
                              Navigator.push(
                                context,
                                FancyRoute(
                                  page: const SafetyPrivacyScreen(),
                                ),
                              );
                            },
                          ),
                          Divider(
                            height: 1,
                            color: Colors.grey.withValues(alpha: 0.16),
                          ),
                          _buildCategoryTile(
                            context,
                            icon: Icons.feedback_outlined,
                            iconColor: isDarkMode
                                ? AppTheme.accent
                                : AppTheme.accentDeep,
                            title: 'Feedback & Reports',
                            subtitle: 'Report bugs, suggest features or issues',
                            onTap: () {
                              Navigator.push(
                                context,
                                FancyRoute(page: const FeedbackScreen()),
                              );
                            },
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    LiquidGlassCard(
                      borderRadius: 20,
                      tintColor: AppTheme.danger,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      onTap: () async {
                        final bool confirm =
                            await showLiquidGlassConfirmModal(
                          context,
                          title: 'Log Out?',
                          message:
                              'Are you sure you want to log out of your SportMatch account?',
                          confirmLabel: 'Log Out',
                          icon: Icons.logout_rounded,
                          tone: ConfirmTone.danger,
                        );
                        if (!confirm || !context.mounted) return;
                        await AuthService().signOut();
                        if (context.mounted) {
                          Navigator.of(context).pushAndRemoveUntil(
                            MaterialPageRoute(
                              builder: (context) => const LoginScreen(),
                            ),
                            (route) => false,
                          );
                        }
                      },
                      child: const ListTile(
                        contentPadding: EdgeInsets.symmetric(horizontal: 4),
                        leading: Icon(
                          Icons.logout_rounded,
                          color: AppTheme.danger,
                        ),
                        title: Text(
                          'Log Out',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: AppTheme.danger,
                          ),
                        ),
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          color: AppTheme.danger,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildCategoryTile(
    BuildContext context, {
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final bool isDarkMode = Theme.of(context).brightness == Brightness.dark;
    final Color textColor = isDarkMode ? Colors.white : const Color(0xFF0F172A);
    final Color subColor = isDarkMode ? Colors.white70 : const Color(0xFF475569);

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      leading: Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: iconColor.withValues(alpha: 0.13),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: iconColor, size: 20),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 15,
          color: textColor,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(fontSize: 12, color: subColor),
      ),
      trailing: Icon(Icons.chevron_right_rounded, color: subColor),
      onTap: onTap,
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

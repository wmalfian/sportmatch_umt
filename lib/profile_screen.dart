// File: lib/profile_screen.dart
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'auth_service.dart';
import 'legal_screen.dart';
import 'login_screen.dart';
import 'edit_profile_screen.dart';
import 'fancy_route.dart';
import 'main.dart';
import 'theme/app_theme.dart';
import 'widgets/liquid_glass.dart';
import 'widgets/user_avatar.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen>
    with AutomaticKeepAliveClientMixin {
  late final String _currentUserId =
      FirebaseAuth.instance.currentUser?.uid ?? '';
  late final Stream<DocumentSnapshot>? _userStream = _currentUserId.isEmpty
      ? null
      : FirebaseFirestore.instance
          .collection('users')
          .doc(_currentUserId)
          .snapshots();
  late final Stream<QuerySnapshot>? _myMatchesStream = _currentUserId.isEmpty
      ? null
      : FirebaseFirestore.instance
          .collection('matches')
          .where('joinedUserIds', arrayContains: _currentUserId)
          .snapshots();

  @override
  bool get wantKeepAlive => true;

  Future<void> _restoreMissingProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'uid': user.uid,
        'email': user.email ?? '',
        'name': user.displayName?.isNotEmpty == true
            ? user.displayName
            : 'Player',
        'phone': '',
        'bio': 'Ready to play!',
        'photoUrl': user.photoURL ?? '',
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

  Widget _buildProfileFallback(
    BuildContext context, {
    required String title,
    required String subtitle,
    required bool canRestore,
  }) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color subColor = isDark ? Colors.white70 : const Color(0xFF475569);

    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: LiquidGlassCard(
            borderRadius: 26,
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.person_search_rounded,
                  size: 52,
                  color: AppTheme.primary,
                ),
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
                    onPressed: () => setState(() {}),
                  ),
                const SizedBox(height: 12),
                TextButton.icon(
                  onPressed: () async {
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

  Future<void> _resendVerification() async {
    try {
      await FirebaseAuth.instance.currentUser?.reload();
      if (FirebaseAuth.instance.currentUser?.emailVerified == true) {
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
        content: Text(
          err ?? 'Verification email sent! Check your inbox.',
        ),
        backgroundColor: err == null ? AppTheme.accentDeep : AppTheme.danger,
      ),
    );
  }

  Future<void> _confirmDeleteAccount() async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Account?'),
        content: const Text(
          'This permanently deletes your profile and account. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete Forever'),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    final err = await AuthService().deleteAccount();
    if (!mounted) return;
    Navigator.of(context, rootNavigator: true).pop();
    if (err == null) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (context) => const LoginScreen()),
        (route) => false,
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err), backgroundColor: AppTheme.danger),
      );
    }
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
            final String phone =
                rawPhone.isEmpty ? 'No phone set' : rawPhone;
            final String bio = (userData['bio'] ?? 'Sports Enthusiast').toString();
            final String photoUrl = (userData['photoUrl'] ?? '').toString();
            final String gender = (userData['gender'] ?? '').toString().trim();
            final List<String> favoriteSports =
                userData['favoriteSports'] is List
                    ? List<String>.from(userData['favoriteSports'] as List)
                    : const [];
            final bool isEmailVerified =
                FirebaseAuth.instance.currentUser?.emailVerified == true;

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
                      onTap: () {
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
                              currentFavoriteSports: favoriteSports,
                            ),
                          ),
                        );
                      },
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
                                const SizedBox(height: 2),
                                Text(
                                  email,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: subColor.withValues(alpha: 0.75),
                                    fontSize: 12,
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
                                    .where('targetUserId',
                                        isEqualTo: _currentUserId)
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
                      LiquidGlassCard(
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
                    ],

                    const SizedBox(height: 14),

                    if (gender.isEmpty) ...[
                      LiquidGlassCard(
                        borderRadius: 22,
                        padding: const EdgeInsets.all(14),
                        tintColor: AppTheme.warning,
                        onTap: () {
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
                                currentFavoriteSports: favoriteSports,
                              ),
                            ),
                          );
                        },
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
                      const SizedBox(height: 14),
                    ],

                    // Grouped Account Details Card
                    LiquidGlassCard(
                      borderRadius: 22,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(9),
                                  decoration: BoxDecoration(
                                    color:
                                        AppTheme.accent.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    Icons.wc_rounded,
                                    size: 20,
                                    color: isDarkMode
                                        ? AppTheme.accent
                                        : AppTheme.accentDeep,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Gender',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: subColor,
                                      ),
                                    ),
                                    Text(
                                      gender.isEmpty
                                          ? 'Not set (Required)'
                                          : gender,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: gender.isEmpty
                                            ? AppTheme.warning
                                            : textColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Divider(
                            height: 1,
                            color: Colors.grey.withValues(alpha: 0.18),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(9),
                                  decoration: BoxDecoration(
                                    color: AppTheme.primary
                                        .withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    Icons.phone_rounded,
                                    size: 20,
                                    color: isDarkMode
                                        ? AppTheme.primaryDarkMode
                                        : AppTheme.primary,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Phone',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: subColor,
                                      ),
                                    ),
                                    Text(
                                      phone,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w700,
                                        color: textColor,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 14),

                    // Email Verification Banner (if not verified yet)
                    if (FirebaseAuth.instance.currentUser?.emailVerified ==
                        false) ...[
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
                      const SizedBox(height: 14),
                    ],

                    // Grouped Settings & Account Card
                    LiquidGlassCard(
                      borderRadius: 20,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      child: Column(
                        children: [
                          SwitchListTile(
                            contentPadding:
                                const EdgeInsets.symmetric(horizontal: 4),
                            title: Text(
                              'Dark Mode',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: textColor,
                              ),
                            ),
                            secondary: Icon(
                              Icons.dark_mode_outlined,
                              color: textColor,
                            ),
                            activeThumbColor: AppTheme.accent,
                            value: SportMatchApp.themeNotifier.value ==
                                ThemeMode.dark,
                            onChanged: (bool isDark) {
                              SportMatchApp.themeNotifier.value =
                                  isDark ? ThemeMode.dark : ThemeMode.light;
                            },
                          ),
                          Divider(
                            height: 1,
                            color: Colors.grey.withValues(alpha: 0.16),
                          ),
                          ListTile(
                            contentPadding:
                                const EdgeInsets.symmetric(horizontal: 4),
                            leading: Icon(
                              Icons.privacy_tip_outlined,
                              color: textColor,
                            ),
                            title: Text(
                              'Privacy & Terms',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: textColor,
                              ),
                            ),
                            trailing: Icon(
                              Icons.chevron_right_rounded,
                              color: subColor,
                            ),
                            onTap: () {
                              Navigator.push(
                                context,
                                FancyRoute(page: const LegalScreen()),
                              );
                            },
                          ),
                          Divider(
                            height: 1,
                            color: Colors.grey.withValues(alpha: 0.16),
                          ),
                          ListTile(
                            contentPadding:
                                const EdgeInsets.symmetric(horizontal: 4),
                            leading: const Icon(
                              Icons.logout_rounded,
                              color: AppTheme.danger,
                            ),
                            title: Text(
                              'Log out',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: textColor,
                              ),
                            ),
                            trailing: Icon(
                              Icons.chevron_right_rounded,
                              color: subColor,
                            ),
                            onTap: () {
                              showDialog(
                                context: context,
                                builder: (context) => AlertDialog(
                                  title: const Text('Log Out'),
                                  content: const Text(
                                    'Are you sure you want to log out?',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(context),
                                      child: const Text('Cancel'),
                                    ),
                                    ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppTheme.danger,
                                        foregroundColor: Colors.white,
                                      ),
                                      onPressed: () async {
                                        Navigator.pop(context);
                                        await AuthService().signOut();
                                        if (context.mounted) {
                                          Navigator.of(context)
                                              .pushAndRemoveUntil(
                                            MaterialPageRoute(
                                              builder: (context) =>
                                                  const LoginScreen(),
                                            ),
                                            (route) => false,
                                          );
                                        }
                                      },
                                      child: const Text('Log Out'),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                          Divider(
                            height: 1,
                            color: Colors.grey.withValues(alpha: 0.16),
                          ),
                          ListTile(
                            contentPadding:
                                const EdgeInsets.symmetric(horizontal: 4),
                            leading: const Icon(
                              Icons.delete_outline_rounded,
                              color: AppTheme.danger,
                            ),
                            title: const Text(
                              'Delete Account',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: AppTheme.danger,
                              ),
                            ),
                            trailing: Icon(
                              Icons.chevron_right_rounded,
                              color: subColor,
                            ),
                            onTap: _confirmDeleteAccount,
                          ),
                        ],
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

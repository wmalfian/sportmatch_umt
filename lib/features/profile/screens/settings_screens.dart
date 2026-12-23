import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sportmatch_umt/features/auth/services/auth_service.dart';
import 'package:sportmatch_umt/features/profile/screens/blocked_users_screen.dart';
import 'package:sportmatch_umt/features/profile/screens/edit_profile_screen.dart';
import 'package:sportmatch_umt/core/routing/fancy_route.dart';
import 'package:sportmatch_umt/features/profile/screens/legal_screen.dart';
import 'package:sportmatch_umt/features/auth/screens/login_screen.dart';
import 'package:sportmatch_umt/app/app.dart';
import 'package:sportmatch_umt/core/services/app_preferences.dart';
import 'package:sportmatch_umt/core/services/push_notification_service.dart';
import 'package:sportmatch_umt/core/services/reminder_service.dart';
import 'package:sportmatch_umt/core/theme/app_theme.dart';
import 'package:sportmatch_umt/core/widgets/liquid_glass.dart';
import 'package:sportmatch_umt/core/widgets/liquid_glass_confirm_dialog.dart';
import 'package:sportmatch_umt/core/widgets/liquid_glass_dropdown.dart';

/// Subpage for appearance, discovery defaults, push notifications, and
/// match reminder settings.
class PreferencesSettingsScreen extends StatefulWidget {
  const PreferencesSettingsScreen({super.key});

  @override
  State<PreferencesSettingsScreen> createState() =>
      _PreferencesSettingsScreenState();
}

class _PreferencesSettingsScreenState extends State<PreferencesSettingsScreen> {
  double? _defaultRadiusKm;
  bool _defaultEligibleOnly = false;
  String _defaultSort = 'newest';
  bool _remindersEnabled = true;
  int _reminderLeadMinutes = 60;
  bool _pushEnabled = true;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _loadPrefs();
  }

  Future<void> _loadPrefs() async {
    final radius = await AppPreferences.getDefaultRadiusKm();
    final eligible = await AppPreferences.getDefaultEligibleOnly();
    final sort = await AppPreferences.getDefaultMatchSort();
    final reminders = await AppPreferences.getRemindersEnabled();
    final leadMinutes = await AppPreferences.getReminderLeadMinutes();
    final push = await AppPreferences.getPushEnabled();
    if (!mounted) return;
    setState(() {
      _defaultRadiusKm = radius;
      _defaultEligibleOnly = eligible;
      _defaultSort = sort;
      _remindersEnabled = reminders;
      _reminderLeadMinutes = leadMinutes;
      _pushEnabled = push;
      _loaded = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color subColor = isDark ? Colors.white70 : const Color(0xFF475569);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('Preferences & Alerts')),
      body: LiquidGlassBackground(
        child: SafeArea(
          child: !_loaded
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 36),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _sectionLabel('APPEARANCE', subColor),
                      const SizedBox(height: 8),
                      LiquidGlassCard(
                        borderRadius: 20,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 4,
                        ),
                        child: SwitchListTile(
                          contentPadding:
                              const EdgeInsets.symmetric(horizontal: 4),
                          secondary: Icon(
                            Icons.dark_mode_outlined,
                            color: textColor,
                          ),
                          title: Text(
                            'Dark Mode',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: textColor,
                            ),
                          ),
                          activeThumbColor: AppTheme.accent,
                          value: SportMatchApp.themeNotifier.value ==
                              ThemeMode.dark,
                          onChanged: (bool value) {
                            setState(() {
                              SportMatchApp.themeNotifier.value =
                                  value ? ThemeMode.dark : ThemeMode.light;
                            });
                          },
                        ),
                      ),
                      const SizedBox(height: 20),
                      _sectionLabel('MATCH DISCOVERY DEFAULTS', subColor),
                      const SizedBox(height: 8),
                      LiquidGlassCard(
                        borderRadius: 20,
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            LiquidGlassDropdown<double?>(
                              value: const [null, 5.0, 10.0, 25.0, 50.0]
                                      .contains(_defaultRadiusKm)
                                  ? _defaultRadiusKm
                                  : null,
                              labelText: 'Default Distance Radius',
                              prefixIcon: Icons.radar_rounded,
                              options: const [
                                LiquidGlassDropdownOption<double?>(
                                  value: null,
                                  label: 'Any distance',
                                  subtitle: 'Show matches from all areas',
                                  icon: Icons.public_rounded,
                                ),
                                LiquidGlassDropdownOption<double?>(
                                  value: 5.0,
                                  label: 'Within 5 km',
                                  subtitle: 'Closest courts around you',
                                  icon: Icons.near_me_outlined,
                                ),
                                LiquidGlassDropdownOption<double?>(
                                  value: 10.0,
                                  label: 'Within 10 km',
                                  subtitle: 'Local neighborhood games',
                                  icon: Icons.place_outlined,
                                ),
                                LiquidGlassDropdownOption<double?>(
                                  value: 25.0,
                                  label: 'Within 25 km',
                                  subtitle: 'Wider city coverage',
                                  icon: Icons.map_outlined,
                                ),
                                LiquidGlassDropdownOption<double?>(
                                  value: 50.0,
                                  label: 'Within 50 km',
                                  subtitle: 'Nearby districts and towns',
                                  icon: Icons.explore_outlined,
                                ),
                              ],
                              onChanged: (val) async {
                                setState(() => _defaultRadiusKm = val);
                                await AppPreferences.setDefaultRadiusKm(val);
                              },
                            ),
                            const SizedBox(height: 14),
                            LiquidGlassDropdown<String>(
                              value: const [
                                'newest',
                                'soonest',
                                'nearest',
                              ].contains(_defaultSort)
                                  ? _defaultSort
                                  : 'newest',
                              labelText: 'Default Feed Sorting',
                              prefixIcon: Icons.sort_rounded,
                              options: const [
                                LiquidGlassDropdownOption(
                                  value: 'newest',
                                  label: 'Newest Posted',
                                  subtitle: 'Most recently created matches first',
                                  icon: Icons.fiber_new_outlined,
                                ),
                                LiquidGlassDropdownOption(
                                  value: 'soonest',
                                  label: 'Starting Soonest',
                                  subtitle: 'Upcoming kickoff times first',
                                  icon: Icons.schedule_rounded,
                                ),
                                LiquidGlassDropdownOption(
                                  value: 'nearest',
                                  label: 'Nearest to Me',
                                  subtitle: 'Sorted by distance from your location',
                                  icon: Icons.my_location_rounded,
                                ),
                              ],
                              onChanged: (val) async {
                                setState(() => _defaultSort = val);
                                await AppPreferences.setDefaultMatchSort(val);
                              },
                            ),
                            const SizedBox(height: 8),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                'Eligible Matches Only',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5,
                                  color: textColor,
                                ),
                              ),
                              subtitle: Text(
                                'Hide matches restricted to another gender by default',
                                style: TextStyle(fontSize: 12, color: subColor),
                              ),
                              activeThumbColor: AppTheme.accent,
                              value: _defaultEligibleOnly,
                              onChanged: (val) async {
                                setState(() => _defaultEligibleOnly = val);
                                await AppPreferences.setDefaultEligibleOnly(
                                  val,
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      _sectionLabel('NOTIFICATIONS & REMINDERS', subColor),
                      const SizedBox(height: 8),
                      LiquidGlassCard(
                        borderRadius: 20,
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: [
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                'Push Notifications',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5,
                                  color: textColor,
                                ),
                              ),
                              subtitle: Text(
                                'Match updates, chat messages, and host alerts',
                                style: TextStyle(fontSize: 12, color: subColor),
                              ),
                              activeThumbColor: AppTheme.accent,
                              value: _pushEnabled,
                              onChanged: (val) async {
                                setState(() => _pushEnabled = val);
                                await PushNotificationService.setPushEnabled(
                                  val,
                                );
                              },
                            ),
                            Divider(
                              height: 12,
                              color: Colors.grey.withValues(alpha: 0.18),
                            ),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                'Local Match Reminders',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5,
                                  color: textColor,
                                ),
                              ),
                              subtitle: Text(
                                'Remind me before a match starts',
                                style: TextStyle(fontSize: 12, color: subColor),
                              ),
                              activeThumbColor: AppTheme.accent,
                              value: _remindersEnabled,
                              onChanged: (val) async {
                                setState(() => _remindersEnabled = val);
                                await AppPreferences.setRemindersEnabled(val);
                                final uid =
                                    FirebaseAuth.instance.currentUser?.uid ??
                                        '';
                                if (!val) {
                                  await ReminderService.cancelAllReminders();
                                } else if (uid.isNotEmpty) {
                                  await ReminderService
                                      .rescheduleAllJoinedMatches(uid);
                                }
                              },
                            ),
                            if (_remindersEnabled) ...[
                              const SizedBox(height: 10),
                              LiquidGlassDropdown<int>(
                                value: const [15, 30, 60, 120]
                                        .contains(_reminderLeadMinutes)
                                    ? _reminderLeadMinutes
                                    : 60,
                                labelText: 'Remind Me Before Start',
                                prefixIcon: Icons.alarm_rounded,
                                options: const [
                                  LiquidGlassDropdownOption(
                                    value: 15,
                                    label: '15 minutes before',
                                    subtitle: 'Last-minute nudge right before kickoff',
                                    icon: Icons.bolt_rounded,
                                  ),
                                  LiquidGlassDropdownOption(
                                    value: 30,
                                    label: '30 minutes before',
                                    subtitle: 'Great when you are already nearby',
                                    icon: Icons.timer_outlined,
                                  ),
                                  LiquidGlassDropdownOption(
                                    value: 60,
                                    label: '1 hour before',
                                    subtitle: 'Recommended — time to get ready and travel',
                                    icon: Icons.alarm_on_rounded,
                                  ),
                                  LiquidGlassDropdownOption(
                                    value: 120,
                                    label: '2 hours before',
                                    subtitle: 'Extra prep time for longer travel',
                                    icon: Icons.hourglass_bottom_rounded,
                                  ),
                                ],
                                onChanged: (val) async {
                                  setState(() => _reminderLeadMinutes = val);
                                  await AppPreferences.setReminderLeadMinutes(
                                    val,
                                  );
                                  final uid =
                                      FirebaseAuth.instance.currentUser?.uid ??
                                          '';
                                  if (_remindersEnabled && uid.isNotEmpty) {
                                    await ReminderService
                                        .rescheduleAllJoinedMatches(uid);
                                  }
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

/// Subpage for safety tools, profile visibility privacy toggles, blocked
/// users page, and legal documents.
class SafetyPrivacyScreen extends StatefulWidget {
  const SafetyPrivacyScreen({super.key});

  @override
  State<SafetyPrivacyScreen> createState() => _SafetyPrivacyScreenState();
}

class _SafetyPrivacyScreenState extends State<SafetyPrivacyScreen> {
  final String _currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';

  Future<void> _setPrivacyFlag(String key, bool value) async {
    if (_currentUserId.isEmpty) return;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(_currentUserId)
          .set({key: value}, SetOptions(merge: true));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not update privacy setting: $e'),
            backgroundColor: AppTheme.danger,
          ),
        );
      }
    }
  }

  void _openEditProfileFromData(Map<String, dynamic> data) {
    final user = FirebaseAuth.instance.currentUser;
    Navigator.push(
      context,
      FancyRoute(
        page: EditProfileScreen(
          currentName: (data['name'] ?? '').toString(),
          currentPhone: (data['phone'] ?? '').toString().trim(),
          currentBio:
              (data['bio'] ?? '').toString().trim().toLowerCase() == 'umt student'
                  ? 'Ready to play!'
                  : (data['bio'] ?? '').toString(),
          currentPhotoUrl: (data['photoUrl'] ?? '').toString(),
          currentEmail: (data['email'] ?? user?.email ?? '').toString(),
          currentGender: (data['gender'] ?? '').toString().trim(),
          currentSkillLevel: (data['skillLevel'] ?? '').toString().trim(),
          currentHomeCity: (data['homeCity'] ?? '').toString().trim(),
          currentFavoriteSports: data['favoriteSports'] is List
              ? List<String>.from(data['favoriteSports'] as List)
              : const [],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color subColor = isDark ? Colors.white70 : const Color(0xFF475569);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('Safety & Privacy')),
      body: LiquidGlassBackground(
        child: SafeArea(
          child: StreamBuilder<DocumentSnapshot>(
            stream: _currentUserId.isEmpty
                ? const Stream.empty()
                : FirebaseFirestore.instance
                    .collection('users')
                    .doc(_currentUserId)
                    .snapshots(),
            builder: (context, snapshot) {
              final data =
                  (snapshot.data?.data() as Map<String, dynamic>?) ?? {};
              final blockedCount =
                  ((data['blockedUserIds'] as List?) ?? const []).length;
              final String phone = (data['phone'] ?? '').toString().trim();
              final String homeCity =
                  (data['homeCity'] ?? '').toString().trim();
              final bool showPhone = data['showPhoneOnProfile'] == true;
              final bool showStats = data['showStatsOnProfile'] != false;
              final bool showLocation = data['showLocationOnProfile'] != false;
              final bool showUpcomingGames =
                  data['showUpcomingGamesOnProfile'] != false;

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 36),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sectionLabel('MODERATION & SAFETY', subColor),
                    const SizedBox(height: 8),
                    LiquidGlassCard(
                      borderRadius: 20,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      child: ListTile(
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 4),
                        leading: Icon(Icons.block_rounded, color: textColor),
                        title: Text(
                          'Blocked Users',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: textColor,
                          ),
                        ),
                        subtitle: Text(
                          blockedCount == 0
                              ? 'No blocked users'
                              : '$blockedCount blocked player(s)',
                          style: TextStyle(fontSize: 12, color: subColor),
                        ),
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          color: subColor,
                        ),
                        onTap: () {
                          Navigator.push(
                            context,
                            FancyRoute(page: const BlockedUsersScreen()),
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 20),
                    _sectionLabel('PROFILE VISIBILITY', subColor),
                    const SizedBox(height: 8),
                    LiquidGlassCard(
                      borderRadius: 20,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      child: Column(
                        children: [
                          SwitchListTile(
                            contentPadding:
                                const EdgeInsets.symmetric(horizontal: 4),
                            secondary: Icon(
                              Icons.phone_locked_outlined,
                              color: textColor,
                            ),
                            title: Text(
                              'Show Phone Number',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: textColor,
                              ),
                            ),
                            subtitle: Text(
                              phone.isEmpty
                                  ? 'No phone set yet — add one in Edit Profile first'
                                  : 'Currently showing: $phone',
                              style: TextStyle(
                                fontSize: 12,
                                color: phone.isEmpty && showPhone
                                    ? AppTheme.warning
                                    : subColor,
                              ),
                            ),
                            activeThumbColor: AppTheme.accent,
                            value: showPhone,
                            onChanged: (val) async {
                              await _setPrivacyFlag('showPhoneOnProfile', val);
                              if (val && phone.isEmpty && context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: const Text(
                                      'Add a phone number in Edit Profile so others can see it.',
                                    ),
                                    action: SnackBarAction(
                                      label: 'Edit Profile',
                                      textColor: Colors.white,
                                      onPressed: () =>
                                          _openEditProfileFromData(data),
                                    ),
                                  ),
                                );
                              }
                            },
                          ),
                          Divider(
                            height: 1,
                            color: Colors.grey.withValues(alpha: 0.16),
                          ),
                          SwitchListTile(
                            contentPadding:
                                const EdgeInsets.symmetric(horizontal: 4),
                            secondary: Icon(
                              Icons.bar_chart_rounded,
                              color: textColor,
                            ),
                            title: Text(
                              'Show Activity Stats',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: textColor,
                              ),
                            ),
                            subtitle: Text(
                              'Display Joined, Hosted, and Kudos counts on your public profile',
                              style: TextStyle(fontSize: 12, color: subColor),
                            ),
                            activeThumbColor: AppTheme.accent,
                            value: showStats,
                            onChanged: (val) =>
                                _setPrivacyFlag('showStatsOnProfile', val),
                          ),
                          Divider(
                            height: 1,
                            color: Colors.grey.withValues(alpha: 0.16),
                          ),
                          SwitchListTile(
                            contentPadding:
                                const EdgeInsets.symmetric(horizontal: 4),
                            secondary: Icon(
                              Icons.location_city_outlined,
                              color: textColor,
                            ),
                            title: Text(
                              'Show Home Area',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: textColor,
                              ),
                            ),
                            subtitle: Text(
                              homeCity.isEmpty
                                  ? 'No Home Area set yet — add it in Edit Profile first'
                                  : 'Currently showing: $homeCity',
                              style: TextStyle(
                                fontSize: 12,
                                color: homeCity.isEmpty && showLocation
                                    ? AppTheme.warning
                                    : subColor,
                              ),
                            ),
                            activeThumbColor: AppTheme.accent,
                            value: showLocation,
                            onChanged: (val) async {
                              await _setPrivacyFlag(
                                'showLocationOnProfile',
                                val,
                              );
                              if (val && homeCity.isEmpty && context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: const Text(
                                      'Add your Home City / Area in Edit Profile so others can see it.',
                                    ),
                                    action: SnackBarAction(
                                      label: 'Edit Profile',
                                      textColor: Colors.white,
                                      onPressed: () =>
                                          _openEditProfileFromData(data),
                                    ),
                                  ),
                                );
                              }
                            },
                          ),
                          Divider(
                            height: 1,
                            color: Colors.grey.withValues(alpha: 0.16),
                          ),
                          SwitchListTile(
                            contentPadding:
                                const EdgeInsets.symmetric(horizontal: 4),
                            secondary: Icon(
                              Icons.event_available_outlined,
                              color: textColor,
                            ),
                            title: Text(
                              'Show Upcoming Hosted Games',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: textColor,
                              ),
                            ),
                            subtitle: Text(
                              'List your public upcoming matches on your profile',
                              style: TextStyle(fontSize: 12, color: subColor),
                            ),
                            activeThumbColor: AppTheme.accent,
                            value: showUpcomingGames,
                            onChanged: (val) => _setPrivacyFlag(
                              'showUpcomingGamesOnProfile',
                              val,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    _sectionLabel('LEGAL', subColor),
                    const SizedBox(height: 8),
                    LiquidGlassCard(
                      borderRadius: 20,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      child: ListTile(
                        contentPadding:
                            const EdgeInsets.symmetric(horizontal: 4),
                        leading: Icon(
                          Icons.privacy_tip_outlined,
                          color: textColor,
                        ),
                        title: Text(
                          'Privacy Policy & Terms',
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
}

/// Subpage for Account & Security actions: Edit Profile & Password,
/// Email Verification, Support ID, Log Out, and Account Deletion.
class AccountSettingsScreen extends StatefulWidget {
  const AccountSettingsScreen({super.key});

  @override
  State<AccountSettingsScreen> createState() => _AccountSettingsScreenState();
}

class _AccountSettingsScreenState extends State<AccountSettingsScreen> {
  final String _currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';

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
            content: Text('Email is already verified!'),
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

  Future<void> _confirmDeleteAccount() async {
    final bool confirm = await showLiquidGlassConfirmModal(
      context,
      title: 'Delete Account?',
      message:
          'This permanently deletes your profile, hosted matches, and account. This action cannot be undone.',
      confirmLabel: 'Delete Forever',
      icon: Icons.no_accounts_outlined,
      tone: ConfirmTone.danger,
    );

    if (!confirm || !mounted) return;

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
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color subColor = isDark ? Colors.white70 : const Color(0xFF475569);
    final User? authUser = FirebaseAuth.instance.currentUser;
    final bool isEmailVerified = authUser?.emailVerified == true;
    final bool hasGoogle = authUser?.providerData.any(
          (p) => p.providerId == 'google.com',
        ) ??
        false;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('Account & Security')),
      body: LiquidGlassBackground(
        child: SafeArea(
          child: StreamBuilder<DocumentSnapshot>(
            stream: _currentUserId.isEmpty
                ? const Stream.empty()
                : FirebaseFirestore.instance
                    .collection('users')
                    .doc(_currentUserId)
                    .snapshots(),
            builder: (context, snapshot) {
              final data =
                  (snapshot.data?.data() as Map<String, dynamic>?) ?? {};
              final String name = (data['name'] ?? 'Player').toString();
              final String email =
                  (data['email'] ?? authUser?.email ?? '').toString();
              final String phone = (data['phone'] ?? '').toString().trim();
              final String bio =
                  (data['bio'] ?? '').toString().trim().toLowerCase() ==
                          'umt student'
                      ? 'Ready to play!'
                      : (data['bio'] ?? 'Ready to play!').toString();
              final String photoUrl = (data['photoUrl'] ?? '').toString();
              final String gender = (data['gender'] ?? '').toString().trim();
              final String skillLevel =
                  (data['skillLevel'] ?? '').toString().trim();
              final String homeCity =
                  (data['homeCity'] ?? '').toString().trim();
              final List<String> favSports = data['favoriteSports'] is List
                  ? List<String>.from(data['favoriteSports'] as List)
                  : const [];

              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 36),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sectionLabel('PROFILE & CREDENTIALS', subColor),
                    const SizedBox(height: 8),
                    LiquidGlassCard(
                      borderRadius: 20,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      child: Column(
                        children: [
                          ListTile(
                            contentPadding:
                                const EdgeInsets.symmetric(horizontal: 4),
                            leading: Icon(
                              Icons.manage_accounts_outlined,
                              color: textColor,
                            ),
                            title: Text(
                              'Edit Profile & Password',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: textColor,
                              ),
                            ),
                            subtitle: Text(
                              'Name, photo, city, skill level, and password',
                              style: TextStyle(fontSize: 12, color: subColor),
                            ),
                            trailing: Icon(
                              Icons.chevron_right_rounded,
                              color: subColor,
                            ),
                            onTap: () {
                              Navigator.push(
                                context,
                                FancyRoute(
                                  page: EditProfileScreen(
                                    currentName: name,
                                    currentPhone: phone,
                                    currentBio: bio,
                                    currentPhotoUrl: photoUrl,
                                    currentEmail: email,
                                    currentGender: gender,
                                    currentSkillLevel: skillLevel,
                                    currentHomeCity: homeCity,
                                    currentFavoriteSports: favSports,
                                  ),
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
                            leading: Icon(
                              isEmailVerified
                                  ? Icons.verified_outlined
                                  : Icons.mark_email_unread_outlined,
                              color: isEmailVerified
                                  ? AppTheme.accent
                                  : AppTheme.warning,
                            ),
                            title: Text(
                              isEmailVerified
                                  ? 'Email Verified'
                                  : 'Verify Email Address',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: textColor,
                              ),
                            ),
                            subtitle: Text(
                              email.isEmpty ? 'No email linked' : email,
                              style: TextStyle(fontSize: 12, color: subColor),
                            ),
                            trailing: isEmailVerified
                                ? null
                                : Text(
                                    'Resend',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.warning,
                                    ),
                                  ),
                            onTap: isEmailVerified ? null : _resendVerification,
                          ),
                          Divider(
                            height: 1,
                            color: Colors.grey.withValues(alpha: 0.16),
                          ),
                          ListTile(
                            contentPadding:
                                const EdgeInsets.symmetric(horizontal: 4),
                            leading: Icon(
                              Icons.fingerprint_rounded,
                              color: textColor,
                            ),
                            title: Text(
                              'Sign-in Method',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 15,
                                color: textColor,
                              ),
                            ),
                            subtitle: Text(
                              hasGoogle ? 'Google SSO' : 'Email & Password',
                              style: TextStyle(fontSize: 12, color: subColor),
                            ),
                            trailing: TextButton(
                              onPressed: () {
                                if (_currentUserId.isEmpty) return;
                                Clipboard.setData(
                                  ClipboardData(text: _currentUserId),
                                );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('User ID copied.'),
                                  ),
                                );
                              },
                              child: const Text('Copy ID'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    _sectionLabel('DANGER ZONE', subColor),
                    const SizedBox(height: 8),
                    LiquidGlassCard(
                      borderRadius: 20,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 4,
                      ),
                      child: ListTile(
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
}

Widget _sectionLabel(String text, Color color) {
  return Padding(
    padding: const EdgeInsets.only(left: 4),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w800,
        letterSpacing: 1,
        color: color,
      ),
    ),
  );
}

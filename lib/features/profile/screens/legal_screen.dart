import 'package:flutter/material.dart';
import 'package:sportmatch_umt/core/widgets/liquid_glass.dart';

/// Displays the Privacy Policy and Terms of Service for SportMatch.
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color subColor = isDark ? Colors.white70 : const Color(0xFF475569);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('Privacy & Terms')),
      body: LiquidGlassBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _section(
                  title: 'Privacy Policy',
                  body:
                      'SportMatch collects only the information needed to run local sports matchmaking: your name, email address, phone number, profile bio/avatar, match locations, and in-match chat messages.\n\n'
                      '• Location: Used only when you open the map picker to choose a match venue or center the map on your current position.\n'
                      '• Firebase Services: Authentication, Cloud Firestore, Analytics, Crashlytics, and Cloud Messaging are used to store match data, improve stability, and deliver notifications.\n'
                      '• Data Control: You can edit your profile at any time or permanently delete your account and profile data from Account → Delete Account.',
                  textColor: textColor,
                  subColor: subColor,
                ),
                const SizedBox(height: 16),
                _section(
                  title: 'Terms of Service',
                  body:
                      '• Respectful Conduct: Players must communicate respectfully in match chats and avoid spam, harassment, or misleading match listings.\n'
                      '• Safety & Participation: Participation in sports activities is voluntary and at your own risk. Always use safe, well-lit public venues.\n'
                      '• Moderation: Reported matches or users may be reviewed and restricted to keep the SportMatch community safe.',
                  textColor: textColor,
                  subColor: subColor,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _section({
    required String title,
    required String body,
    required Color textColor,
    required Color subColor,
  }) {
    return LiquidGlassCard(
      borderRadius: 24,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: textColor,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            body,
            style: TextStyle(
              fontSize: 13.5,
              height: 1.55,
              color: subColor,
            ),
          ),
        ],
      ),
    );
  }
}

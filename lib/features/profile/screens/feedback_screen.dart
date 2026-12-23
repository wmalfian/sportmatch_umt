import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:sportmatch_umt/core/theme/app_theme.dart';
import 'package:sportmatch_umt/core/widgets/liquid_glass.dart';
import 'package:sportmatch_umt/core/widgets/liquid_glass_dropdown.dart';

/// Allows users to submit app feedback, bug reports, feature suggestions, or
/// community issues, and track the status of their past submissions.
class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({super.key});

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  static const List<String> _categories = [
    'Bug Report',
    'Feature Request',
    'Venue / App Feedback',
    'Safety / Other Report',
  ];

  final TextEditingController _subjectController = TextEditingController();
  final TextEditingController _messageController = TextEditingController();
  String _selectedCategory = _categories.first;
  bool _isSubmitting = false;

  String get _currentUserId => FirebaseAuth.instance.currentUser?.uid ?? '';
  late final Stream<QuerySnapshot>? _myFeedbackStream = _currentUserId.isEmpty
      ? null
      : FirebaseFirestore.instance
          .collection('feedback')
          .where('userId', isEqualTo: _currentUserId)
          .limit(30)
          .snapshots();

  @override
  void dispose() {
    _subjectController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _submitFeedback() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please log in to submit feedback.')),
      );
      return;
    }

    final subject = _subjectController.text.trim();
    final message = _messageController.text.trim();
    if (subject.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please add a short subject.'),
          backgroundColor: AppTheme.warning,
        ),
      );
      return;
    }
    if (message.length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please describe the details (at least 10 characters).'),
          backgroundColor: AppTheme.warning,
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      String userName = user.displayName ?? '';
      try {
        final userDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get();
        final fetchedName = (userDoc.data()?['name'] ?? '').toString().trim();
        if (fetchedName.isNotEmpty) userName = fetchedName;
      } catch (_) {}

      await FirebaseFirestore.instance.collection('feedback').add({
        'userId': user.uid,
        'userName': userName.isNotEmpty ? userName : 'Player',
        'userEmail': user.email ?? '',
        'category': _selectedCategory,
        'subject': subject,
        'message': message,
        'status': 'open',
        'appVersion': '1.0.0',
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        _subjectController.clear();
        _messageController.clear();
        FocusScope.of(context).unfocus();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Thank you! Your feedback has been sent.'),
            backgroundColor: AppTheme.accentDeep,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not submit feedback: $e'),
            backgroundColor: AppTheme.danger,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'resolved':
        return AppTheme.accentDeep;
      case 'reviewed':
        return AppTheme.primary;
      default:
        return AppTheme.warning;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color subColor = isDark ? Colors.white70 : const Color(0xFF475569);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('Feedback & Reports')),
      body: LiquidGlassBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 36),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LiquidGlassCard(
                  borderRadius: 24,
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Tell us what we can improve',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Report bugs, suggest features, or flag an issue with the app.',
                        style: TextStyle(fontSize: 13, color: subColor),
                      ),
                      const SizedBox(height: 16),
                      LiquidGlassDropdown<String>(
                        value: _selectedCategory,
                        labelText: 'Category',
                        prefixIcon: Icons.category_outlined,
                        options: const [
                          LiquidGlassDropdownOption(
                            value: 'Bug Report',
                            label: 'Bug Report',
                            subtitle: 'Something crashed or behaved unexpectedly',
                            icon: Icons.bug_report_outlined,
                          ),
                          LiquidGlassDropdownOption(
                            value: 'Feature Request',
                            label: 'Feature Request',
                            subtitle: 'Suggest an idea or improvement',
                            icon: Icons.lightbulb_outline_rounded,
                          ),
                          LiquidGlassDropdownOption(
                            value: 'Venue / App Feedback',
                            label: 'Venue / App Feedback',
                            subtitle: 'Update court info or share overall thoughts',
                            icon: Icons.stadium_outlined,
                          ),
                          LiquidGlassDropdownOption(
                            value: 'Safety / Other Report',
                            label: 'Safety / Other Report',
                            subtitle: 'Flag moderation or community concerns',
                            icon: Icons.flag_outlined,
                          ),
                        ],
                        onChanged: (val) {
                          setState(() => _selectedCategory = val);
                        },
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _subjectController,
                        textCapitalization: TextCapitalization.sentences,
                        maxLength: 80,
                        decoration: const InputDecoration(
                          labelText: 'Subject',
                          hintText: 'Short summary',
                          counterText: '',
                          prefixIcon: Icon(Icons.title_rounded),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _messageController,
                        textCapitalization: TextCapitalization.sentences,
                        maxLines: 4,
                        maxLength: 600,
                        decoration: const InputDecoration(
                          labelText: 'Details',
                          hintText:
                              'Include steps to reproduce, device info, or suggestions...',
                          alignLabelWithHint: true,
                        ),
                      ),
                      const SizedBox(height: 18),
                      LiquidGlassButton(
                        label: 'Submit Feedback',
                        icon: Icons.send_rounded,
                        isLoading: _isSubmitting,
                        onPressed: _submitFeedback,
                      ),
                    ],
                  ),
                ),
                if (_myFeedbackStream != null) ...[
                  const SizedBox(height: 24),
                  Text(
                    'My Submissions',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: textColor,
                    ),
                  ),
                  const SizedBox(height: 10),
                  StreamBuilder<QuerySnapshot>(
                    stream: _myFeedbackStream,
                    builder: (context, snapshot) {
                      if (snapshot.hasError) {
                        return LiquidGlassCard(
                          borderRadius: 18,
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            'Could not load previous submissions.',
                            style: TextStyle(color: subColor),
                          ),
                        );
                      }
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(
                          child: Padding(
                            padding: EdgeInsets.all(16),
                            child: CircularProgressIndicator(),
                          ),
                        );
                      }

                      final docs = List<QueryDocumentSnapshot>.from(
                        snapshot.data?.docs ?? const [],
                      );
                      docs.sort((a, b) {
                        final aData = a.data() as Map<String, dynamic>? ?? {};
                        final bData = b.data() as Map<String, dynamic>? ?? {};
                        final aTs = aData['createdAt'] as Timestamp?;
                        final bTs = bData['createdAt'] as Timestamp?;
                        return (bTs?.millisecondsSinceEpoch ?? 0)
                            .compareTo(aTs?.millisecondsSinceEpoch ?? 0);
                      });

                      if (docs.isEmpty) {
                        return LiquidGlassCard(
                          borderRadius: 18,
                          padding: const EdgeInsets.all(18),
                          child: Text(
                            'No feedback submitted yet.',
                            style: TextStyle(color: subColor, fontSize: 13.5),
                          ),
                        );
                      }

                      return Column(
                        children: docs.map((doc) {
                          final data =
                              (doc.data() as Map<String, dynamic>?) ?? {};
                          final category =
                              (data['category'] ?? 'Feedback').toString();
                          final subject =
                              (data['subject'] ?? 'Untitled').toString();
                          final msg = (data['message'] ?? '').toString();
                          final status =
                              (data['status'] ?? 'open').toString();
                          final badgeColor = _statusColor(status);

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: LiquidGlassCard(
                              borderRadius: 18,
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          subject,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14.5,
                                            color: textColor,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: badgeColor.withValues(
                                            alpha: 0.14,
                                          ),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: Text(
                                          status.toUpperCase(),
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w800,
                                            color: badgeColor,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    category,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: subColor,
                                    ),
                                  ),
                                  if (msg.isNotEmpty) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      msg,
                                      maxLines: 3,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: subColor,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

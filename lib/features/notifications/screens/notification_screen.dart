// File: lib/features/notifications/screens/notification_screen.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sportmatch_umt/features/matches/screens/match_details_screen.dart';
import 'package:sportmatch_umt/core/models/match_model.dart';
import 'package:sportmatch_umt/core/routing/fancy_route.dart';
import 'package:sportmatch_umt/core/theme/app_theme.dart';
import 'package:sportmatch_umt/core/widgets/liquid_glass.dart';
import 'package:sportmatch_umt/core/widgets/liquid_glass_confirm_dialog.dart';
import 'package:sportmatch_umt/core/widgets/stream_error_state.dart';
import 'package:sportmatch_umt/core/widgets/user_avatar.dart';

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  String get _currentUserId => FirebaseAuth.instance.currentUser?.uid ?? '';
  bool _isOpeningMatch = false;
  late Stream<QuerySnapshot> _notificationsStream = _createNotificationsStream();

  Stream<QuerySnapshot> _createNotificationsStream() {
    if (_currentUserId.isEmpty) {
      return const Stream<QuerySnapshot>.empty();
    }
    return FirebaseFirestore.instance
        .collection('notifications')
        .where('recipientId', isEqualTo: _currentUserId)
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots();
  }

  @override
  void initState() {
    super.initState();
    _markNotificationsAsRead();
  }

  void _markNotificationsAsRead() async {
    if (_currentUserId.isEmpty) return;

    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('notifications')
          .where('recipientId', isEqualTo: _currentUserId)
          .where('isRead', isEqualTo: false)
          .get();

      if (snapshot.docs.isEmpty) return;

      const int chunkSize = 450;
      for (var i = 0; i < snapshot.docs.length; i += chunkSize) {
        final chunk = snapshot.docs.sublist(
          i,
          i + chunkSize > snapshot.docs.length
              ? snapshot.docs.length
              : i + chunkSize,
        );
        final WriteBatch batch = FirebaseFirestore.instance.batch();
        for (final doc in chunk) {
          batch.update(doc.reference, {'isRead': true});
        }
        await batch.commit();
      }
    } catch (e) {
      debugPrint('Error marking read: $e');
    }
  }

  String _timeAgo(Timestamp? timestamp) {
    if (timestamp == null) return 'Just now';
    final DateTime date = timestamp.toDate();
    final Duration diff = DateTime.now().difference(date);

    if (diff.inDays > 7) return '${date.day}/${date.month}';
    if (diff.inDays >= 1) return '${diff.inDays}d';
    if (diff.inHours >= 1) return '${diff.inHours}h';
    if (diff.inMinutes >= 1) return '${diff.inMinutes}m';
    return 'Just now';
  }

  Future<void> _handleViewMatch(BuildContext context, String matchId) async {
    if (matchId.isEmpty || _isOpeningMatch) return;
    _isOpeningMatch = true;

    try {
      final DocumentSnapshot doc = await FirebaseFirestore.instance
          .collection('matches')
          .doc(matchId)
          .get();
      if (doc.exists && context.mounted) {
        final MatchModel match = MatchModel.fromFirestore(doc);
        Navigator.push(
          context,
          FancyRoute(page: MatchDetailsScreen(match: match)),
        );
      } else if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Match no longer exists')),
        );
      }
    } catch (e) {
      debugPrint('Error viewing match: $e');
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open match details.'),
            backgroundColor: AppTheme.danger,
          ),
        );
      }
    } finally {
      _isOpeningMatch = false;
    }
  }

  Future<void> _clearAllNotifications() async {
    if (_currentUserId.isEmpty) return;
    final bool confirm = await showLiquidGlassConfirmModal(
      context,
      title: 'Clear All Notifications?',
      message: 'This permanently removes all notifications in your inbox.',
      confirmLabel: 'Clear All',
      icon: Icons.delete_sweep_outlined,
      tone: ConfirmTone.danger,
    );
    if (!confirm || !mounted) return;

    try {
      final snap = await FirebaseFirestore.instance
          .collection('notifications')
          .where('recipientId', isEqualTo: _currentUserId)
          .get();
      if (snap.docs.isEmpty) return;

      const int chunkSize = 450;
      for (var i = 0; i < snap.docs.length; i += chunkSize) {
        final chunk = snap.docs.sublist(
          i,
          i + chunkSize > snap.docs.length ? snap.docs.length : i + chunkSize,
        );
        final batch = FirebaseFirestore.instance.batch();
        for (final doc in chunk) {
          batch.delete(doc.reference);
        }
        await batch.commit();
      }
    } catch (e) {
      debugPrint('Error clearing notifications: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not clear notifications.'),
            backgroundColor: AppTheme.danger,
          ),
        );
      }
    }
  }

  Future<void> _deleteNotification(String docId) async {
    try {
      await FirebaseFirestore.instance
          .collection('notifications')
          .doc(docId)
          .delete();
    } catch (e) {
      debugPrint('Error deleting notification: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not delete notification.'),
            backgroundColor: AppTheme.danger,
          ),
        );
      }
    }
  }

  Map<String, List<QueryDocumentSnapshot>> _groupNotifications(
    List<QueryDocumentSnapshot> docs,
  ) {
    final Map<String, List<QueryDocumentSnapshot>> grouped = {};
    final DateTime now = DateTime.now();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime yesterday = today.subtract(const Duration(days: 1));
    final DateTime startOfWeek = today.subtract(Duration(days: today.weekday - 1));

    for (final doc in docs) {
      final data = (doc.data() as Map<String, dynamic>?) ?? {};
      final rawTs = data['createdAt'];
      final Timestamp? timestamp = rawTs is Timestamp ? rawTs : null;
      final DateTime date = timestamp?.toDate() ?? now;
      final DateTime dateOnly = DateTime(date.year, date.month, date.day);

      String header;
      if (dateOnly == today) {
        header = 'Today';
      } else if (dateOnly == yesterday) {
        header = 'Yesterday';
      } else if (dateOnly.isAfter(startOfWeek.subtract(const Duration(days: 1)))) {
        header = 'This Week';
      } else {
        header = 'Older';
      }

      grouped.putIfAbsent(header, () => []).add(doc);
    }

    const sectionOrder = ['Today', 'Yesterday', 'This Week', 'Older'];
    final Map<String, List<QueryDocumentSnapshot>> sortedGrouped = {};
    for (final section in sectionOrder) {
      if (grouped.containsKey(section)) {
        sortedGrouped[section] = grouped[section]!;
      }
    }
    return sortedGrouped;
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          IconButton(
            tooltip: 'Clear All',
            icon: const Icon(Icons.delete_sweep_outlined),
            onPressed: _clearAllNotifications,
          ),
        ],
      ),
      body: LiquidGlassBackground(
        child: SafeArea(
          child: StreamBuilder<QuerySnapshot>(
            stream: _notificationsStream,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return StreamErrorState(
                  message: 'Could not load notifications.',
                  onRetry: () => setState(() {
                    _notificationsStream = _createNotificationsStream();
                  }),
                );
              }
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.notifications_off_outlined,
                        size: 64,
                        color: Colors.grey.withValues(alpha: 0.45),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'No notifications yet',
                        style: TextStyle(
                          color: Colors.grey.withValues(alpha: 0.8),
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                );
              }

              final notifications = snapshot.data!.docs;
              final groupedNotifications = _groupNotifications(notifications);

              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                itemCount: groupedNotifications.length,
                itemBuilder: (context, sectionIndex) {
                  final String header =
                      groupedNotifications.keys.elementAt(sectionIndex);
                  final List<QueryDocumentSnapshot> sectionDocs =
                      groupedNotifications[header]!;

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 14, 4, 10),
                        child: Text(
                          header,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: textColor.withValues(alpha: 0.85),
                          ),
                        ),
                      ),
                      ...sectionDocs.map((doc) {
                        final data =
                            (doc.data() as Map<String, dynamic>?) ?? {};
                        final String name =
                            (data['senderName'] ?? 'System').toString();
                        final String action =
                            (data['action'] ?? 'updated').toString();
                        final String target = (data['target'] ?? '').toString();
                        final String? photoUrl =
                            data['senderPhotoUrl']?.toString();
                        final String matchId =
                            (data['matchId'] ?? '').toString();
                        final bool isSystem = data['isSystem'] == true;
                        final rawTs = data['createdAt'];
                        final Timestamp? timestamp =
                            rawTs is Timestamp ? rawTs : null;
                        final bool isRead = data['isRead'] != false;

                        return Dismissible(
                          key: ValueKey(doc.id),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            alignment: Alignment.centerRight,
                            decoration: BoxDecoration(
                              color: AppTheme.danger.withValues(alpha: 0.85),
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: const Icon(
                              Icons.delete_outline_rounded,
                              color: Colors.white,
                            ),
                          ),
                          onDismissed: (_) => _deleteNotification(doc.id),
                          child: _buildNotificationItem(
                            context,
                            name: name,
                            action: action,
                            target: target,
                            time: _timeAgo(timestamp),
                            imageUrl: photoUrl,
                            isSystem: isSystem,
                            isRead: isRead,
                            onViewTap: matchId.isNotEmpty
                                ? () => _handleViewMatch(context, matchId)
                                : null,
                          ),
                        );
                      }),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildNotificationItem(
    BuildContext context, {
    required String name,
    required String action,
    required String target,
    required String time,
    String? imageUrl,
    bool isSystem = false,
    bool isRead = true,
    VoidCallback? onViewTap,
  }) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color textColor = AppTheme.textPrimary(context);
    final bool isAsset =
        !isSystem && imageUrl != null && imageUrl.startsWith('assets/');

    return LiquidGlassCard(
      margin: const EdgeInsets.only(bottom: 10),
      borderRadius: 18,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      onTap: onViewTap,
      customBorder: !isRead
          ? Border.all(
              color: AppTheme.accent.withValues(alpha: isDark ? 0.50 : 0.40),
              width: 1.2,
            )
          : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (isAsset)
            Container(
              width: 44,
              height: 44,
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: isDark
                    ? Colors.white.withValues(alpha: 0.06)
                    : const Color(0xFFF3F2EE),
              ),
              child: Image.asset(
                imageUrl,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const Icon(
                  Icons.sports_handball_rounded,
                  color: AppTheme.accent,
                ),
              ),
            )
          else if (isSystem)
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: AppTheme.primary,
              ),
              child: const Icon(
                Icons.notifications_active_outlined,
                color: Colors.white,
                size: 20,
              ),
            )
          else
            UserAvatar(
              photoUrl: imageUrl,
              size: 44,
              fallbackInitial: name,
              backgroundColor: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : const Color(0xFFF1F0EC),
            ),
          const SizedBox(width: 14),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: TextStyle(fontSize: 13.5, color: textColor, height: 1.4),
                children: [
                  TextSpan(
                    text: name,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const TextSpan(text: ' '),
                  TextSpan(text: action),
                  if (target.isNotEmpty) ...[
                    const TextSpan(text: ' '),
                    TextSpan(
                      text: target,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ],
                  TextSpan(
                    text: '  •  $time',
                    style: TextStyle(
                      color: AppTheme.textSecondary(context),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (onViewTap != null)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Icon(
                Icons.chevron_right_rounded,
                color: AppTheme.textSecondary(context),
                size: 20,
              ),
            ),
        ],
      ),
    );
  }
}

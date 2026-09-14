// File: lib/notification_screen.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'match_details_screen.dart';
import 'match_model.dart';
import 'fancy_route.dart';

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  String get _currentUserId => FirebaseAuth.instance.currentUser?.uid ?? "";

  @override
  void initState() {
    super.initState();
    _markNotificationsAsRead();
  }

  // --- LOGIC: CLEAR THE RED BADGE ---
  void _markNotificationsAsRead() async {
    if (_currentUserId.isEmpty) return;
    
    try {
      var snapshot = await FirebaseFirestore.instance
          .collection('notifications')
          .where('recipientId', isEqualTo: _currentUserId)
          .where('isRead', isEqualTo: false)
          .get();

      WriteBatch batch = FirebaseFirestore.instance.batch();
      for (var doc in snapshot.docs) {
        batch.update(doc.reference, {'isRead': true});
      }
      await batch.commit();
    } catch (e) {
      debugPrint("Error marking read: $e");
    }
  }

  String _timeAgo(Timestamp? timestamp) {
    if (timestamp == null) return "Just now";
    DateTime date = timestamp.toDate();
    Duration diff = DateTime.now().difference(date);

    if (diff.inDays > 7) return "${date.day}/${date.month}";
    if (diff.inDays >= 1) return "${diff.inDays}d";
    if (diff.inHours >= 1) return "${diff.inHours}h";
    if (diff.inMinutes >= 1) return "${diff.inMinutes}m";
    return "Just now";
  }

  void _handleViewMatch(BuildContext context, String matchId) async {
    if (matchId.isEmpty || matchId == 'dummy_id') {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("This is a test notification (No real match linked)")));
      return;
    }

    try {
      DocumentSnapshot doc = await FirebaseFirestore.instance.collection('matches').doc(matchId).get();
      if (doc.exists && context.mounted) {
        MatchModel match = MatchModel.fromFirestore(doc);
        Navigator.push(context, FancyRoute(page: MatchDetailsScreen(match: match)));
      } else {
        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Match no longer exists")));
      }
    } catch (e) {
      debugPrint("Error viewing match: $e");
    }
  }

  // --- NEW: Group Notifications by Date ---
  Map<String, List<QueryDocumentSnapshot>> _groupNotifications(List<QueryDocumentSnapshot> docs) {
    Map<String, List<QueryDocumentSnapshot>> grouped = {};
    DateTime now = DateTime.now();
    DateTime today = DateTime(now.year, now.month, now.day);
    DateTime yesterday = today.subtract(const Duration(days: 1));
    // Start of the current week (e.g., Monday)
    DateTime startOfWeek = today.subtract(Duration(days: today.weekday - 1));

    for (var doc in docs) {
      Timestamp? timestamp = (doc.data() as Map<String, dynamic>)['createdAt'];
      if (timestamp == null) continue;

      DateTime date = timestamp.toDate();
      DateTime dateOnly = DateTime(date.year, date.month, date.day);

      String header;
      if (dateOnly == today) {
        header = "Today";
      } else if (dateOnly == yesterday) {
        header = "Yesterday";
      } else if (dateOnly.isAfter(startOfWeek.subtract(const Duration(days: 1)))) {
        // Is in the current week, but not today or yesterday
        header = "This Week";
      } else {
        header = "Older";
      }

      if (!grouped.containsKey(header)) {
        grouped[header] = [];
      }
      grouped[header]!.add(doc);
    }

    // Define the order of keys for display
    List<String> sectionOrder = ["Today", "Yesterday", "This Week", "Older"];
    Map<String, List<QueryDocumentSnapshot>> sortedGrouped = {};
    
    for (String section in sectionOrder) {
      if (grouped.containsKey(section)) {
        sortedGrouped[section] = grouped[section]!;
      }
    }

    return sortedGrouped;
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color bgColor = Theme.of(context).scaffoldBackgroundColor;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: const Text("Notifications", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [Color(0xFF00509D), Color(0xFF003060)], 
            ),
          ),
        ),

      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('notifications')
            .where('recipientId', isEqualTo: _currentUserId)
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.notifications_off_outlined, size: 60, color: Colors.grey[300]),
                  const SizedBox(height: 10),
                  Text("No notifications yet", style: TextStyle(color: Colors.grey[500])),
                ],
              ),
            );
          }

          var notifications = snapshot.data!.docs;
          // --- NEW: Group the notifications ---
          var groupedNotifications = _groupNotifications(notifications);

          // --- NEW: Build list with headers ---
          return ListView.builder(
            padding: EdgeInsets.zero,
            itemCount: groupedNotifications.length,
            itemBuilder: (context, sectionIndex) {
              String header = groupedNotifications.keys.elementAt(sectionIndex);
              List<QueryDocumentSnapshot> sectionDocs = groupedNotifications[header]!;

              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Section Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    child: Text(
                      header,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                        color: isDark ? Colors.white : Colors.black87,
                      ),
                    ),
                  ),
                  // Notifications in this section
                  ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    shrinkWrap: true, // Important for nested ListView
                    physics: const NeverScrollableScrollPhysics(), // Disable scrolling for inner list
                    itemCount: sectionDocs.length,
                    itemBuilder: (context, index) {
                      var data = sectionDocs[index].data() as Map<String, dynamic>;
                      
                      String name = data['senderName'] ?? "System";
                      String action = data['action'] ?? "updated";
                      String target = data['target'] ?? "";
                      String? photoUrl = data['senderPhotoUrl'];
                      String matchId = data['matchId'] ?? "";
                      bool isSystem = data['isSystem'] ?? false;
                      Timestamp? timestamp = data['createdAt'];
                      bool isRead = data['isRead'] ?? true;
                      
                      return _buildNotificationItem(
                        context,
                        name: name,
                        action: action,
                        target: target,
                        time: _timeAgo(timestamp),
                        imageUrl: photoUrl,
                        isSystem: isSystem,
                        isRead: isRead,
                        onViewTap: matchId.isNotEmpty ? () => _handleViewMatch(context, matchId) : null,
                      );
                    },
                  ),
                ],
              );
            },
          );
        },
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
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    Color textColor = isDark ? Colors.white : Colors.black87;

    // Helper to get the correct Image Provider (Asset vs Network)
    ImageProvider? imageProvider;
    if (imageUrl != null && imageUrl.isNotEmpty && !isSystem) {
      if (imageUrl.startsWith('assets/')) {
        imageProvider = AssetImage(imageUrl);
      } else {
        imageProvider = NetworkImage(imageUrl);
      }
    }

    bool isAsset = imageUrl != null && imageUrl.startsWith('assets/');

    return Container(
      decoration: BoxDecoration(
        color: !isRead ? (isDark ? Colors.white.withValues(alpha: 0.05) : Colors.blue.withValues(alpha: 0.05)) : null,
        borderRadius: BorderRadius.circular(10)
      ),
      padding: const EdgeInsets.all(8),
      margin: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // 1. AVATAR / ICON
          if (isAsset)
            // CASE A: Sport Asset Icon (Raw, No Circle)
            SizedBox(
              width: 55, height: 55, 
              child: Image(image: imageProvider!, fit: BoxFit.contain),
            )
          else
            // CASE B: User Profile / System (Circle Container)
            Container(
              width: 48, height: 48,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isSystem ? const Color(0xFF00509D) : Colors.grey[200],
                image: (imageProvider != null && !isSystem) 
                    ? DecorationImage(image: imageProvider, fit: BoxFit.cover)
                    : null,
              ),
              child: isSystem 
                  ? const Icon(Icons.info_outline, color: Colors.white)
                  : (imageProvider == null ? Icon(Icons.person, color: Colors.grey[400]) : null),
            ),
          
          const SizedBox(width: 14),

          // 2. TEXT
          Expanded(
            child: RichText(
              text: TextSpan(
                style: TextStyle(fontSize: 14, color: textColor, height: 1.4),
                children: [
                  TextSpan(text: name, style: const TextStyle(fontWeight: FontWeight.bold)),
                  const TextSpan(text: " "),
                  TextSpan(text: action),
                  if (target.isNotEmpty) ...[
                    const TextSpan(text: " "),
                    TextSpan(text: target, style: const TextStyle(fontWeight: FontWeight.bold)),
                  ],
                  TextSpan(text: "  $time", style: TextStyle(color: Colors.grey[500], fontSize: 13)),
                ],
              ),
            ),
          ),

          // 3. ACTION BUTTON (View)
          if (onViewTap != null)
            Container(
              margin: const EdgeInsets.only(left: 8),
              height: 34,
              child: ElevatedButton(
                onPressed: onViewTap, 
                style: ElevatedButton.styleFrom(
                  backgroundColor: isDark ? const Color(0xFF00509D) : const Color(0xFFE3F2FD),
                  foregroundColor: isDark ? Colors.white : const Color(0xFF00509D),
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                child: const Text("View", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              ),
            ),
        ],
      ),
    );
  }
}

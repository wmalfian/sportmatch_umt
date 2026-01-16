// File: lib/match_details_screen.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:url_launcher/url_launcher.dart'; 
import 'match_model.dart';
import 'user_profile_view.dart'; 
import 'fancy_route.dart';       

class MatchDetailsScreen extends StatefulWidget {
  final MatchModel match;

  const MatchDetailsScreen({super.key, required this.match});

  @override
  State<MatchDetailsScreen> createState() => _MatchDetailsScreenState();
}

class _MatchDetailsScreenState extends State<MatchDetailsScreen> with SingleTickerProviderStateMixin {
  late MatchModel match;
  bool _isLoading = false;
  final String _currentUserId = FirebaseAuth.instance.currentUser?.uid ?? "";
  
  late AnimationController _btnController;
  late Animation<double> _btnScale;

  @override
  void initState() {
    super.initState();
    match = widget.match;
    _btnController = AnimationController(vsync: this, duration: const Duration(milliseconds: 200));
    _btnScale = Tween<double>(begin: 1.0, end: 0.95).animate(
      CurvedAnimation(parent: _btnController, curve: Curves.easeInOut)
    );
  }

  @override
  void dispose() {
    _btnController.dispose();
    super.dispose();
  }

  // Basic Date Parser (Same as home screen)
  DateTime? _parseMatchDate(String dateStr) {
    try {
      List<String> mainParts = dateStr.split(',');
      if (mainParts.length < 2) return null;

      String datePart = mainParts[0].trim(); 
      String timePart = mainParts[1].trim(); 

      List<String> dateComponents = datePart.split(' ');
      String monthName = dateComponents[0];
      int day = int.parse(dateComponents[1]);
      
      Map<String, int> months = {
        "January": 1, "February": 2, "March": 3, "April": 4, "May": 5, "June": 6,
        "July": 7, "August": 8, "September": 9, "October": 10, "November": 11, "December": 12
      };
      
      int month = months[monthName] ?? 1;
      int year = DateTime.now().year; 

      int hour = 0;
      int minute = 0;

      if (timePart.contains("AM") || timePart.contains("PM")) {
        bool isPM = timePart.contains("PM");
        String cleanTime = timePart.replaceAll(RegExp(r'[A-Z]'), '').trim(); 
        List<String> timeSplit = cleanTime.split(':');
        hour = int.parse(timeSplit[0]);
        minute = int.parse(timeSplit[1]);

        if (isPM && hour != 12) hour += 12;
        if (!isPM && hour == 12) hour = 0; 
      } else {
        List<String> timeSplit = timePart.split(':');
        hour = int.parse(timeSplit[0]);
        minute = int.parse(timeSplit[1]);
      }
      
      return DateTime(year, month, day, hour, minute);
    } catch (e) {
      return null;
    }
  }

  // --- MAP LAUNCHER (Updated) ---
  Future<void> _launchMaps() async {
    Uri googleMapsUrl;

    // Option A: GPS (New Matches)
    if (match.latitude != null && match.longitude != null) {
      googleMapsUrl = Uri.parse("https://www.google.com/maps/search/?api=1&query=${match.latitude},${match.longitude}");
    } 
    // Option B: Text (Old Matches)
    else {
      googleMapsUrl = Uri.parse("https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(match.venue)}");
    }
    
    try {
      if (await canLaunchUrl(googleMapsUrl)) {
        await launchUrl(googleMapsUrl, mode: LaunchMode.externalApplication);
      } else {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Could not open Maps"), backgroundColor: Colors.red));
      }
    } catch (e) {
      debugPrint("Map Error: $e");
    }
  }

  Future<void> _addToNotificationsCollection({
    required String recipientId,
    required String action, 
    required String type,   
    String? customTarget,
    String? overrideName,  
    String? overridePhoto, 
  }) async {
    if (recipientId == _currentUserId) return;

    try {
      DocumentSnapshot userDoc = await FirebaseFirestore.instance.collection('users').doc(_currentUserId).get();
      String nameToSend = overrideName ?? (userDoc.exists ? (userDoc['name'] ?? 'Someone') : 'Someone');
      String? photoToSend = overridePhoto ?? (userDoc.exists ? userDoc['photoUrl'] : null);

      await FirebaseFirestore.instance.collection('notifications').add({
        'recipientId': recipientId, 
        'senderName': nameToSend,        
        'senderPhotoUrl': photoToSend,
        'action': action,
        'target': customTarget ?? match.sport, 
        'matchId': type == 'cancel' ? '' : match.id, 
        'createdAt': FieldValue.serverTimestamp(),
        'isRead': false,
        'type': type,
      });
    } catch (e) {
      debugPrint("Notification Error: $e");
    }
  }

  Future<void> _joinMatch() async {
    if (_currentUserId.isEmpty) return;
    setState(() => _isLoading = true);
    
    try {
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        DocumentReference matchRef = FirebaseFirestore.instance.collection('matches').doc(match.id);
        DocumentSnapshot snapshot = await transaction.get(matchRef);

        if (!snapshot.exists) throw Exception("Match no longer exists!");
        
        int currentPlayers = snapshot['currentPlayers'];
        int totalSlots = snapshot['totalSlots'];
        List<dynamic> joinedIds = snapshot['joinedUserIds'];

        if (currentPlayers >= totalSlots) throw Exception("Game is full!");
        if (joinedIds.contains(_currentUserId)) throw Exception("You have already joined!");

        transaction.update(matchRef, {
          'currentPlayers': currentPlayers + 1,
          'joinedUserIds': FieldValue.arrayUnion([_currentUserId])
        });
      });

      await _addToNotificationsCollection(
        recipientId: match.hostId, 
        action: 'joined your', 
        type: 'join'
      );

      if (match.currentPlayers + 1 == match.totalSlots) {
        await _addToNotificationsCollection(
          recipientId: match.hostId, 
          action: 'is now', 
          customTarget: 'Full! 🏆', 
          type: 'full',
          overrideName: match.sport,                
          overridePhoto: _getSportAsset(match.sport) 
        );
      }

      setState(() {
        match = MatchModel(
          id: match.id, sport: match.sport, title: match.title, time: match.time, venue: match.venue,
          address: match.address, latitude: match.latitude, longitude: match.longitude,
          currentPlayers: match.currentPlayers + 1, totalSlots: match.totalSlots, notes: match.notes,
          hostId: match.hostId, joinedUserIds: [...match.joinedUserIds, _currentUserId],
        );
      });
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Success! ⚽"), backgroundColor: Colors.green));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Failed: $e"), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _leaveOrDeleteMatch() async {
    bool isHost = match.hostId == _currentUserId;
    String action = isHost ? "Delete" : "Leave";

    bool? confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("$action Match?"),
        content: Text(isHost 
          ? "This will cancel the event entirely. All players will be notified." 
          : "Are you sure you want to drop out?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () => Navigator.pop(context, true), 
            child: Text(action),
          ),
        ],
      ),
    );

    if (confirm != true) return;
    setState(() => _isLoading = true);

    try {
      if (isHost) {
        List<String> playersToNotify = List.from(match.joinedUserIds);
        playersToNotify.remove(_currentUserId); 

        for (String playerId in playersToNotify) {
          await _addToNotificationsCollection(
            recipientId: playerId, 
            action: 'cancelled the', 
            type: 'cancel'
          );
        }

        await FirebaseFirestore.instance.collection('matches').doc(match.id).delete();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Match Cancelled & Players Notified")));
          Navigator.pop(context); 
        }

      } else {
        await FirebaseFirestore.instance.collection('matches').doc(match.id).update({
          'currentPlayers': FieldValue.increment(-1),
          'joinedUserIds': FieldValue.arrayRemove([_currentUserId]),
        });

        await _addToNotificationsCollection(
          recipientId: match.hostId, 
          action: 'left your', 
          type: 'leave'
        );
        
        setState(() {
          List<String> newIds = List.from(match.joinedUserIds)..remove(_currentUserId);
          match = MatchModel(
            id: match.id, sport: match.sport, title: match.title, time: match.time, venue: match.venue,
            address: match.address, latitude: match.latitude, longitude: match.longitude,
            currentPlayers: match.currentPlayers - 1, totalSlots: match.totalSlots, notes: match.notes,
            hostId: match.hostId, joinedUserIds: newIds,
          );
        });
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("You left the match")));
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _getSportAsset(String sport) {
    switch (sport.toLowerCase()) {
      case 'futsal': case 'football': case 'soccer': return 'assets/images/football.png';
      case 'badminton': return 'assets/images/badminton.png';
      case 'basketball': return 'assets/images/basketball.png';
      case 'chess': return 'assets/images/chess.png';
      case 'hockey': return 'assets/images/hockey.png';
      case 'rugby': return 'assets/images/rugby.png';
      case 'tennis': return 'assets/images/tennis.png';
      case 'ping pong': case 'table tennis': return 'assets/images/pingpong.png';
      default: return 'assets/images/others.png'; 
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color cardColor = Theme.of(context).cardTheme.color ?? Colors.white;
    final Color textColor = isDark ? Colors.white : Colors.black87;
    final Color subTextColor = isDark ? Colors.grey[400]! : Colors.grey[600]!;

    bool isHost = match.hostId == _currentUserId;
    bool isJoined = match.joinedUserIds.contains(_currentUserId);
    bool isFull = match.currentPlayers >= match.totalSlots;

    DateTime? matchDate = _parseMatchDate(match.time);
    bool isExpired = matchDate != null && matchDate.isBefore(DateTime.now());

    String btnText = "Join Now";
    Color btnColor = const Color(0xFF00509D);
    VoidCallback? btnAction = () => _showJoinDialog(); 

    if (isExpired) {
      btnText = "Match Ended";
      btnColor = Colors.grey; 
      btnAction = null; 
    } else if (isHost) {
      btnText = "Cancel Event";
      btnColor = Colors.red;
      btnAction = () => _leaveOrDeleteMatch();
    } else if (isJoined) {
      btnText = "Leave Match";
      btnColor = Colors.redAccent;
      btnAction = () => _leaveOrDeleteMatch();
    } else if (isFull) {
      btnText = "Match Full";
      btnColor = Colors.grey;
      btnAction = null; 
    }

    return Scaffold(
      backgroundColor: cardColor, 
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 280,
            pinned: true,
            backgroundColor: const Color(0xFF00509D),
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topRight, end: Alignment.bottomLeft,
                        colors: [Color(0xFF00509D), Color(0xFF002040)],
                      ),
                    ),
                  ),
                  Center(
                    child: Hero(
                      tag: "sport_img_${match.id}",
                      child: SizedBox(
                        width: 220, 
                        height: 220,
                        child: Image.asset(
                          _getSportAsset(match.sport),
                          fit: BoxFit.contain, 
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            leading: IconButton(
              icon: const CircleAvatar(backgroundColor: Colors.white24, child: Icon(Icons.arrow_back, color: Colors.white)),
              onPressed: () => Navigator.pop(context),
            ),
          ),

          SliverToBoxAdapter(
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: cardColor, 
                borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(match.title, style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, height: 1.1, color: textColor)),
                  const SizedBox(height: 10),
                  
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5), 
                        decoration: BoxDecoration(color: isDark ? const Color(0xFF00509D) : const Color(0xFFE3F2FD), borderRadius: BorderRadius.circular(8)), 
                        child: Text(match.sport, style: TextStyle(color: isDark ? Colors.white : const Color(0xFF00509D), fontWeight: FontWeight.bold))
                      ),
                      const SizedBox(width: 10),
                      Text("•  ${match.smartTime}", style: TextStyle(color: subTextColor, fontWeight: FontWeight.w600)),
                    ],
                  ),
                  const SizedBox(height: 30),

                  Row(
                    children: [
                      _buildStatBox(context, Icons.people, "${match.currentPlayers}/${match.totalSlots}", "Players"),
                      const SizedBox(width: 15),
                      
                      // --- CLICKABLE VENUE BOX ---
                      Expanded(
                        child: InkWell(
                          onTap: _launchMaps,
                          borderRadius: BorderRadius.circular(16),
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8F9FE), 
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: const Color(0xFF00C9A7).withOpacity(0.5), width: 1.5),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(Icons.location_on, color: Color(0xFF00C9A7)), 
                                    const SizedBox(width: 5),
                                    const Text("Get Directions", style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Color(0xFF00C9A7))),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                // Short Name
                                Text(match.venue, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: textColor)),
                                // Long Address (if available)
                                if (match.address.isNotEmpty)
                                  Text(match.address, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: subTextColor, fontSize: 11, height: 1.2)),
                              ],
                            ),
                          ),
                        ),
                      ),
                      // ---------------------------
                    ],
                  ),

                  const SizedBox(height: 30),

                  Text("Who is Playing?", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: textColor)),
                  const SizedBox(height: 15),
                  _buildParticipantsList(context),

                  const SizedBox(height: 30),
                  Text("Rules & Notes", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: textColor)),
                  const SizedBox(height: 10),
                  Text(match.notes.isEmpty ? "No special rules." : match.notes, style: TextStyle(color: subTextColor, height: 1.6)),
                  
                  const SizedBox(height: 100),
                ],
              ),
            ),
          ),
        ],
      ),

      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: Padding(
        padding: const EdgeInsets.all(20),
        child: GestureDetector(
          onTapDown: (_) => _btnController.forward(),
          onTapUp: (_) => _btnController.reverse(),
          child: ScaleTransition(
            scale: _btnScale,
            child: SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: btnAction, 
                style: ElevatedButton.styleFrom(
                  backgroundColor: (isFull && !isJoined && !isHost && !isExpired) ? Colors.grey : btnColor,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 8,
                ),
                child: _isLoading 
                  ? const CircularProgressIndicator(color: Colors.white) 
                  : Text(
                      btnText,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white),
                    ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // --- PARTICIPANT LIST (Restored) ---
  Widget _buildParticipantsList(BuildContext context) {
    int realUserCount = match.joinedUserIds.length;
    int guestCount = match.currentPlayers - realUserCount;
    if (guestCount < 0) guestCount = 0;
    
    int totalItems = realUserCount + guestCount;
    bool isDark = Theme.of(context).brightness == Brightness.dark;

    return SizedBox(
      height: 70,
      child: FutureBuilder<QuerySnapshot>(
        future: FirebaseFirestore.instance.collection('users')
          .where(FieldPath.documentId, whereIn: match.joinedUserIds.take(10).toList())
          .get(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) return const SizedBox();
          
          var users = snapshot.data?.docs ?? [];
          int fetchedCount = users.length;
          int displayTotal = fetchedCount + guestCount;

          return ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: displayTotal,
            itemBuilder: (context, index) {
              if (index < fetchedCount) {
                var doc = users[index]; 
                var data = doc.data() as Map<String, dynamic>;
                
                return Padding(
                  padding: const EdgeInsets.only(right: 15),
                  child: InkWell(
                    onTap: () {
                      Navigator.push(context, FancyRoute(page: UserProfileView(userId: doc.id)));
                    },
                    borderRadius: BorderRadius.circular(45), 
                    child: Column(
                      children: [
                        Container(
                          width: 45, height: 45,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: isDark ? Colors.grey[700] : Colors.grey[200],
                            border: Border.all(color: const Color(0xFF00C9A7), width: 2),
                            image: (data['photoUrl'] != null && data['photoUrl'] != "")
                                ? DecorationImage(image: NetworkImage(data['photoUrl']), fit: BoxFit.cover) : null,
                          ),
                          child: (data['photoUrl'] == null || data['photoUrl'] == "") 
                              ? Center(child: Text(data['name'][0].toUpperCase(), style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF00509D)))) : null,
                        ),
                        const SizedBox(height: 5),
                        Text(data['name'].split(" ")[0], style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: isDark ? Colors.white70 : Colors.black)),
                      ],
                    ),
                  ),
                );
              } else {
                return Padding(
                  padding: const EdgeInsets.only(right: 15),
                  child: Column(
                    children: [
                      Container(
                        width: 45, height: 45,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: isDark ? Colors.grey[800] : Colors.grey[100],
                          border: Border.all(color: isDark ? Colors.grey[700]! : Colors.grey.shade300, width: 2),
                        ),
                        child: Icon(Icons.person_outline, color: Colors.grey.shade400),
                      ),
                      const SizedBox(height: 5),
                      Text("Guest", style: TextStyle(fontSize: 10, color: isDark ? Colors.white60 : Colors.grey)),
                    ],
                  ),
                );
              }
            },
          );
        },
      ),
    );
  }

  Widget _buildStatBox(BuildContext context, IconData icon, String title, String subtitle) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8F9FE), 
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: isDark ? Colors.black26 : Colors.grey.shade100),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: const Color(0xFF00509D)),
            const SizedBox(height: 8),
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: isDark ? Colors.white : Colors.black)),
            Text(subtitle, style: TextStyle(color: isDark ? Colors.grey[400] : Colors.grey[500], fontSize: 12)),
          ],
        ),
      ),
    );
  }

  void _showJoinDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Join Match"),
        content: const Text("Confirm you want to join this game?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("Cancel")),
          ElevatedButton(onPressed: () { Navigator.pop(context); _joinMatch(); }, child: const Text("Join")),
        ],
      ),
    );
  }
}
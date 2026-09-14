// File: lib/my_games_screen.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'match_model.dart';
import 'match_card.dart';
import 'skeleton_match_card.dart';

class MyGamesScreen extends StatefulWidget {
  const MyGamesScreen({super.key});

  @override
  State<MyGamesScreen> createState() => _MyGamesScreenState();
}

class _MyGamesScreenState extends State<MyGamesScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final String _currentUserId = FirebaseAuth.instance.currentUser?.uid ?? "";
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // --- LOGIC: LEAVE OR DELETE MATCH ---
  Future<void> _handleLeaveOrDelete(MatchModel match) async {
    bool isHost = match.hostId == _currentUserId;
    String action = isHost ? "Delete" : "Leave";

    bool? confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("$action Match?"),
        content: Text(isHost 
          ? "This will cancel the game for everyone." 
          : "Are you sure you want to leave this game?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text("Cancel")),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true), 
            child: Text(action, style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isLoading = true);

    try {
      if (isHost) {
        await FirebaseFirestore.instance.collection('matches').doc(match.id).delete();
      } else {
        await FirebaseFirestore.instance.collection('matches').doc(match.id).update({
          'currentPlayers': FieldValue.increment(-1),
          'joinedUserIds': FieldValue.arrayRemove([_currentUserId]),
        });
      }
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Match $action" "d successfully")));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  DateTime _parseDate(String dateStr) {
    try {
      DateFormat format = DateFormat('MMMM d, h:mm a');
      DateTime parsed = format.parse(dateStr);
      DateTime now = DateTime.now();
      int year = now.year;
      if (parsed.month < now.month && (now.month - parsed.month) > 6) {
        year++; 
      }
      return DateTime(year, parsed.month, parsed.day, parsed.hour, parsed.minute);
    } catch (e) {
      return DateTime(2099);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color bgColor = Theme.of(context).scaffoldBackgroundColor;
    
    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: const Text("My Games", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        centerTitle: true,
        elevation: 0,
        // --- FIXED: ADDED GRADIENT HEADER ---
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [Color(0xFF00509D), Color(0xFF003060)], 
            ),
          ),
        ),
        // ------------------------------------
        
        // --- FIXED: UPDATED TAB COLORS FOR DARK BACKGROUND ---
        bottom: TabBar(
          controller: _tabController,
          labelColor: Colors.white,            // Active Text: White
          unselectedLabelColor: Colors.white60, // Inactive Text: Faded White
          indicatorColor: const Color(0xFF00C9A7), // Teal Indicator (Pops nicely on blue)
          indicatorWeight: 3,
          labelStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
          tabs: const [
            Tab(text: "Upcoming"),
            Tab(text: "History"),
          ],
        ),
      ),
      
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator())
        : StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('matches')
                .where('joinedUserIds', arrayContains: _currentUserId)
                .snapshots(),
            builder: (context, snapshot) {
              
              if (snapshot.connectionState == ConnectionState.waiting) {
                return ListView.builder(padding: const EdgeInsets.all(16), itemCount: 4, itemBuilder: (context, index) => const SkeletonMatchCard());
              }

              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return _buildEmptyState("You haven't joined any matches yet.", Icons.sports_handball);
              }

              List<MatchModel> allMatches = snapshot.data!.docs
                  .map((doc) => MatchModel.fromFirestore(doc))
                  .toList();

              List<MatchModel> upcoming = [];
              List<MatchModel> history = [];
              DateTime now = DateTime.now();

              for (var match in allMatches) {
                DateTime matchDate = _parseDate(match.time);
                if (matchDate.isAfter(now)) {
                  upcoming.add(match);
                } else {
                  history.add(match);
                }
              }

              upcoming.sort((a, b) => _parseDate(a.time).compareTo(_parseDate(b.time)));
              history.sort((a, b) => _parseDate(b.time).compareTo(_parseDate(a.time)));

              return TabBarView(
                controller: _tabController,
                children: [
                  upcoming.isEmpty 
                      ? _buildEmptyState("No upcoming games.", Icons.event_busy)
                      : _buildMatchList(upcoming, allowCancel: true), 

                  history.isEmpty 
                      ? _buildEmptyState("No game history yet.", Icons.history)
                      : _buildMatchList(history, allowCancel: false), 
                ],
              );
            },
          ),
    );
  }

  Widget _buildMatchList(List<MatchModel> matches, {required bool allowCancel}) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: matches.length,
      itemBuilder: (context, index) {
        final match = matches[index];
        bool isHost = match.hostId == _currentUserId;

        return Stack(
          children: [
            MatchCard(match: match),

            if (allowCancel)
              Positioned(
                top: 10,
                right: 10,
                child: GestureDetector(
                  onTap: () => _handleLeaveOrDelete(match),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Colors.red.withValues(alpha: 0.9),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(color: Colors.black.withValues(alpha: 0.2), blurRadius: 4, offset: const Offset(0, 2))
                      ]
                    ),
                    child: Icon(
                      isHost ? Icons.delete_outline : Icons.logout, 
                      color: Colors.white, 
                      size: 18
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildEmptyState(String message, IconData icon) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 80, color: Colors.grey[300]),
          const SizedBox(height: 15),
          Text(message, style: TextStyle(color: Colors.grey[500], fontSize: 16)),
        ],
      ),
    );
  }
}

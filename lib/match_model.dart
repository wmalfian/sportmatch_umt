// File: lib/match_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart'; // <--- NEW: Needed for date parsing

class MatchModel {
  final String id;
  final String sport;
  final String title;
  final String time; // Original String (e.g. "January 5, 8:00 PM")
  final String venue;
  final int currentPlayers;
  final int totalSlots;
  final String notes;
  final String hostId;
  final List<String> joinedUserIds;

  MatchModel({
    required this.id,
    required this.sport,
    required this.title,
    required this.time,
    required this.venue,
    required this.currentPlayers,
    required this.totalSlots,
    this.notes = "", 
    required this.hostId,
    this.joinedUserIds = const [],
  });

  // --- NEW: SMART DATE LOGIC ---
  String get smartTime {
    try {
      // 1. Parse the string back to a Date object
      // Format matches what we saved in HostMatchScreen: "MMMM d, h:mm a"
      DateFormat format = DateFormat('MMMM d, h:mm a');
      DateTime parsed = format.parse(time);
      
      // 2. Fix the Year (Since the string doesn't store year, DateFormat defaults to 1970)
      DateTime now = DateTime.now();
      parsed = DateTime(now.year, parsed.month, parsed.day, parsed.hour, parsed.minute);
      
      // Handle year rollover (e.g. It's Dec 2023, match is Jan 2024)
      if (parsed.month < now.month && (now.month - parsed.month) > 6) {
        parsed = DateTime(now.year + 1, parsed.month, parsed.day, parsed.hour, parsed.minute);
      }

      // 3. Calculate Difference
      final nowZero = DateTime(now.year, now.month, now.day);
      final parsedZero = DateTime(parsed.year, parsed.month, parsed.day);
      final diff = parsedZero.difference(nowZero).inDays;

      String timeOnly = DateFormat('h:mm a').format(parsed);

      if (diff == 0) {
        return "Today, $timeOnly";
      } else if (diff == 1) {
        return "Tomorrow, $timeOnly";
      } else if (diff > 1 && diff < 7) {
        // e.g. "Wednesday, 5:00 PM"
        return "${DateFormat('EEEE').format(parsed)}, $timeOnly";
      }
      
      // Fallback for dates far away: "Jan 5, 5:00 PM"
      return "${DateFormat('MMM d').format(parsed)}, $timeOnly";

    } catch (e) {
      // If parsing fails, just return the original string
      return time;
    }
  }
  // -----------------------------

  Map<String, dynamic> toMap() {
    return {
      'sport': sport,
      'title': title,
      'time': time,
      'venue': venue,
      'currentPlayers': currentPlayers,
      'totalSlots': totalSlots,
      'notes': notes,
      'hostId': hostId,
      'joinedUserIds': joinedUserIds,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }

  factory MatchModel.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return MatchModel(
      id: doc.id,
      sport: data['sport'] ?? 'Unknown',
      title: data['title'] ?? 'Untitled Match',
      time: data['time'] ?? '',
      venue: data['venue'] ?? 'Unknown Venue',
      currentPlayers: data['currentPlayers'] ?? 1,
      totalSlots: data['totalSlots'] ?? 10,
      notes: data['notes'] ?? '',
      hostId: data['hostId'] ?? '',
      joinedUserIds: List<String>.from(data['joinedUserIds'] ?? []),
    );
  }

  bool get isAlmostFull => currentPlayers >= (totalSlots - 1);
}
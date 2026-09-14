// File: lib/match_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';

class MatchModel {
  final String id;
  final String sport;
  final String title;
  final String time;
  final String venue;        // Short Name (e.g. Field A)
  final String address;      // Long Address (e.g. 123 Jalan UMT...)
  final double? latitude;    // GPS
  final double? longitude;   // GPS
  final int totalSlots;
  final int currentPlayers;
  final String notes;
  final String hostId;
  final List<String> joinedUserIds;

  MatchModel({
    required this.id,
    required this.sport,
    required this.title,
    required this.time,
    required this.venue,
    this.address = "",       
    this.latitude,           
    this.longitude,          
    required this.totalSlots,
    required this.currentPlayers,
    this.notes = '',
    required this.hostId,
    required this.joinedUserIds,
  });

  factory MatchModel.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return MatchModel(
      id: doc.id,
      sport: data['sport'] ?? 'Others',
      title: data['title'] ?? 'Untitled Match',
      time: data['time'] ?? '',
      venue: data['venue'] ?? 'Unknown Venue',
      address: data['address'] ?? '',
      latitude: data['latitude']?.toDouble(),
      longitude: data['longitude']?.toDouble(),
      totalSlots: data['totalSlots'] ?? 0,
      currentPlayers: data['currentPlayers'] ?? 0,
      notes: data['notes'] ?? '',
      hostId: data['hostId'] ?? '',
      joinedUserIds: List<String>.from(data['joinedUserIds'] ?? []),
    );
  }

  // Helper used in display
  String get smartTime => time; 
}

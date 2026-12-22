// File: lib/match_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'utils/match_date_utils.dart';

class MatchModel {
  final String id;
  final String sport;
  final String title;
  final String time;
  final DateTime? matchDateTime;
  final DateTime? createdAt;
  final String venue; // Short Name (e.g. Field A)
  final String address; // Full street address
  final double? latitude; // GPS
  final double? longitude; // GPS
  final int totalSlots;
  final int currentPlayers;
  final String notes;
  final String hostId;
  final List<String> joinedUserIds;
  final List<String> waitlistUserIds;
  final String skillLevel; // Casual, Beginner, Competitive
  final String environment; // Outdoor, Indoor
  final String allowedGender; // Any, Male Only, Female Only
  final int durationMinutes; // e.g. 60, 90, 120, 180
  final double feePerPlayer; // 0 = Free
  final Map<String, String> playerStatuses; // uid -> ready / on_the_way / late

  MatchModel({
    required this.id,
    required this.sport,
    required this.title,
    required this.time,
    this.matchDateTime,
    this.createdAt,
    required this.venue,
    this.address = '',
    this.latitude,
    this.longitude,
    required this.totalSlots,
    required this.currentPlayers,
    this.notes = '',
    required this.hostId,
    required this.joinedUserIds,
    this.waitlistUserIds = const [],
    this.skillLevel = 'Casual',
    this.environment = 'Outdoor',
    this.allowedGender = 'Any',
    this.durationMinutes = 120,
    this.feePerPlayer = 0.0,
    this.playerStatuses = const {},
  });

  factory MatchModel.fromFirestore(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? <String, dynamic>{};
    return MatchModel.fromMap(doc.id, data);
  }

  factory MatchModel.fromMap(String id, Map<String, dynamic> data) {
    final timeStr = (data['time'] ?? '').toString();
    final rawMatchDateTime = data['matchDateTime'];
    final rawCreatedAt = data['createdAt'];

    DateTime? parsedCreatedAt;
    if (rawCreatedAt is Timestamp) {
      parsedCreatedAt = rawCreatedAt.toDate();
    } else if (rawCreatedAt is DateTime) {
      parsedCreatedAt = rawCreatedAt;
    }

    DateTime? parsedMatchDateTime;
    if (rawMatchDateTime is Timestamp) {
      parsedMatchDateTime = rawMatchDateTime.toDate();
    } else if (rawMatchDateTime is DateTime) {
      parsedMatchDateTime = rawMatchDateTime;
    } else {
      parsedMatchDateTime = MatchDateUtils.parseMatchDate(
        timeStr,
        referenceNow: parsedCreatedAt,
      );
    }

    return MatchModel(
      id: id,
      sport: (data['sport'] ?? 'Others').toString(),
      title: (data['title'] ?? 'Untitled Match').toString(),
      time: timeStr,
      matchDateTime: parsedMatchDateTime,
      createdAt: parsedCreatedAt,
      venue: (data['venue'] ?? 'Unknown Venue').toString(),
      address: (data['address'] ?? '').toString(),
      latitude: (data['latitude'] as num?)?.toDouble(),
      longitude: (data['longitude'] as num?)?.toDouble(),
      totalSlots: (data['totalSlots'] as num?)?.toInt() ?? 0,
      currentPlayers: (data['currentPlayers'] as num?)?.toInt() ?? 0,
      notes: (data['notes'] ?? '').toString(),
      hostId: (data['hostId'] ?? '').toString(),
      joinedUserIds: data['joinedUserIds'] is List
          ? List<String>.from(data['joinedUserIds'] as List)
          : const [],
      waitlistUserIds: data['waitlistUserIds'] is List
          ? List<String>.from(data['waitlistUserIds'] as List)
          : const [],
      skillLevel: (data['skillLevel'] ?? 'Casual').toString(),
      environment: (data['environment'] ?? 'Outdoor').toString(),
      allowedGender: (data['allowedGender'] ?? 'Any').toString(),
      durationMinutes: (data['durationMinutes'] as num?)?.toInt() ?? 120,
      feePerPlayer: (data['feePerPlayer'] as num?)?.toDouble() ?? 0.0,
      playerStatuses: data['playerStatuses'] is Map
          ? (data['playerStatuses'] as Map).map(
              (k, v) => MapEntry(k.toString(), v.toString()),
            )
          : const {},
    );
  }

  String get feeLabel {
    if (feePerPlayer <= 0) return 'Free';
    return feePerPlayer % 1 == 0
        ? 'RM ${feePerPlayer.toInt()}'
        : 'RM ${feePerPlayer.toStringAsFixed(2)}';
  }

  /// Effective match [DateTime], preferring the structured timestamp and falling
  /// back to parsing [time] for legacy documents.
  DateTime? get effectiveDateTime =>
      matchDateTime ??
      MatchDateUtils.parseMatchDate(time, referenceNow: createdAt);

  /// Helper used in display.
  String get smartTime => time;

  MatchModel copyWith({
    String? sport,
    String? title,
    String? time,
    DateTime? matchDateTime,
    String? venue,
    String? address,
    double? latitude,
    double? longitude,
    int? totalSlots,
    int? currentPlayers,
    String? notes,
    List<String>? joinedUserIds,
    List<String>? waitlistUserIds,
    String? skillLevel,
    String? environment,
    String? allowedGender,
    int? durationMinutes,
    double? feePerPlayer,
    Map<String, String>? playerStatuses,
  }) {
    return MatchModel(
      id: id,
      sport: sport ?? this.sport,
      title: title ?? this.title,
      time: time ?? this.time,
      matchDateTime: matchDateTime ?? this.matchDateTime,
      createdAt: createdAt,
      venue: venue ?? this.venue,
      address: address ?? this.address,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      totalSlots: totalSlots ?? this.totalSlots,
      currentPlayers: currentPlayers ?? this.currentPlayers,
      notes: notes ?? this.notes,
      hostId: hostId,
      joinedUserIds: joinedUserIds ?? this.joinedUserIds,
      waitlistUserIds: waitlistUserIds ?? this.waitlistUserIds,
      skillLevel: skillLevel ?? this.skillLevel,
      environment: environment ?? this.environment,
      allowedGender: allowedGender ?? this.allowedGender,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      feePerPlayer: feePerPlayer ?? this.feePerPlayer,
      playerStatuses: playerStatuses ?? this.playerStatuses,
    );
  }
}

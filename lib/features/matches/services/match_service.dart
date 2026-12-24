import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:sportmatch_umt/core/models/match_model.dart';
import 'package:sportmatch_umt/core/utils/sport_assets.dart';
import 'package:sportmatch_umt/core/services/reminder_service.dart';
import 'package:sportmatch_umt/core/services/user_profile_cache.dart';

/// Centralizes match mutations, waitlist, chat, and notifications so Home,
/// My Games, and Details behave consistently and use Firestore transactions.
class MatchService {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  MatchService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _auth = auth ?? FirebaseAuth.instance;

  String get currentUserId => _auth.currentUser?.uid ?? '';

  Future<void> sendMatchNotification({
    required String recipientId,
    required MatchModel match,
    required String action,
    required String type,
    String? customTarget,
    String? overrideName,
    String? overridePhoto,
  }) async {
    if (recipientId.isEmpty || recipientId == currentUserId) return;

    try {
      String nameToSend = overrideName ?? 'Someone';
      String? photoToSend = overridePhoto;

      if (overrideName == null || overridePhoto == null) {
        final userDoc =
            await _firestore.collection('users').doc(currentUserId).get();
        if (userDoc.exists) {
          final data = userDoc.data();
          nameToSend = overrideName ?? (data?['name'] as String?) ?? 'Someone';
          photoToSend = overridePhoto ?? (data?['photoUrl'] as String?);
        }
      }

      await _firestore.collection('notifications').add({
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
      debugPrint('Notification Error: $e');
    }
  }

  /// Returns the current user's gender (`'Male'` / `'Female'`) or `''` if unset.
  Future<String> getCurrentUserGender() async {
    if (currentUserId.isEmpty) return '';
    try {
      final doc =
          await _firestore.collection('users').doc(currentUserId).get();
      if (!doc.exists) return '';
      return (doc.data()?['gender'] ?? '').toString().trim();
    } catch (_) {
      return '';
    }
  }

  /// Joins [match] inside a Firestore transaction and notifies the host.
  /// Returns the updated [MatchModel].
  Future<MatchModel> joinMatch(MatchModel match) async {
    if (currentUserId.isEmpty) {
      throw Exception('You must be logged in to join a match.');
    }

    final String userGender = await getCurrentUserGender();
    if (userGender.isEmpty) {
      throw Exception(
        'Please set your gender in Edit Profile before joining a match.',
      );
    }
    if (match.allowedGender == 'Male Only' && userGender != 'Male') {
      throw Exception('This match is for Male players only.');
    }
    if (match.allowedGender == 'Female Only' && userGender != 'Female') {
      throw Exception('This match is for Female players only.');
    }

    int updatedPlayers = match.currentPlayers;
    int txTotalSlots = match.totalSlots;
    List<String> updatedIds = List<String>.from(match.joinedUserIds);
    List<String> updatedWaitlist = List<String>.from(match.waitlistUserIds)
      ..remove(currentUserId);

    await _firestore.runTransaction((transaction) async {
      final matchRef = _firestore.collection('matches').doc(match.id);
      final snapshot = await transaction.get(matchRef);

      if (!snapshot.exists) {
        throw Exception('Match no longer exists!');
      }

      final data = snapshot.data()!;
      final int currentPlayers = (data['currentPlayers'] as num?)?.toInt() ?? 0;
      final int totalSlots = (data['totalSlots'] as num?)?.toInt() ?? 0;
      txTotalSlots = totalSlots;
      final List<dynamic> joinedIds = data['joinedUserIds'] ?? const [];

      if (currentPlayers >= totalSlots) {
        throw Exception('Game is full!');
      }
      if (joinedIds.contains(currentUserId)) {
        throw Exception('You have already joined!');
      }

      updatedPlayers = currentPlayers + 1;
      updatedIds = List<String>.from(joinedIds);
      if (!updatedIds.contains(currentUserId)) {
        updatedIds.add(currentUserId);
      }

      transaction.update(matchRef, {
        'currentPlayers': updatedPlayers,
        'joinedUserIds': FieldValue.arrayUnion([currentUserId]),
        'waitlistUserIds': FieldValue.arrayRemove([currentUserId]),
      });
    });

    await sendMatchNotification(
      recipientId: match.hostId,
      match: match,
      action: 'joined your',
      type: 'join',
    );

    if (updatedPlayers == txTotalSlots) {
      await sendMatchNotification(
        recipientId: match.hostId,
        match: match,
        action: 'is now',
        customTarget: 'Full! 🏆',
        type: 'full',
        overrideName: match.sport,
        overridePhoto: SportAssets.getAsset(match.sport),
      );
    }

    final updatedMatch = match.copyWith(
      currentPlayers: updatedPlayers,
      joinedUserIds: updatedIds,
      waitlistUserIds: updatedWaitlist,
    );
    await ReminderService.scheduleMatchReminder(updatedMatch);
    return updatedMatch;
  }

  /// Leaves [match] (or deletes it if current user is host) and sends
  /// notifications, including alerting waitlisted users if a slot opens up.
  Future<MatchModel?> leaveOrDeleteMatch(MatchModel match) async {
    if (currentUserId.isEmpty) {
      throw Exception('You must be logged in.');
    }

    final bool isHost = match.hostId == currentUserId;

    if (isHost) {
      final playersToNotify = List<String>.from(match.joinedUserIds)
        ..remove(currentUserId);

      String hostName = 'Host';
      String? hostPhoto;
      if (playersToNotify.isNotEmpty) {
        try {
          final userDoc =
              await _firestore.collection('users').doc(currentUserId).get();
          if (userDoc.exists) {
            hostName = (userDoc.data()?['name'] as String?) ?? 'Host';
            hostPhoto = userDoc.data()?['photoUrl'] as String?;
          }
        } catch (_) {}
      }

      for (final playerId in playersToNotify) {
        await sendMatchNotification(
          recipientId: playerId,
          match: match,
          action: 'cancelled the',
          type: 'cancel',
          overrideName: hostName,
          overridePhoto: hostPhoto,
        );
      }

      // Clean up messages subcollection before deleting the match document.
      try {
        while (true) {
          final messagesSnap = await _firestore
              .collection('matches')
              .doc(match.id)
              .collection('messages')
              .limit(450)
              .get();
          if (messagesSnap.docs.isEmpty) break;
          final batch = _firestore.batch();
          for (final msgDoc in messagesSnap.docs) {
            batch.delete(msgDoc.reference);
          }
          await batch.commit();
        }
      } catch (e) {
        debugPrint('Could not delete match chat messages: $e');
      }

      await _firestore.collection('matches').doc(match.id).delete();
      await ReminderService.cancelMatchReminder(match.id);
      return null;
    }

    int updatedPlayers = match.currentPlayers;
    List<String> updatedIds = List<String>.from(match.joinedUserIds);
    List<String> waitlistToNotify = [];
    bool wasFull = match.currentPlayers >= match.totalSlots;
    bool didLeave = false;

    await _firestore.runTransaction((transaction) async {
      final matchRef = _firestore.collection('matches').doc(match.id);
      final snapshot = await transaction.get(matchRef);
      if (!snapshot.exists) {
        throw Exception('Match no longer exists!');
      }

      final data = snapshot.data()!;
      final int currentPlayers = (data['currentPlayers'] as num?)?.toInt() ?? 0;
      final int totalSlots = (data['totalSlots'] as num?)?.toInt() ?? 0;
      final List<dynamic> joinedIds = data['joinedUserIds'] ?? const [];
      updatedIds = List<String>.from(joinedIds);
      if (!updatedIds.contains(currentUserId)) {
        updatedPlayers = currentPlayers;
        return;
      }

      didLeave = true;
      wasFull = currentPlayers >= totalSlots;
      waitlistToNotify = List<String>.from(data['waitlistUserIds'] ?? const []);
      updatedPlayers = currentPlayers > 0 ? currentPlayers - 1 : 0;
      updatedIds.remove(currentUserId);

      transaction.update(matchRef, {
        'currentPlayers': updatedPlayers,
        'joinedUserIds': FieldValue.arrayRemove([currentUserId]),
      });
    });

    if (didLeave) {
      await sendMatchNotification(
        recipientId: match.hostId,
        match: match,
        action: 'left your',
        type: 'leave',
      );

      if (wasFull && waitlistToNotify.isNotEmpty) {
        for (final waiterId in waitlistToNotify) {
          await sendMatchNotification(
            recipientId: waiterId,
            match: match,
            action: 'has an open slot!',
            customTarget: match.title,
            type: 'waitlist_open',
            overrideName: match.sport,
            overridePhoto: SportAssets.getAsset(match.sport),
          );
        }
      }
    }

    await ReminderService.cancelMatchReminder(match.id);
    return match.copyWith(
      currentPlayers: updatedPlayers,
      joinedUserIds: updatedIds,
    );
  }

  /// Toggles the current user on [match]'s waitlist.
  Future<MatchModel> toggleWaitlist(MatchModel match) async {
    if (currentUserId.isEmpty) {
      throw Exception('You must be logged in.');
    }

    final bool isWaitlisted = match.waitlistUserIds.contains(currentUserId);
    final matchRef = _firestore.collection('matches').doc(match.id);

    if (isWaitlisted) {
      await matchRef.update({
        'waitlistUserIds': FieldValue.arrayRemove([currentUserId]),
      });
      final updated = List<String>.from(match.waitlistUserIds)
        ..remove(currentUserId);
      return match.copyWith(waitlistUserIds: updated);
    } else {
      final String userGender = await getCurrentUserGender();
      if (userGender.isEmpty) {
        throw Exception(
          'Please set your gender in Edit Profile before joining a waitlist.',
        );
      }
      if (match.allowedGender == 'Male Only' && userGender != 'Male') {
        throw Exception('This match is for Male players only.');
      }
      if (match.allowedGender == 'Female Only' && userGender != 'Female') {
        throw Exception('This match is for Female players only.');
      }

      await matchRef.update({
        'waitlistUserIds': FieldValue.arrayUnion([currentUserId]),
      });
      await sendMatchNotification(
        recipientId: match.hostId,
        match: match,
        action: 'joined the waitlist for',
        customTarget: match.title,
        type: 'waitlist',
      );
      final updated = [...match.waitlistUserIds, currentUserId];
      return match.copyWith(waitlistUserIds: updated);
    }
  }

  /// Updates an existing match hosted by the current user and notifies joined players.
  Future<MatchModel> updateMatch({
    required MatchModel existingMatch,
    required String sport,
    required String title,
    required String time,
    required DateTime matchDateTime,
    required String venue,
    required String address,
    double? latitude,
    double? longitude,
    required int totalSlots,
    int? currentPlayers,
    required String notes,
    required String skillLevel,
    required String environment,
    String allowedGender = 'Any',
    int durationMinutes = 120,
    double feePerPlayer = 0.0,
    bool isPrivate = false,
  }) async {
    if (currentUserId.isEmpty || existingMatch.hostId != currentUserId) {
      throw Exception('Only the host can edit this match.');
    }

    final int requestedPlayers = currentPlayers ?? existingMatch.currentPlayers;

    String hostName = existingMatch.hostName;
    String hostPhoto = existingMatch.hostPhotoUrl;
    try {
      final hostDoc =
          await _firestore.collection('users').doc(currentUserId).get();
      if (hostDoc.exists) {
        final hData = hostDoc.data();
        final fetchedName = (hData?['name'] as String?)?.trim() ?? '';
        final fetchedPhoto = (hData?['photoUrl'] as String?)?.trim() ?? '';
        if (fetchedName.isNotEmpty) hostName = fetchedName;
        hostPhoto = fetchedPhoto;
        UserProfileCache.update(
          currentUserId,
          name: hostName.isNotEmpty ? hostName : 'Player',
          photoUrl: hostPhoto,
        );
      }
    } catch (_) {}

    final matchRef = _firestore.collection('matches').doc(existingMatch.id);
    List<String> liveJoined = List<String>.from(existingMatch.joinedUserIds);
    int finalPlayerCount = requestedPlayers;
    int finalTotalSlots = totalSlots;

    await _firestore.runTransaction((transaction) async {
      final snap = await transaction.get(matchRef);
      if (!snap.exists) {
        throw Exception('Match no longer exists.');
      }
      final data = snap.data()!;
      if (data['hostId'] != currentUserId) {
        throw Exception('Only the host can edit this match.');
      }
      liveJoined = List<String>.from(data['joinedUserIds'] ?? const []);
      final int liveCurrentPlayers =
          (data['currentPlayers'] as num?)?.toInt() ?? liveJoined.length;

      finalPlayerCount = currentPlayers != null
          ? requestedPlayers
          : liveCurrentPlayers;
      if (finalPlayerCount < liveJoined.length) {
        finalPlayerCount = liveJoined.length;
      }
      if (finalTotalSlots < finalPlayerCount) {
        finalTotalSlots = finalPlayerCount;
      }

      transaction.update(matchRef, {
        'sport': sport,
        'title': title,
        'time': time,
        'matchDateTime': Timestamp.fromDate(matchDateTime),
        'venue': venue,
        'address': address,
        'latitude': latitude,
        'longitude': longitude,
        'totalSlots': finalTotalSlots,
        'currentPlayers': finalPlayerCount,
        'notes': notes,
        'skillLevel': skillLevel,
        'environment': environment,
        'allowedGender': allowedGender,
        'durationMinutes': durationMinutes,
        'feePerPlayer': feePerPlayer,
        'isPrivate': isPrivate,
        if (hostName.isNotEmpty) 'hostName': hostName,
        'hostPhotoUrl': hostPhoto,
      });
    });

    final playersToNotify = List<String>.from(liveJoined)
      ..remove(currentUserId);
    final String notifyName = hostName.isNotEmpty ? hostName : 'Host';
    for (final playerId in playersToNotify) {
      await sendMatchNotification(
        recipientId: playerId,
        match: existingMatch,
        action: 'updated details for',
        customTarget: title,
        type: 'update',
        overrideName: notifyName,
        overridePhoto: hostPhoto,
      );
    }

    final updatedMatch = existingMatch.copyWith(
      sport: sport,
      title: title,
      time: time,
      matchDateTime: matchDateTime,
      venue: venue,
      address: address,
      latitude: latitude,
      longitude: longitude,
      clearCoordinates: latitude == null || longitude == null,
      totalSlots: finalTotalSlots,
      currentPlayers: finalPlayerCount,
      joinedUserIds: liveJoined,
      notes: notes,
      hostName: hostName,
      hostPhotoUrl: hostPhoto,
      skillLevel: skillLevel,
      environment: environment,
      allowedGender: allowedGender,
      durationMinutes: durationMinutes,
      feePerPlayer: feePerPlayer,
      isPrivate: isPrivate,
    );
    await ReminderService.scheduleMatchReminder(updatedMatch);
    return updatedMatch;
  }

  /// Sends a chat message or pre-match question to `matches/{matchId}/messages`
  /// and notifies the host (for Q&A) or joined squad members (for chat).
  Future<void> sendChatMessage({
    required String matchId,
    required String text,
    bool isQuestion = false,
    MatchModel? match,
  }) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || currentUserId.isEmpty) return;

    String senderName = 'Player';
    String senderPhotoUrl = '';
    try {
      final userDoc =
          await _firestore.collection('users').doc(currentUserId).get();
      if (userDoc.exists) {
        final data = userDoc.data();
        senderName = (data?['name'] ?? 'Player').toString();
        senderPhotoUrl = (data?['photoUrl'] ?? '').toString();
      }
    } catch (_) {}

    await _firestore
        .collection('matches')
        .doc(matchId)
        .collection('messages')
        .add({
      'senderId': currentUserId,
      'senderName': senderName,
      'senderPhotoUrl': senderPhotoUrl,
      'text': trimmed,
      'isQuestion': isQuestion,
      'createdAt': FieldValue.serverTimestamp(),
    });

    if (match != null && isQuestion) {
      await sendMatchNotification(
        recipientId: match.hostId,
        match: match,
        action: 'asked a question on',
        customTarget: match.title,
        type: 'question',
        overrideName: senderName,
        overridePhoto: senderPhotoUrl,
      );
    }
  }

  /// Deletes a chat message in `matches/{matchId}/messages` (host/admin only).
  Future<void> deleteChatMessage(String matchId, String messageId) async {
    await _firestore
        .collection('matches')
        .doc(matchId)
        .collection('messages')
        .doc(messageId)
        .delete();
  }

  /// Updates the current player's attendance status on a match
  /// (e.g., `'ready'`, `'on_the_way'`, `'late'`) and notifies the host.
  Future<MatchModel> setPlayerStatus(MatchModel match, String status) async {
    if (currentUserId.isEmpty) {
      throw Exception('You must be logged in.');
    }
    final updatedStatuses = Map<String, String>.from(match.playerStatuses);
    updatedStatuses[currentUserId] = status;

    await _firestore.collection('matches').doc(match.id).update({
      'playerStatuses.$currentUserId': status,
    });

    if (status == 'on_the_way' || status == 'late') {
      await sendMatchNotification(
        recipientId: match.hostId,
        match: match,
        action: status == 'on_the_way'
            ? 'is on the way to'
            : 'is running late for',
        customTarget: match.title,
        type: 'status',
      );
    }

    return match.copyWith(playerStatuses: updatedStatuses);
  }

  /// Gives post-match "Good Sport" kudos to [targetUserId] for [matchId]
  /// and notifies the recipient.
  Future<void> sendKudos({
    required String matchId,
    required String targetUserId,
    MatchModel? match,
  }) async {
    if (currentUserId.isEmpty || targetUserId == currentUserId) return;
    final docId = '${matchId}_${currentUserId}_$targetUserId';
    await _firestore.collection('kudos').doc(docId).set({
      'matchId': matchId,
      'giverId': currentUserId,
      'targetUserId': targetUserId,
      'createdAt': FieldValue.serverTimestamp(),
    });

    if (match != null) {
      await sendMatchNotification(
        recipientId: targetUserId,
        match: match,
        action: 'sent you Good Sport kudos for',
        customTarget: match.title,
        type: 'kudos',
      );
    }
  }

  /// Returns the set of user IDs that the current user already gave kudos to in [matchId].
  Future<Set<String>> getGivenKudosForMatch(String matchId) async {
    if (currentUserId.isEmpty) return const {};
    try {
      final snap = await _firestore
          .collection('kudos')
          .where('matchId', isEqualTo: matchId)
          .where('giverId', isEqualTo: currentUserId)
          .get();
      return snap.docs
          .map((d) => (d.data()['targetUserId'] ?? '').toString())
          .where((id) => id.isNotEmpty)
          .toSet();
    } catch (_) {
      return const {};
    }
  }

  /// Removes [playerId] from [match] when called by the host and notifies them.
  Future<MatchModel> removePlayerAsHost(
    MatchModel match,
    String playerId,
  ) async {
    if (currentUserId.isEmpty || match.hostId != currentUserId) {
      throw Exception('Only the host can remove players.');
    }
    if (playerId == currentUserId) {
      throw Exception('Host cannot remove themselves.');
    }

    int updatedPlayers = match.currentPlayers;
    List<String> updatedIds = List<String>.from(match.joinedUserIds);
    List<String> waitlistToNotify = const [];
    bool wasFull = false;
    bool didRemove = false;
    await _firestore.runTransaction((transaction) async {
      final matchRef = _firestore.collection('matches').doc(match.id);
      final snapshot = await transaction.get(matchRef);
      if (!snapshot.exists) throw Exception('Match no longer exists!');

      final data = snapshot.data()!;
      final List<dynamic> joinedIds = data['joinedUserIds'] ?? const [];
      final int currentPlayers = (data['currentPlayers'] as num?)?.toInt() ?? 0;
      final int totalSlots = (data['totalSlots'] as num?)?.toInt() ?? 0;
      updatedIds = List<String>.from(joinedIds);
      if (!updatedIds.contains(playerId)) {
        updatedPlayers = currentPlayers;
        return;
      }

      didRemove = true;
      wasFull = currentPlayers >= totalSlots;
      waitlistToNotify = List<String>.from(data['waitlistUserIds'] ?? const []);
      updatedIds.remove(playerId);
      updatedPlayers = currentPlayers > 0 ? currentPlayers - 1 : 0;

      transaction.update(matchRef, {
        'currentPlayers': updatedPlayers,
        'joinedUserIds': FieldValue.arrayRemove([playerId]),
      });
    });

    if (didRemove) {
      await sendMatchNotification(
        recipientId: playerId,
        match: match,
        action: 'removed you from',
        customTarget: match.title,
        type: 'removed',
      );

      if (wasFull && waitlistToNotify.isNotEmpty) {
        for (final waiterId in waitlistToNotify) {
          await sendMatchNotification(
            recipientId: waiterId,
            match: match,
            action: 'has an open slot!',
            customTarget: match.title,
            type: 'waitlist_open',
            overrideName: match.sport,
            overridePhoto: SportAssets.getAsset(match.sport),
          );
        }
      }
    }

    return match.copyWith(
      currentPlayers: updatedPlayers,
      joinedUserIds: updatedIds,
    );
  }

  /// Submits a moderation report to Firestore `reports`.
  Future<void> reportContent({
    required String targetType, // 'match' or 'user'
    required String targetId,
    required String reason,
  }) async {
    if (currentUserId.isEmpty) throw Exception('You must be logged in.');
    await _firestore.collection('reports').add({
      'reporterId': currentUserId,
      'targetType': targetType,
      'targetId': targetId,
      'reason': reason,
      'createdAt': FieldValue.serverTimestamp(),
      'status': 'open',
    });
  }

  /// Blocks [targetUserId] for the current user.
  Future<void> blockUser(String targetUserId) async {
    if (currentUserId.isEmpty || targetUserId == currentUserId) return;
    await _firestore.collection('users').doc(currentUserId).set({
      'blockedUserIds': FieldValue.arrayUnion([targetUserId]),
    }, SetOptions(merge: true));
  }

  /// Unblocks [targetUserId] for the current user.
  Future<void> unblockUser(String targetUserId) async {
    if (currentUserId.isEmpty) return;
    await _firestore.collection('users').doc(currentUserId).set({
      'blockedUserIds': FieldValue.arrayRemove([targetUserId]),
    }, SetOptions(merge: true));
  }

  /// Returns the current user's blocked user IDs.
  Future<List<String>> getBlockedUserIds() async {
    if (currentUserId.isEmpty) return const [];
    try {
      final doc = await _firestore.collection('users').doc(currentUserId).get();
      if (!doc.exists) return const [];
      return List<String>.from(doc.data()?['blockedUserIds'] ?? const []);
    } catch (_) {
      return const [];
    }
  }

  /// Fetches user documents for [userIds] safely, chunking into groups of 10.
  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> fetchUsersByIds(
    List<String> userIds,
  ) async {
    final cleanIds =
        userIds.where((id) => id.trim().isNotEmpty).toSet().toList();
    if (cleanIds.isEmpty) return const [];

    final List<QueryDocumentSnapshot<Map<String, dynamic>>> results = [];
    for (var i = 0; i < cleanIds.length; i += 10) {
      final chunk = cleanIds.sublist(
        i,
        i + 10 > cleanIds.length ? cleanIds.length : i + 10,
      );
      final snap = await _firestore
          .collection('users')
          .where(FieldPath.documentId, whereIn: chunk)
          .get();
      results.addAll(snap.docs);
    }
    return results;
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

/// Lightweight cached display info for a user (name + avatar URL).
class CachedUserProfile {
  final String name;
  final String photoUrl;
  final DateTime fetchedAt;

  const CachedUserProfile({
    required this.name,
    required this.photoUrl,
    required this.fetchedAt,
  });

  bool isExpired({Duration ttl = const Duration(minutes: 5)}) =>
      DateTime.now().difference(fetchedAt) > ttl;
}

/// In-memory deduplicating cache for user profile summaries so scrolling lists
/// (like [MatchCard]) never re-fetch the same host repeatedly from Firestore.
class UserProfileCache {
  static final Map<String, CachedUserProfile> _cache = {};
  static final Map<String, Future<CachedUserProfile?>> _inFlight = {};

  static CachedUserProfile? getCached(String userId) {
    if (userId.isEmpty) return null;
    return _cache[userId];
  }

  static void update(
    String userId, {
    required String name,
    required String photoUrl,
  }) {
    if (userId.isEmpty) return;
    _cache[userId] = CachedUserProfile(
      name: name.trim().isNotEmpty ? name.trim() : 'Player',
      photoUrl: photoUrl,
      fetchedAt: DateTime.now(),
    );
  }

  static void invalidate(String userId) {
    _cache.remove(userId);
    _inFlight.remove(userId);
  }

  static Future<CachedUserProfile?> fetch(
    String userId, {
    bool forceRefresh = false,
  }) {
    if (userId.isEmpty) return Future.value(null);
    final cached = _cache[userId];
    if (!forceRefresh && cached != null && !cached.isExpired()) {
      return Future.value(cached);
    }

    final pending = _inFlight[userId];
    if (pending != null) return pending;

    if (Firebase.apps.isEmpty) return Future.value(cached);

    final future = _fetchFromFirestore(userId);
    _inFlight[userId] = future;
    future.whenComplete(() => _inFlight.remove(userId));
    return future;
  }

  static Future<CachedUserProfile?> _fetchFromFirestore(String userId) async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(userId)
          .get();
      if (!doc.exists) return null;
      final data = doc.data() ?? const <String, dynamic>{};
      final rawName = (data['name'] ?? '').toString().trim();
      final info = CachedUserProfile(
        name: rawName.isNotEmpty ? rawName : 'Player',
        photoUrl: (data['photoUrl'] ?? '').toString(),
        fetchedAt: DateTime.now(),
      );
      _cache[userId] = info;
      return info;
    } catch (_) {
      return _cache[userId];
    }
  }
}

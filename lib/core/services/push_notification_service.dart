import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:sportmatch_umt/core/models/match_model.dart';
import 'package:sportmatch_umt/core/services/app_preferences.dart';
import 'package:sportmatch_umt/core/services/reminder_service.dart';

/// Top-level background handler required by firebase_messaging when the app is
/// backgrounded or terminated.
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (_) {}
}

/// Manages Firebase Cloud Messaging (FCM) permissions, token sync, foreground
/// banners, live Firestore alert fallback (for Spark plan), and tap deep-links.
class PushNotificationService {
  static bool _initialized = false;
  static Future<void>? _initFuture;
  static GlobalKey<NavigatorState>? _navigatorKey;
  static StreamSubscription<QuerySnapshot>? _firestoreNotifSub;
  static String? _listeningUserId;
  static bool _initialNotifSnapshotSeen = false;
  static String? _pendingMatchId;
  static bool _navigationReady = false;
  static Route<void> Function(MatchModel match)? _buildMatchDetailsRoute;
  static final Map<String, DateTime> _recentlyShownKeys = {};

  static Future<void> initialize({
    GlobalKey<NavigatorState>? navigatorKey,
    Route<void> Function(MatchModel match)? buildMatchDetailsRoute,
  }) {
    if (navigatorKey != null) _navigatorKey = navigatorKey;
    if (buildMatchDetailsRoute != null) {
      _buildMatchDetailsRoute = buildMatchDetailsRoute;
    }
    if (_initialized) return Future.value();
    return _initFuture ??= _doInitialize();
  }

  static Future<void> _doInitialize() async {
    try {
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);

      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      await messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      final String? token = await messaging.getToken();
      if (token != null) {
        await _saveTokenForCurrentUser(token);
      }

      messaging.onTokenRefresh.listen(_saveTokenForCurrentUser);

      // Display a real heads-up notification when FCM arrives in foreground.
      FirebaseMessaging.onMessage.listen((RemoteMessage message) async {
        if (!await AppPreferences.getPushEnabled()) return;

        final String title =
            (message.notification?.title ?? 'SportMatch').trim();
        final String body = (message.notification?.body ?? '').trim();
        if (body.isEmpty) return;

        final String matchId = (message.data['matchId'] ?? '').toString().trim();
        final String dedupeKey = '$matchId|$body';
        if (!_markIfFresh(dedupeKey)) return;

        await ReminderService.showInstantNotification(
          id: dedupeKey.hashCode & 0x7FFFFFFF,
          title: title,
          body: body,
          payload: matchId,
        );
      });

      FirebaseMessaging.onMessageOpenedApp.listen(_handleNotificationTap);

      final initialMessage = await messaging.getInitialMessage();
      if (initialMessage != null) {
        unawaited(_handleNotificationTap(initialMessage));
      }

      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null) {
        await _startLiveNotificationsListener(currentUser.uid);
      }

      FirebaseAuth.instance.authStateChanges().listen((user) async {
        if (user != null) {
          final currentToken = await messaging.getToken();
          if (currentToken != null) {
            await _saveTokenForCurrentUser(currentToken);
          }
          await _startLiveNotificationsListener(user.uid);
        } else {
          _navigationReady = false;
          await _stopLiveNotificationsListener();
        }
      });

      _initialized = true;
    } catch (e) {
      _initFuture = null;
      debugPrint('FCM initialization skipped: $e');
    }
  }

  /// Avoids showing duplicate heads-up alerts if both FCM and the Firestore
  /// live listener fire within a few seconds for the same event.
  static bool _markIfFresh(String key) {
    final now = DateTime.now();
    _recentlyShownKeys.removeWhere(
      (_, ts) => now.difference(ts).inSeconds > 15,
    );
    if (_recentlyShownKeys.containsKey(key)) return false;
    _recentlyShownKeys[key] = now;
    return true;
  }

  static Future<void> _startLiveNotificationsListener(String uid) async {
    if (!await AppPreferences.getPushEnabled()) {
      await _stopLiveNotificationsListener();
      return;
    }
    if (_listeningUserId == uid && _firestoreNotifSub != null) return;

    await _stopLiveNotificationsListener();
    _listeningUserId = uid;
    _initialNotifSnapshotSeen = false;

    _firestoreNotifSub = FirebaseFirestore.instance
        .collection('notifications')
        .where('recipientId', isEqualTo: uid)
        .where('isRead', isEqualTo: false)
        .limit(25)
        .snapshots()
        .listen((snapshot) async {
      // Skip initial existing unread docs so opening the app never spams old alerts.
      if (!_initialNotifSnapshotSeen) {
        _initialNotifSnapshotSeen = true;
        return;
      }
      if (!await AppPreferences.getPushEnabled()) return;

      for (final change in snapshot.docChanges) {
        if (change.type != DocumentChangeType.added) continue;
        final rawData = change.doc.data();
        if (rawData is! Map<String, dynamic>) continue;
        final data = rawData;

        final String sender = (data['senderName'] ?? 'Someone').toString();
        final String action = (data['action'] ?? 'updated').toString();
        final String target = (data['target'] ?? '').toString();
        final String matchId = (data['matchId'] ?? '').toString().trim();
        final String body = '$sender $action $target'.trim();
        if (body.isEmpty) continue;

        final String dedupeKey = '$matchId|$body';
        if (!_markIfFresh(dedupeKey)) continue;

        await ReminderService.showInstantNotification(
          id: change.doc.id.hashCode & 0x7FFFFFFF,
          title: 'SportMatch',
          body: body,
          payload: matchId,
        );
      }
    }, onError: (e) {
      debugPrint('Live notification listener error: $e');
    });
  }

  static Future<void> _stopLiveNotificationsListener() async {
    await _firestoreNotifSub?.cancel();
    _firestoreNotifSub = null;
    _listeningUserId = null;
    _initialNotifSnapshotSeen = false;
  }

  static Future<void> _handleNotificationTap(RemoteMessage message) async {
    final matchId = (message.data['matchId'] ?? '').toString().trim();
    if (matchId.isEmpty) return;
    await queueOrOpenMatch(matchId);
  }

  /// Queues [matchId] if [MainLayout] is not mounted yet (cold start on
  /// [SplashScreen]), or opens it immediately once navigation is ready.
  static Future<void> queueOrOpenMatch(String matchId) async {
    final trimmed = matchId.trim();
    if (trimmed.isEmpty) return;
    if (!_navigationReady) {
      _pendingMatchId = trimmed;
      return;
    }
    await openMatchById(trimmed);
  }

  /// Marks main navigation ready and opens any queued notification deep-link.
  static Future<void> consumePendingMatch() async {
    _navigationReady = true;
    final pending = _pendingMatchId;
    _pendingMatchId = null;
    if (pending != null && pending.isNotEmpty) {
      await openMatchById(pending);
    }
  }

  /// Opens the match details route for [matchId], waiting briefly if the app's
  /// navigator is still mounting after a cold start.
  static Future<void> openMatchById(String matchId) async {
    final trimmed = matchId.trim();
    if (trimmed.isEmpty) return;

    for (int i = 0; i < 15; i++) {
      if (_navigatorKey?.currentState != null) break;
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }

    final nav = _navigatorKey?.currentState;
    final buildRoute = _buildMatchDetailsRoute;
    if (nav == null || buildRoute == null) return;

    try {
      final doc = await FirebaseFirestore.instance
          .collection('matches')
          .doc(trimmed)
          .get();
      if (!doc.exists) return;
      final match = MatchModel.fromFirestore(doc);
      nav.push(buildRoute(match));
    } catch (e) {
      debugPrint('Failed to open match from notification: $e');
    }
  }

  static Future<void> clearTokenForCurrentUser() async {
    await _stopLiveNotificationsListener();
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).update(
        {'fcmToken': FieldValue.delete()},
      );
    } catch (e) {
      debugPrint('Error clearing FCM token: $e');
    }
  }

  static Future<void> setPushEnabled(bool enabled) async {
    await AppPreferences.setPushEnabled(enabled);
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    if (!enabled) {
      await _stopLiveNotificationsListener();
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set(
        {'pushEnabled': false, 'fcmToken': FieldValue.delete()},
        SetOptions(merge: true),
      );
      return;
    }

    String? token;
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(alert: true, badge: true, sound: true);
      token = await messaging.getToken();
    } catch (_) {}

    await FirebaseFirestore.instance.collection('users').doc(user.uid).set(
      {
        'pushEnabled': true,
        'fcmToken': ?token,
      },
      SetOptions(merge: true),
    );
    await _startLiveNotificationsListener(user.uid);
  }

  static Future<void> _saveTokenForCurrentUser(String token) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    if (!await AppPreferences.getPushEnabled()) return;

    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set(
        {'fcmToken': token, 'pushEnabled': true},
        SetOptions(merge: true),
      );
    } catch (e) {
      debugPrint('Error saving FCM token: $e');
    }
  }
}

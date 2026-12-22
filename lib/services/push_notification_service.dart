import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

/// Manages Firebase Cloud Messaging (FCM) permissions and token sync so
/// Cloud Functions can deliver push notifications to the user's device.
class PushNotificationService {
  static bool _initialized = false;
  static Future<void>? _initFuture;

  static Future<void> initialize() {
    if (_initialized) return Future.value();
    return _initFuture ??= _doInitialize();
  }

  static Future<void> _doInitialize() async {
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      final String? token = await messaging.getToken();
      if (token != null) {
        await _saveTokenForCurrentUser(token);
      }

      messaging.onTokenRefresh.listen(_saveTokenForCurrentUser);

      FirebaseMessaging.onMessage.listen((RemoteMessage message) {
        debugPrint(
          'Foreground FCM received: ${message.notification?.title ?? message.messageId}',
        );
      });

      FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
        debugPrint('FCM opened app: ${message.data}');
      });

      FirebaseAuth.instance.authStateChanges().listen((user) async {
        if (user != null) {
          final currentToken = await messaging.getToken();
          if (currentToken != null) {
            await _saveTokenForCurrentUser(currentToken);
          }
        }
      });

      _initialized = true;
    } catch (e) {
      _initFuture = null;
      debugPrint('FCM initialization skipped: $e');
    }
  }

  static Future<void> clearTokenForCurrentUser() async {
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

  static Future<void> _saveTokenForCurrentUser(String token) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set(
        {'fcmToken': token},
        SetOptions(merge: true),
      );
    } catch (e) {
      debugPrint('Error saving FCM token: $e');
    }
  }
}

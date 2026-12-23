import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:sportmatch_umt/core/models/match_model.dart';
import 'package:sportmatch_umt/core/services/app_preferences.dart';

/// Schedules and cancels 1-hour local match reminders on the user's device
/// without requiring Firebase Blaze or Cloud Functions.
class ReminderService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static bool _permissionRequested = false;
  static Future<void>? _initFuture;
  static void Function(String matchId)? _onNotificationTap;

  static int _notificationIdForMatch(String matchId) =>
      matchId.hashCode & 0x7FFFFFFF;

  /// Computes the ideal reminder time for a match starting at [matchTime]
  /// relative to [now]. Returns `null` if the match is too soon (<5 min) or past.
  static DateTime? computeReminderTime(
    DateTime matchTime, {
    DateTime? now,
    int leadMinutes = 60,
  }) {
    final current = now ?? DateTime.now();
    final diff = matchTime.difference(current);
    if (diff.inMinutes < 5) return null;
    if (diff.inMinutes > leadMinutes) {
      return matchTime.subtract(Duration(minutes: leadMinutes));
    }
    return matchTime.subtract(const Duration(minutes: 15));
  }

  static Future<void> initialize({
    void Function(String matchId)? onNotificationTap,
    bool requestPermission = false,
  }) async {
    if (onNotificationTap != null) {
      _onNotificationTap = onNotificationTap;
    }
    if (_initialized) {
      if (requestPermission && !_permissionRequested) {
        _permissionRequested = true;
        final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
        await androidPlugin?.requestNotificationsPermission();
      }
      return;
    }
    await (_initFuture ??= _doInitialize(requestPermission: requestPermission));
  }

  static Future<void> _doInitialize({bool requestPermission = false}) async {
    try {
      tz.initializeTimeZones();
      try {
        tz.setLocalLocation(tz.getLocation('Asia/Kuala_Lumpur'));
      } catch (_) {
        tz.setLocalLocation(tz.UTC);
      }

      const androidSettings =
          AndroidInitializationSettings('@mipmap/launcher_icon');
      const iosSettings = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      const settings = InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      );

      await _plugin.initialize(
        settings,
        onDidReceiveNotificationResponse: (NotificationResponse response) {
          final payload = (response.payload ?? '').trim();
          if (payload.isNotEmpty) {
            _onNotificationTap?.call(payload);
          }
        },
      );

      final launchDetails = await _plugin.getNotificationAppLaunchDetails();
      if (launchDetails != null && launchDetails.didNotificationLaunchApp) {
        final launchPayload =
            (launchDetails.notificationResponse?.payload ?? '').trim();
        if (launchPayload.isNotEmpty) {
          _onNotificationTap?.call(launchPayload);
        }
      }

      final androidPlugin = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidPlugin != null) {
        if (requestPermission && !_permissionRequested) {
          _permissionRequested = true;
          await androidPlugin.requestNotificationsPermission();
        }
        await androidPlugin.createNotificationChannel(
          const AndroidNotificationChannel(
            'sportmatch_alerts',
            'Match & Chat Alerts',
            description: 'Live alerts for match updates, chat, and notices',
            importance: Importance.high,
          ),
        );
        await androidPlugin.createNotificationChannel(
          const AndroidNotificationChannel(
            'match_reminders',
            'Match Reminders',
            description: 'Reminders before your upcoming matches',
            importance: Importance.high,
          ),
        );
      }

      _initialized = true;
    } catch (e) {
      _initFuture = null;
      debugPrint('ReminderService init skipped: $e');
    }
  }

  /// Displays an immediate heads-up local notification (used for foreground
  /// FCM pushes and live Spark-plan notification updates).
  static Future<void> showInstantNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    try {
      await initialize();
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'sportmatch_alerts',
          'Match & Chat Alerts',
          channelDescription:
              'Live alerts for match updates, chat, and notices',
          importance: Importance.max,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentBadge: true,
          presentSound: true,
        ),
      );
      await _plugin.show(id, title, body, details, payload: payload);
    } catch (e) {
      debugPrint('Could not show local notification: $e');
    }
  }

  static Future<void> scheduleMatchReminder(MatchModel match) async {
    final bool enabled = await AppPreferences.getRemindersEnabled();
    if (!enabled) return;

    final DateTime? matchTime = match.effectiveDateTime;
    if (matchTime == null) return;

    final int leadMinutes = await AppPreferences.getReminderLeadMinutes();
    final DateTime? reminderTime =
        computeReminderTime(matchTime, leadMinutes: leadMinutes);
    if (reminderTime == null) return;

    try {
      await initialize();
      final scheduledTz = tz.TZDateTime.from(reminderTime.toUtc(), tz.local);
      final int id = _notificationIdForMatch(match.id);

      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'match_reminders',
          'Match Reminders',
          channelDescription: 'Reminders before your upcoming matches',
          importance: Importance.high,
          priority: Priority.high,
        ),
        iOS: DarwinNotificationDetails(),
      );

      await _plugin.zonedSchedule(
        id,
        'Upcoming ${match.sport}: ${match.title}',
        'Starts soon at ${match.venue} (${match.smartTime})',
        scheduledTz,
        details,
        payload: match.id,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    } catch (e) {
      debugPrint('Could not schedule reminder: $e');
    }
  }

  static Future<void> cancelMatchReminder(String matchId) async {
    if (matchId.isEmpty) return;
    try {
      await initialize();
      await _plugin.cancel(_notificationIdForMatch(matchId));
    } catch (e) {
      debugPrint('Could not cancel reminder: $e');
    }
  }

  static Future<void> cancelAllReminders() async {
    try {
      await initialize();
      await _plugin.cancelAll();
    } catch (e) {
      debugPrint('Could not cancel all reminders: $e');
    }
  }

  /// Cancels existing reminders and schedules updated local reminders for all
  /// matches joined by [userId] using current reminder preferences.
  static Future<void> rescheduleAllJoinedMatches(String userId) async {
    if (userId.isEmpty) return;
    await cancelAllReminders();
    final bool enabled = await AppPreferences.getRemindersEnabled();
    if (!enabled) return;

    try {
      final snap = await FirebaseFirestore.instance
          .collection('matches')
          .where('joinedUserIds', arrayContains: userId)
          .get();
      for (final doc in snap.docs) {
        final match = MatchModel.fromFirestore(doc);
        await scheduleMatchReminder(match);
      }
    } catch (e) {
      debugPrint('Could not reschedule reminders: $e');
    }
  }
}

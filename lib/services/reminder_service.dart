import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../match_model.dart';

/// Schedules and cancels 1-hour local match reminders on the user's device
/// without requiring Firebase Blaze or Cloud Functions.
class ReminderService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static Future<void>? _initFuture;

  static int _notificationIdForMatch(String matchId) =>
      matchId.hashCode & 0x7FFFFFFF;

  /// Computes the ideal reminder time for a match starting at [matchTime]
  /// relative to [now]. Returns `null` if the match is too soon (<5 min) or past.
  static DateTime? computeReminderTime(
    DateTime matchTime, {
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final diff = matchTime.difference(current);
    if (diff.inMinutes < 5) return null;
    if (diff.inMinutes > 60) {
      return matchTime.subtract(const Duration(hours: 1));
    }
    return matchTime.subtract(const Duration(minutes: 15));
  }

  static Future<void> initialize() {
    if (_initialized) return Future.value();
    return _initFuture ??= _doInitialize();
  }

  static Future<void> _doInitialize() async {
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

      await _plugin.initialize(settings);
      _initialized = true;
    } catch (e) {
      _initFuture = null;
      debugPrint('ReminderService init skipped: $e');
    }
  }

  static Future<void> scheduleMatchReminder(MatchModel match) async {
    final DateTime? matchTime = match.effectiveDateTime;
    if (matchTime == null) return;

    final DateTime? reminderTime = computeReminderTime(matchTime);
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
}

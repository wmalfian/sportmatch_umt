import 'package:intl/intl.dart';

/// Shared date/time parsing and formatting helpers for matches.
class MatchDateUtils {
  static final DateFormat _storageFormat = DateFormat('MMMM d, h:mm a', 'en_US');

  /// Formats a [DateTime] into the canonical display string stored in Firestore.
  static String formatMatchDateTime(DateTime dateTime) {
    return _storageFormat.format(dateTime);
  }

  /// Parses a match date string (e.g. `"January 7, 5:41 PM"` or `"December 22, 17:41"`).
  ///
  /// Uses [referenceNow] (defaults to `DateTime.now()`) to resolve year rollover
  /// when a match in January is viewed in December.
  static DateTime? parseMatchDate(String dateStr, {DateTime? referenceNow}) {
    final trimmed = dateStr.trim();
    if (trimmed.isEmpty) return null;

    final now = referenceNow ?? DateTime.now();

    try {
      final mainParts = trimmed.split(',');
      if (mainParts.length < 2) return null;

      final datePart = mainParts[0].trim();
      final timePart = mainParts[1].trim();

      final dateComponents = datePart.split(RegExp(r'\s+'));
      if (dateComponents.length < 2) return null;

      final monthName = dateComponents[0];
      final day = int.parse(dateComponents[1]);

      const months = <String, int>{
        'January': 1,
        'February': 2,
        'March': 3,
        'April': 4,
        'May': 5,
        'June': 6,
        'July': 7,
        'August': 8,
        'September': 9,
        'October': 10,
        'November': 11,
        'December': 12,
      };

      final month = months[monthName];
      if (month == null) return null;

      int year = now.year;
      // Handle year-end rollover across the Nov-Feb boundary without pushing
      // mid-year legacy undated matches into next year.
      if (now.month >= 11 && month <= 2) {
        year++;
      } else if (now.month <= 2 && month >= 11) {
        year--;
      }

      int hour = 0;
      int minute = 0;

      final upperTime = timePart.toUpperCase();
      if (upperTime.contains('AM') || upperTime.contains('PM')) {
        final isPM = upperTime.contains('PM');
        final cleanTime = upperTime.replaceAll(RegExp(r'[A-Z\s]'), '');
        final timeSplit = cleanTime.split(':');
        if (timeSplit.length < 2) return null;
        hour = int.parse(timeSplit[0]);
        minute = int.parse(timeSplit[1]);

        if (isPM && hour != 12) hour += 12;
        if (!isPM && hour == 12) hour = 0;
      } else {
        final timeSplit = timePart.split(':');
        if (timeSplit.length < 2) return null;
        hour = int.parse(timeSplit[0]);
        minute = int.parse(timeSplit[1]);
      }

      return DateTime(year, month, day, hour, minute);
    } catch (_) {
      return null;
    }
  }

  /// Returns true if [d1] and [d2] fall on the same calendar day.
  static bool isSameDay(DateTime? d1, DateTime d2) {
    if (d1 == null) return false;
    return d1.year == d2.year && d1.month == d2.month && d1.day == d2.day;
  }
}

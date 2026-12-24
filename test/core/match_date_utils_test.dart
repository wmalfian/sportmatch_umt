import 'package:flutter_test/flutter_test.dart';
import 'package:sportmatch_umt/core/services/deep_link_service.dart';
import 'package:sportmatch_umt/core/services/reminder_service.dart';
import 'package:sportmatch_umt/core/utils/distance_utils.dart';
import 'package:sportmatch_umt/core/utils/match_date_utils.dart';
import 'package:sportmatch_umt/core/utils/sport_assets.dart';

void main() {
  group('MatchDateUtils.parseMatchDate', () {
    test('parses 12-hour AM/PM format correctly', () {
      final ref = DateTime(2026, 6, 1);
      final parsedPm =
          MatchDateUtils.parseMatchDate('June 15, 5:41 PM', referenceNow: ref);
      expect(parsedPm, DateTime(2026, 6, 15, 17, 41));

      final parsedAm =
          MatchDateUtils.parseMatchDate('June 15, 8:05 AM', referenceNow: ref);
      expect(parsedAm, DateTime(2026, 6, 15, 8, 5));
    });

    test('handles 12:00 AM and 12:00 PM edge cases', () {
      final ref = DateTime(2026, 6, 1);
      expect(
        MatchDateUtils.parseMatchDate('June 15, 12:30 AM', referenceNow: ref),
        DateTime(2026, 6, 15, 0, 30),
      );
      expect(
        MatchDateUtils.parseMatchDate('June 15, 12:30 PM', referenceNow: ref),
        DateTime(2026, 6, 15, 12, 30),
      );
    });

    test('parses 24-hour format fallback', () {
      final ref = DateTime(2026, 6, 1);
      final parsed =
          MatchDateUtils.parseMatchDate('June 15, 19:45', referenceNow: ref);
      expect(parsed, DateTime(2026, 6, 15, 19, 45));
    });

    test('resolves year-end rollover from December to January', () {
      final decNow = DateTime(2026, 12, 22);
      final parsed =
          MatchDateUtils.parseMatchDate('January 5, 6:00 PM', referenceNow: decNow);
      expect(parsed, DateTime(2027, 1, 5, 18, 0));

      final marchLegacy =
          MatchDateUtils.parseMatchDate('March 10, 6:00 PM', referenceNow: decNow);
      expect(marchLegacy, DateTime(2026, 3, 10, 18, 0));
    });

    test('returns null for empty or malformed strings', () {
      expect(MatchDateUtils.parseMatchDate(''), isNull);
      expect(MatchDateUtils.parseMatchDate('invalid'), isNull);
      expect(MatchDateUtils.parseMatchDate('Smarch 10, 5:00 PM'), isNull);
    });
  });

  group('MatchDateUtils.formatMatchDateTime & isSameDay', () {
    test('formats and round-trips canonical match date string', () {
      final dt = DateTime(2026, 12, 25, 17, 30);
      final formatted = MatchDateUtils.formatMatchDateTime(dt);
      expect(formatted, 'December 25, 5:30 PM');

      final parsed = MatchDateUtils.parseMatchDate(
        formatted,
        referenceNow: DateTime(2026, 12, 22),
      );
      expect(parsed, dt);
    });

    test('isSameDay compares year, month, and day only', () {
      expect(
        MatchDateUtils.isSameDay(
          DateTime(2026, 12, 22, 9, 0),
          DateTime(2026, 12, 22, 23, 59),
        ),
        isTrue,
      );
      expect(
        MatchDateUtils.isSameDay(
          DateTime(2026, 12, 22),
          DateTime(2026, 12, 23),
        ),
        isFalse,
      );
      expect(MatchDateUtils.isSameDay(null, DateTime(2026, 12, 22)), isFalse);
    });
  });

  group('SportAssets.getAsset', () {
    test('maps known sports and aliases case-insensitively', () {
      expect(SportAssets.getAsset('Futsal'), 'assets/images/football.png');
      expect(SportAssets.getAsset('soccer'), 'assets/images/football.png');
      expect(SportAssets.getAsset('Badminton'), 'assets/images/badminton.png');
      expect(SportAssets.getAsset('Table Tennis'), 'assets/images/pingpong.png');
      expect(SportAssets.getAsset('UnknownSport'), 'assets/images/others.png');
    });
  });

  group('DistanceUtils & ReminderService', () {
    test('calculates and formats campus distances accurately', () {
      final meters = DistanceUtils.haversineMeters(
        lat1: 5.4087,
        lng1: 103.0903,
        lat2: 5.4066,
        lng2: 103.0882,
      );
      expect(meters, greaterThan(200));
      expect(meters, lessThan(450));
      expect(DistanceUtils.formatDistance(350), '350 m');
      expect(DistanceUtils.formatDistance(1460), '1.5 km');
    });

    test('computes 1-hour reminder, 15-min fallback, and skips past matches', () {
      final now = DateTime(2026, 12, 22, 15, 0);
      expect(
        ReminderService.computeReminderTime(
          DateTime(2026, 12, 22, 18, 0),
          now: now,
        ),
        DateTime(2026, 12, 22, 17, 0),
      );
      expect(
        ReminderService.computeReminderTime(
          DateTime(2026, 12, 22, 15, 40),
          now: now,
        ),
        DateTime(2026, 12, 22, 15, 25),
      );
      expect(
        ReminderService.computeReminderTime(
          DateTime(2026, 12, 22, 15, 3),
          now: now,
        ),
        isNull,
      );
    });
  });

  group('DeepLinkService.parseMatchIdFromUri', () {
    test('extracts match ID from valid sportmatch deep links', () {
      expect(
        DeepLinkService.parseMatchIdFromUri('sportmatch://match/abc123'),
        'abc123',
      );
      expect(
        DeepLinkService.parseMatchIdFromUri('  sportmatch://match/xyz_99  '),
        'xyz_99',
      );
      expect(
        DeepLinkService.parseMatchIdFromUri('https://example.com/match/abc123'),
        isNull,
      );
      expect(
        DeepLinkService.parseMatchIdFromUri('sportmatch://match/'),
        isNull,
      );
    });
  });
}

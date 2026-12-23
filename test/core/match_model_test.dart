import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportmatch_umt/core/models/match_model.dart';
import 'package:sportmatch_umt/core/config/venue_presets.dart';

void main() {
  group('MatchModel.fromMap', () {
    test('prefers structured Timestamp for matchDateTime and createdAt', () {
      final matchDt = DateTime(2027, 1, 10, 18, 0);
      final createdDt = DateTime(2026, 12, 22, 11, 0);

      final model = MatchModel.fromMap('match_1', {
        'sport': 'Futsal',
        'title': 'Evening Futsal',
        'time': 'January 10, 6:00 PM',
        'matchDateTime': Timestamp.fromDate(matchDt),
        'createdAt': Timestamp.fromDate(createdDt),
        'venue': 'UMT Court A',
        'address': 'Kuala Nerus',
        'latitude': 5.4087,
        'longitude': 103.0903,
        'totalSlots': 10,
        'currentPlayers': 4,
        'notes': 'Bring bibs',
        'hostId': 'user_1',
        'joinedUserIds': ['user_1', 'user_2'],
        'waitlistUserIds': ['user_3'],
        'skillLevel': 'Competitive',
        'environment': 'Indoor',
      });

      expect(model.id, 'match_1');
      expect(model.sport, 'Futsal');
      expect(model.matchDateTime, matchDt);
      expect(model.effectiveDateTime, matchDt);
      expect(model.createdAt, createdDt);
      expect(model.totalSlots, 10);
      expect(model.currentPlayers, 4);
      expect(model.joinedUserIds, ['user_1', 'user_2']);
      expect(model.waitlistUserIds, ['user_3']);
      expect(model.skillLevel, 'Competitive');
      expect(model.environment, 'Indoor');
    });

    test('falls back safely on missing or legacy fields', () {
      final model = MatchModel.fromMap('legacy_1', {
        'title': 'Legacy Game',
        'time': 'December 25, 5:00 PM',
      });

      expect(model.sport, 'Others');
      expect(model.venue, 'Unknown Venue');
      expect(model.totalSlots, 0);
      expect(model.currentPlayers, 0);
      expect(model.joinedUserIds, isEmpty);
      expect(model.waitlistUserIds, isEmpty);
      expect(model.skillLevel, 'Casual');
      expect(model.environment, 'Outdoor');
      expect(model.effectiveDateTime?.month, 12);
      expect(model.effectiveDateTime?.day, 25);
    });

    test('uses createdAt year so January 2026 legacy matches stay in 2026', () {
      final createdJan2026 = DateTime(2026, 1, 10, 12, 0);
      final model = MatchModel.fromMap('legacy_jan', {
        'title': 'Old Jan Match',
        'time': 'January 22, 9:36 AM',
        'createdAt': Timestamp.fromDate(createdJan2026),
      });

      expect(model.effectiveDateTime, DateTime(2026, 1, 22, 9, 36));
    });

    test('copyWith updates player count, waitlist, and metadata', () {
      final model = MatchModel.fromMap('m1', {
        'sport': 'Badminton',
        'title': 'Doubles',
        'time': 'December 25, 5:00 PM',
        'totalSlots': 4,
        'currentPlayers': 1,
        'hostId': 'host_1',
        'joinedUserIds': ['host_1'],
      });

      final updated = model.copyWith(
        currentPlayers: 2,
        joinedUserIds: ['host_1', 'p2'],
        waitlistUserIds: ['p3'],
        skillLevel: 'Beginner',
      );

      expect(updated.currentPlayers, 2);
      expect(updated.joinedUserIds, ['host_1', 'p2']);
      expect(updated.waitlistUserIds, ['p3']);
      expect(updated.skillLevel, 'Beginner');
      expect(updated.title, 'Doubles');
    });

    test('parses fee, allowedGender, durationMinutes, and playerStatuses', () {
      final freeMatch = MatchModel.fromMap('m_free', {
        'title': 'Free Run',
        'time': 'December 25, 5:00 PM',
      });
      expect(freeMatch.feeLabel, 'Free');
      expect(freeMatch.allowedGender, 'Any');
      expect(freeMatch.durationMinutes, 120);
      expect(freeMatch.playerStatuses, isEmpty);

      final paidMatch = MatchModel.fromMap('m_paid', {
        'title': 'Court Booking',
        'time': 'December 25, 8:00 PM',
        'feePerPlayer': 10.5,
        'allowedGender': 'Female Only',
        'durationMinutes': 90,
        'playerStatuses': {'u1': 'on_the_way'},
      });
      expect(paidMatch.feeLabel, 'RM 10.50');
      expect(paidMatch.allowedGender, 'Female Only');
      expect(paidMatch.durationMinutes, 90);
      expect(paidMatch.playerStatuses['u1'], 'on_the_way');

      final wholePaid = paidMatch.copyWith(feePerPlayer: 12.0);
      expect(wholePaid.feeLabel, 'RM 12');

      final onlineMatch = MatchModel.fromMap('m_online', {
        'title': 'Blitz Chess',
        'time': 'December 25, 9:00 PM',
        'environment': 'Online',
        'isPrivate': true,
      });
      expect(onlineMatch.environment, 'Online');
      expect(onlineMatch.isPrivate, isTrue);
      expect(onlineMatch.latitude, isNull);

      final switchedToOnline = paidMatch.copyWith(
        environment: 'Online',
        clearCoordinates: true,
        isPrivate: true,
      );
      expect(switchedToOnline.environment, 'Online');
      expect(switchedToOnline.latitude, isNull);
      expect(switchedToOnline.longitude, isNull);
      expect(switchedToOnline.isPrivate, isTrue);
    });

    test('computes effectiveEndTime and isEnded from matchDateTime and duration', () {
      final pastStart = DateTime.now().subtract(const Duration(hours: 3));
      final endedMatch = MatchModel.fromMap('m_ended', {
        'title': 'Past Match',
        'time': 'Earlier',
        'matchDateTime': Timestamp.fromDate(pastStart),
        'durationMinutes': 120,
      });
      expect(endedMatch.effectiveEndTime, pastStart.add(const Duration(minutes: 120)));
      expect(endedMatch.isEnded, isTrue);

      final ongoingStart = DateTime.now().subtract(const Duration(minutes: 30));
      final ongoingMatch = MatchModel.fromMap('m_ongoing', {
        'title': 'Ongoing Match',
        'time': 'Now',
        'matchDateTime': Timestamp.fromDate(ongoingStart),
        'durationMinutes': 120,
      });
      expect(ongoingMatch.isEnded, isFalse);

      final noDateMatch = MatchModel.fromMap('m_nodate', {
        'title': 'Unknown Time',
        'time': 'TBD',
      });
      expect(noDateMatch.effectiveEndTime, isNull);
      expect(noDateMatch.isEnded, isFalse);
    });
  });

  group('VenuePresets', () {
    test('VenuePresets has valid Malaysia-wide presets', () {
      expect(VenuePresets.presets, isNotEmpty);
      for (final preset in VenuePresets.presets) {
        expect(preset.name, isNotEmpty);
        expect(preset.address, isNotEmpty);
        expect(preset.latitude, greaterThan(1.0));
        expect(preset.longitude, greaterThan(99.0));
      }
    });
  });
}

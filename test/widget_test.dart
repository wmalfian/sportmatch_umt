import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportmatch_umt/match_card.dart';
import 'package:sportmatch_umt/match_model.dart';
import 'package:sportmatch_umt/theme/app_theme.dart';
import 'package:sportmatch_umt/widgets/liquid_glass.dart';
import 'package:sportmatch_umt/widgets/stream_error_state.dart';

void main() {
  testWidgets('MatchCard renders title, venue, slots, and skill level',
      (WidgetTester tester) async {
    final match = MatchModel.fromMap('test_1', {
      'sport': 'Futsal',
      'title': 'Friday Night Futsal',
      'time': 'December 25, 9:00 PM',
      'venue': 'PJ Sports Arena',
      'totalSlots': 10,
      'currentPlayers': 8,
      'skillLevel': 'Casual',
      'environment': 'Outdoor',
      'hostId': 'host_1',
      'joinedUserIds': ['host_1'],
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: LiquidGlassBackground(
            child: MatchCard(match: match, distanceLabel: '350 m'),
          ),
        ),
      ),
    );

    expect(find.text('Friday Night Futsal'), findsOneWidget);
    expect(find.text('PJ Sports Arena • 350 m'), findsOneWidget);
    expect(find.text('8/10'), findsOneWidget);
    expect(find.text('FUTSAL • CASUAL'), findsOneWidget);
    expect(find.text('2 left'), findsOneWidget);
  });

  testWidgets('StreamErrorState displays message and triggers onRetry',
      (WidgetTester tester) async {
    bool retried = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: StreamErrorState(
            message: 'Network error',
            onRetry: () => retried = true,
          ),
        ),
      ),
    );

    expect(find.text('Unable to Load'), findsOneWidget);
    expect(find.text('Network error'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    expect(retried, isTrue);
  });
}

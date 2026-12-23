import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportmatch_umt/features/matches/widgets/match_card.dart';
import 'package:sportmatch_umt/core/models/match_model.dart';
import 'package:sportmatch_umt/core/theme/app_theme.dart';
import 'package:sportmatch_umt/core/widgets/liquid_glass.dart';
import 'package:sportmatch_umt/core/widgets/liquid_glass_confirm_dialog.dart';
import 'package:sportmatch_umt/core/widgets/liquid_glass_dropdown.dart';
import 'package:sportmatch_umt/core/widgets/stream_error_state.dart';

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
      'hostName': 'Epi',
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
    expect(find.textContaining('Hosted by Epi'), findsOneWidget);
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

  testWidgets('LiquidGlassDropdown opens picker sheet and selects option',
      (WidgetTester tester) async {
    double? selected = 5.0;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: LiquidGlassDropdown<double?>(
            value: selected,
            labelText: 'Default Distance Radius',
            options: const [
              LiquidGlassDropdownOption<double?>(
                value: null,
                label: 'Any distance',
              ),
              LiquidGlassDropdownOption<double?>(
                value: 5.0,
                label: 'Within 5 km',
              ),
              LiquidGlassDropdownOption<double?>(
                value: 10.0,
                label: 'Within 10 km',
              ),
            ],
            onChanged: (val) => selected = val,
          ),
        ),
      ),
    );

    expect(find.text('Within 5 km'), findsOneWidget);
    await tester.tap(find.text('Within 5 km'));
    await tester.pumpAndSettle();

    expect(find.text('Any distance'), findsOneWidget);
    await tester.tap(find.text('Any distance'));
    await tester.pumpAndSettle();

    expect(selected, isNull);
  });

  testWidgets('showLiquidGlassConfirmModal returns true on confirm and false on cancel',
      (WidgetTester tester) async {
    bool? result;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  result = await showLiquidGlassConfirmModal(
                    context,
                    title: 'Delete Item?',
                    message: 'This action cannot be undone.',
                    confirmLabel: 'Delete',
                    tone: ConfirmTone.danger,
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Delete Item?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(result, isFalse);

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });

  testWidgets('MatchCard assigns distinct Hero tags per heroScope',
      (WidgetTester tester) async {
    final match = MatchModel.fromMap('same_id', {
      'sport': 'Badminton',
      'title': 'Evening Doubles',
      'time': 'December 25, 8:00 PM',
      'venue': 'Court 1',
      'totalSlots': 4,
      'currentPlayers': 2,
      'hostId': 'host_1',
      'joinedUserIds': ['host_1'],
    });

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: Column(
            children: [
              MatchCard(match: match, heroScope: 'home_list'),
              MatchCard(match: match, heroScope: 'upcoming'),
            ],
          ),
        ),
      ),
    );

    final heroes = tester.widgetList<Hero>(find.byType(Hero)).toList();
    expect(heroes.length, 2);
    expect(heroes[0].tag, 'sport_img_home_list_same_id');
    expect(heroes[1].tag, 'sport_img_upcoming_same_id');
  });
}

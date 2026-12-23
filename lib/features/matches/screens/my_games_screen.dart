// File: lib/features/matches/screens/my_games_screen.dart
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sportmatch_umt/core/models/match_model.dart';
import 'package:sportmatch_umt/features/matches/widgets/match_card.dart';
import 'package:sportmatch_umt/features/matches/widgets/skeleton_match_card.dart';
import 'package:sportmatch_umt/features/matches/screens/host_match_sheet.dart';
import 'package:sportmatch_umt/core/routing/fancy_route.dart';
import 'package:sportmatch_umt/features/matches/services/match_service.dart';
import 'package:sportmatch_umt/core/theme/app_theme.dart';
import 'package:sportmatch_umt/core/widgets/liquid_glass.dart';
import 'package:sportmatch_umt/core/widgets/liquid_glass_confirm_dialog.dart';
import 'package:sportmatch_umt/core/widgets/stream_error_state.dart';

enum MyGamesSection { upcoming, history, waitlist }

/// Standalone My Games screen (still supports direct navigation) alongside
/// [MyGamesSectionPage] and [MyGamesHeader] used inside [MainLayout].
class MyGamesScreen extends StatefulWidget {
  const MyGamesScreen({super.key});

  @override
  State<MyGamesScreen> createState() => _MyGamesScreenState();
}

class _MyGamesScreenState extends State<MyGamesScreen> {
  MyGamesSection _section = MyGamesSection.upcoming;
  String get _currentUserId => FirebaseAuth.instance.currentUser?.uid ?? '';

  final ValueNotifier<AsyncSnapshot<QuerySnapshot>> _myMatchesState =
      ValueNotifier(const AsyncSnapshot.waiting());
  final ValueNotifier<AsyncSnapshot<QuerySnapshot>> _waitlistState =
      ValueNotifier(const AsyncSnapshot.waiting());
  StreamSubscription<QuerySnapshot>? _myMatchesSub;
  StreamSubscription<QuerySnapshot>? _waitlistSub;

  @override
  void initState() {
    super.initState();
    _subscribeStreams();
  }

  void _subscribeStreams() {
    _myMatchesSub?.cancel();
    _waitlistSub?.cancel();

    if (_currentUserId.isEmpty) {
      _myMatchesState.value = const AsyncSnapshot.nothing();
      _waitlistState.value = const AsyncSnapshot.nothing();
      return;
    }

    _myMatchesState.value = const AsyncSnapshot.waiting();
    _waitlistState.value = const AsyncSnapshot.waiting();

    _myMatchesSub = FirebaseFirestore.instance
        .collection('matches')
        .where('joinedUserIds', arrayContains: _currentUserId)
        .limit(50)
        .snapshots()
        .listen(
          (snap) => _myMatchesState.value =
              AsyncSnapshot.withData(ConnectionState.active, snap),
          onError: (Object err, StackTrace st) => _myMatchesState.value =
              AsyncSnapshot.withError(ConnectionState.active, err, st),
        );

    _waitlistSub = FirebaseFirestore.instance
        .collection('matches')
        .where('waitlistUserIds', arrayContains: _currentUserId)
        .limit(50)
        .snapshots()
        .listen(
          (snap) => _waitlistState.value =
              AsyncSnapshot.withData(ConnectionState.active, snap),
          onError: (Object err, StackTrace st) => _waitlistState.value =
              AsyncSnapshot.withError(ConnectionState.active, err, st),
        );
  }

  @override
  void dispose() {
    _myMatchesSub?.cancel();
    _waitlistSub?.cancel();
    _myMatchesState.dispose();
    _waitlistState.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MyGamesSectionPage(
      section: _section,
      myMatchesListenable: _myMatchesState,
      waitlistListenable: _waitlistState,
      onSelectSection: (s) => setState(() => _section = s),
      onRetry: _subscribeStreams,
    );
  }
}

/// Pinned header & continuously sliding segmented pill bar for My Games.
class MyGamesHeader extends StatelessWidget {
  /// Continuous tab progress in `0.0 .. 2.0` (`0 = Upcoming`, `1 = History`, `2 = Waitlist`).
  final double activeProgress;
  final ValueChanged<MyGamesSection> onSelectSection;

  const MyGamesHeader({
    super.key,
    required this.activeProgress,
    required this.onSelectSection,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color activeBg = isDark ? AppTheme.accent : AppTheme.primary;
    final Color unselectedColor =
        isDark ? Colors.white60 : const Color(0xFF64748B);
    final double clamped = activeProgress.clamp(0.0, 2.0);

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'My Games',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
                color: textColor,
              ),
            ),
            const SizedBox(height: 14),
            LiquidGlassCard(
              borderRadius: 20,
              padding: const EdgeInsets.all(5),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final double slotWidth = constraints.maxWidth / 3;
                  const labels = ['Upcoming', 'History', 'Waitlist'];
                  const sections = [
                    MyGamesSection.upcoming,
                    MyGamesSection.history,
                    MyGamesSection.waitlist,
                  ];

                  return SizedBox(
                    height: 44,
                    child: Stack(
                      children: [
                        Positioned(
                          left: clamped * slotWidth,
                          top: 0,
                          bottom: 0,
                          width: slotWidth,
                          child: Container(
                            decoration: BoxDecoration(
                              color: activeBg,
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                        Row(
                          children: List.generate(3, (index) {
                            final double weight =
                                (1.0 - (clamped - index).abs()).clamp(0.0, 1.0);
                            final Color labelColor = Color.lerp(
                                  unselectedColor,
                                  Colors.white,
                                  weight,
                                ) ??
                                unselectedColor;

                            return Expanded(
                              child: GestureDetector(
                                onTap: () => onSelectSection(sections[index]),
                                behavior: HitTestBehavior.opaque,
                                child: Center(
                                  child: Text(
                                    labels[index],
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                      color: labelColor,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Renders one section ([Upcoming], [History], or [Waitlist]) of My Games.
/// Uses cached [ValueListenable] snapshots so every sub-page renders instantly
/// without re-subscribing to a single-subscription Firestore stream.
class MyGamesSectionPage extends StatefulWidget {
  final MyGamesSection section;
  final ValueListenable<AsyncSnapshot<QuerySnapshot>> myMatchesListenable;
  final ValueListenable<AsyncSnapshot<QuerySnapshot>> waitlistListenable;
  final ValueChanged<MyGamesSection> onSelectSection;
  final VoidCallback onRetry;
  final bool embedHeaderSpacer;

  const MyGamesSectionPage({
    super.key,
    required this.section,
    required this.myMatchesListenable,
    required this.waitlistListenable,
    required this.onSelectSection,
    required this.onRetry,
    this.embedHeaderSpacer = false,
  });

  @override
  State<MyGamesSectionPage> createState() => _MyGamesSectionPageState();
}

class _MyGamesSectionPageState extends State<MyGamesSectionPage>
    with AutomaticKeepAliveClientMixin {
  String get _currentUserId => FirebaseAuth.instance.currentUser?.uid ?? '';
  bool _isLoading = false;

  @override
  bool get wantKeepAlive => true;

  DateTime _parseDate(MatchModel match) {
    return match.effectiveDateTime ?? DateTime(2099);
  }

  Future<void> _handleLeaveOrDelete(MatchModel match) async {
    final bool isHost = match.hostId == _currentUserId;
    final bool confirm = await showLiquidGlassConfirmModal(
      context,
      title: isHost ? 'Cancel Match?' : 'Leave Match?',
      message: isHost
          ? 'This will cancel "${match.title}" for everyone. All players will be notified.'
          : 'Are you sure you want to leave "${match.title}"?',
      confirmLabel: isHost ? 'Cancel Match' : 'Leave Match',
      icon: isHost ? Icons.delete_outline_rounded : Icons.logout_rounded,
      tone: ConfirmTone.danger,
    );

    if (!confirm || !mounted) return;

    setState(() => _isLoading = true);
    try {
      await MatchService().leaveOrDeleteMatch(match);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isHost
                  ? 'Match deleted successfully'
                  : 'Left match successfully',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: AppTheme.danger,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);

    final Widget headerBlock = MyGamesHeader(
      activeProgress: widget.section.index.toDouble(),
      onSelectSection: widget.onSelectSection,
    );

    return Scaffold(
      body: LiquidGlassBackground(
        child: Column(
          children: [
            if (widget.embedHeaderSpacer)
              IgnorePointer(
                child: Opacity(opacity: 0, child: headerBlock),
              )
            else
              headerBlock,
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : widget.section == MyGamesSection.waitlist
                      ? _buildWaitlistTab()
                      : _buildJoinedTab(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildJoinedTab() {
    return ValueListenableBuilder<AsyncSnapshot<QuerySnapshot>>(
      valueListenable: widget.myMatchesListenable,
      builder: (context, snapshot, _) {
        if (snapshot.hasError) {
          return StreamErrorState(
            message: 'Could not load your games.',
            onRetry: widget.onRetry,
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
            itemCount: 4,
            itemBuilder: (context, index) => const SkeletonMatchCard(),
          );
        }

        final List<MatchModel> allMatches = [];
        for (final doc in snapshot.data?.docs ?? const []) {
          try {
            allMatches.add(MatchModel.fromFirestore(doc));
          } catch (e) {
            debugPrint('Skipping malformed match ${doc.id}: $e');
          }
        }

        final bool isUpcoming = widget.section == MyGamesSection.upcoming;
        final List<MatchModel> matches = allMatches
            .where((m) => isUpcoming ? !m.isEnded : m.isEnded)
            .toList();

        matches.sort(
          (a, b) => isUpcoming
              ? _parseDate(a).compareTo(_parseDate(b))
              : _parseDate(b).compareTo(_parseDate(a)),
        );

        if (matches.isEmpty) {
          return _buildEmptyState(
            isUpcoming
                ? 'No upcoming games.\nJoin or host a match!'
                : 'No game history yet.',
            isUpcoming ? Icons.event_busy_rounded : Icons.history_rounded,
          );
        }

        return _buildMatchList(matches, allowCancel: isUpcoming);
      },
    );
  }

  Widget _buildMatchList(
    List<MatchModel> matches, {
    required bool allowCancel,
  }) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
      itemCount: matches.length,
      itemBuilder: (context, index) {
        final match = matches[index];
        final bool isHost = match.hostId == _currentUserId;

        return MatchCard(
          match: match,
          heroScope: widget.section.name,
          footerAction: allowCancel
              ? SizedBox(
                  width: double.infinity,
                  child: TextButton.icon(
                    onPressed: () => _handleLeaveOrDelete(match),
                    style: TextButton.styleFrom(
                      foregroundColor: AppTheme.danger,
                      backgroundColor:
                          AppTheme.danger.withValues(alpha: 0.08),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: Icon(
                      isHost
                          ? Icons.delete_outline_rounded
                          : Icons.logout_rounded,
                      size: 16,
                    ),
                    label: Text(
                      isHost ? 'Cancel Match' : 'Leave Match',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                )
              : SizedBox(
                  width: double.infinity,
                  child: TextButton.icon(
                    onPressed: () async {
                      final gender =
                          await MatchService().getCurrentUserGender();
                      if (!context.mounted) return;
                      if (gender.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Please set your gender in Edit Profile before hosting a match.',
                            ),
                            backgroundColor: AppTheme.warning,
                          ),
                        );
                        return;
                      }
                      Navigator.push(
                        context,
                        FancyRoute(
                          page: HostMatchScreen(templateMatch: match),
                        ),
                      );
                    },
                    style: TextButton.styleFrom(
                      foregroundColor:
                          Theme.of(context).brightness == Brightness.dark
                              ? AppTheme.primaryDarkMode
                              : AppTheme.primary,
                      backgroundColor:
                          AppTheme.primary.withValues(alpha: 0.09),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.replay_rounded, size: 16),
                    label: const Text(
                      'Play Again',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }

  Widget _buildWaitlistTab() {
    return ValueListenableBuilder<AsyncSnapshot<QuerySnapshot>>(
      valueListenable: widget.waitlistListenable,
      builder: (context, snapshot, _) {
        if (snapshot.hasError) {
          return StreamErrorState(
            message: 'Could not load your waitlist.',
            onRetry: widget.onRetry,
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
            itemCount: 3,
            itemBuilder: (context, index) => const SkeletonMatchCard(),
          );
        }

        final matches = <MatchModel>[];
        for (final doc in snapshot.data?.docs ?? const []) {
          try {
            final match = MatchModel.fromFirestore(doc);
            if (!match.isEnded) matches.add(match);
          } catch (e) {
            debugPrint('Skipping malformed waitlisted match ${doc.id}: $e');
          }
        }
        matches.sort((a, b) => _parseDate(a).compareTo(_parseDate(b)));

        if (matches.isEmpty) {
          return _buildEmptyState(
            'You are not on any waitlists.',
            Icons.hourglass_empty_rounded,
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
          itemCount: matches.length,
          itemBuilder: (context, index) {
            final match = matches[index];
            return MatchCard(
              match: match,
              heroScope: 'waitlist',
              footerAction: SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  onPressed: () async {
                    final bool confirm = await showLiquidGlassConfirmModal(
                      context,
                      title: 'Leave Waitlist?',
                      message:
                          'Stop receiving spot-opened alerts for "${match.title}"?',
                      confirmLabel: 'Leave Waitlist',
                      icon: Icons.notifications_off_outlined,
                      tone: ConfirmTone.warning,
                    );
                    if (!confirm || !context.mounted) return;

                    try {
                      await MatchService().toggleWaitlist(match);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Removed from waitlist.'),
                          ),
                        );
                      }
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Could not update waitlist: $e'),
                            backgroundColor: AppTheme.danger,
                          ),
                        );
                      }
                    }
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.warning,
                    backgroundColor: AppTheme.warning.withValues(alpha: 0.1),
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.notifications_off_outlined, size: 16),
                  label: const Text(
                    'Leave Waitlist',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildEmptyState(String message, IconData icon) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.only(bottom: 80),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 72, color: Colors.grey.withValues(alpha: 0.45)),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey.withValues(alpha: 0.8),
                fontSize: 15.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

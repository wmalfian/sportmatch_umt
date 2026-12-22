// File: lib/my_games_screen.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'match_model.dart';
import 'match_card.dart';
import 'skeleton_match_card.dart';
import 'host_match_sheet.dart';
import 'fancy_route.dart';
import 'services/match_service.dart';
import 'theme/app_theme.dart';
import 'widgets/liquid_glass.dart';
import 'widgets/stream_error_state.dart';

class MyGamesScreen extends StatefulWidget {
  const MyGamesScreen({super.key});

  @override
  State<MyGamesScreen> createState() => _MyGamesScreenState();
}

class _MyGamesScreenState extends State<MyGamesScreen>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  late TabController _tabController;
  String get _currentUserId => FirebaseAuth.instance.currentUser?.uid ?? '';
  late final Stream<QuerySnapshot> _myMatchesStream = FirebaseFirestore.instance
      .collection('matches')
      .where('joinedUserIds', arrayContains: _currentUserId)
      .limit(50)
      .snapshots();
  bool _isLoading = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _handleLeaveOrDelete(MatchModel match) async {
    final bool isHost = match.hostId == _currentUserId;
    final String action = isHost ? 'Delete' : 'Leave';

    final bool? confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('$action Match?'),
        content: Text(
          isHost
              ? 'This will cancel the game for everyone.'
              : 'Are you sure you want to leave this game?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.danger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    );

    if (confirm != true) return;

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

  DateTime _parseDate(MatchModel match) {
    return match.effectiveDateTime ?? DateTime(2099);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);

    return Scaffold(
      body: LiquidGlassBackground(
        child: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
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
                      child: TabBar(
                        controller: _tabController,
                        dividerColor: Colors.transparent,
                        indicatorSize: TabBarIndicatorSize.tab,
                        indicator: BoxDecoration(
                          color: isDark ? AppTheme.accent : AppTheme.primary,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        labelColor: Colors.white,
                        unselectedLabelColor:
                            isDark ? Colors.white60 : const Color(0xFF64748B),
                        labelStyle: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                        tabs: const [
                          Tab(text: 'Upcoming'),
                          Tab(text: 'History'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : StreamBuilder<QuerySnapshot>(
                        stream: _myMatchesStream,
                        builder: (context, snapshot) {
                          if (snapshot.hasError) {
                            return StreamErrorState(
                              message: 'Could not load your games.',
                              onRetry: () => setState(() {}),
                            );
                          }
                          if (snapshot.connectionState ==
                              ConnectionState.waiting) {
                            return ListView.builder(
                              padding:
                                  const EdgeInsets.fromLTRB(16, 4, 16, 110),
                              itemCount: 4,
                              itemBuilder: (context, index) =>
                                  const SkeletonMatchCard(),
                            );
                          }

                          if (!snapshot.hasData ||
                              snapshot.data!.docs.isEmpty) {
                            return _buildEmptyState(
                              "You haven't joined any matches yet.",
                              Icons.sports_handball_outlined,
                            );
                          }

                          final List<MatchModel> allMatches = [];
                          for (final doc in snapshot.data!.docs) {
                            try {
                              allMatches.add(MatchModel.fromFirestore(doc));
                            } catch (e) {
                              debugPrint('Skipping malformed match ${doc.id}: $e');
                            }
                          }

                          final List<MatchModel> upcoming = [];
                          final List<MatchModel> history = [];
                          final DateTime now = DateTime.now();

                          for (final match in allMatches) {
                            final DateTime matchDate = _parseDate(match);
                            if (matchDate.isAfter(now)) {
                              upcoming.add(match);
                            } else {
                              history.add(match);
                            }
                          }

                          upcoming.sort(
                            (a, b) => _parseDate(a).compareTo(_parseDate(b)),
                          );
                          history.sort(
                            (a, b) => _parseDate(b).compareTo(_parseDate(a)),
                          );

                          return TabBarView(
                            controller: _tabController,
                            children: [
                              upcoming.isEmpty
                                  ? _buildEmptyState(
                                      'No upcoming games.',
                                      Icons.event_busy_rounded,
                                    )
                                  : _buildMatchList(
                                      upcoming,
                                      allowCancel: true,
                                    ),
                              history.isEmpty
                                  ? _buildEmptyState(
                                      'No game history yet.',
                                      Icons.history_rounded,
                                    )
                                  : _buildMatchList(
                                      history,
                                      allowCancel: false,
                                    ),
                            ],
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMatchList(List<MatchModel> matches, {required bool allowCancel}) {
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
      itemCount: matches.length,
      itemBuilder: (context, index) {
        final match = matches[index];
        final bool isHost = match.hostId == _currentUserId;

        return MatchCard(
          match: match,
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

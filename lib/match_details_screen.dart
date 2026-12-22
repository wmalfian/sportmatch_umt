// File: lib/match_details_screen.dart
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'host_match_sheet.dart';
import 'match_model.dart';
import 'user_profile_view.dart';
import 'fancy_route.dart';
import 'services/match_service.dart';
import 'theme/app_theme.dart';
import 'utils/sport_assets.dart';
import 'widgets/liquid_glass.dart';
import 'widgets/user_avatar.dart';

class MatchDetailsScreen extends StatefulWidget {
  final MatchModel match;

  const MatchDetailsScreen({super.key, required this.match});

  @override
  State<MatchDetailsScreen> createState() => _MatchDetailsScreenState();
}

class _MatchDetailsScreenState extends State<MatchDetailsScreen>
    with SingleTickerProviderStateMixin {
  late MatchModel match;
  bool _isLoading = false;
  bool _isSendingChat = false;
  final String _currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
  final TextEditingController _chatController = TextEditingController();
  List<String> _blockedUserIds = const [];
  Set<String> _givenKudosIds = const {};
  late final Stream<DocumentSnapshot> _matchStream = FirebaseFirestore.instance
      .collection('matches')
      .doc(widget.match.id)
      .snapshots();
  late final Stream<QuerySnapshot> _chatStream = FirebaseFirestore.instance
      .collection('matches')
      .doc(widget.match.id)
      .collection('messages')
      .orderBy('createdAt', descending: true)
      .limit(40)
      .snapshots();
  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>>?
      _participantsFuture;
  String _lastParticipantsKey = '';

  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>>
      _getParticipantsFuture(List<String> userIds) {
    final key = userIds.join(',');
    if (_participantsFuture == null || _lastParticipantsKey != key) {
      _lastParticipantsKey = key;
      _participantsFuture = MatchService().fetchUsersByIds(userIds);
    }
    return _participantsFuture!;
  }

  late AnimationController _btnController;
  late Animation<double> _btnScale;

  @override
  void initState() {
    super.initState();
    match = widget.match;
    _btnController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 160),
    );
    _btnScale = Tween<double>(begin: 1.0, end: 0.96).animate(
      CurvedAnimation(parent: _btnController, curve: Curves.easeInOut),
    );
    _loadBlockedUsers();
    _loadGivenKudos();
  }

  Future<void> _loadBlockedUsers() async {
    final ids = await MatchService().getBlockedUserIds();
    if (mounted) setState(() => _blockedUserIds = ids);
  }

  Future<void> _loadGivenKudos() async {
    final ids = await MatchService().getGivenKudosForMatch(widget.match.id);
    if (mounted) setState(() => _givenKudosIds = ids);
  }

  @override
  void dispose() {
    _btnController.dispose();
    _chatController.dispose();
    super.dispose();
  }

  Future<void> _launchMaps() async {
    final Uri googleMapsUrl = (match.latitude != null && match.longitude != null)
        ? Uri.parse(
            'https://www.google.com/maps/search/?api=1&query=${match.latitude},${match.longitude}',
          )
        : Uri.parse(
            'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(match.venue)}',
          );

    try {
      if (await canLaunchUrl(googleMapsUrl)) {
        await launchUrl(googleMapsUrl, mode: LaunchMode.externalApplication);
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open Maps'),
            backgroundColor: AppTheme.danger,
          ),
        );
      }
    } catch (e) {
      debugPrint('Map Error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to open Maps right now.'),
            backgroundColor: AppTheme.danger,
          ),
        );
      }
    }
  }

  Future<void> _shareMatch() async {
    final int remaining = match.totalSlots - match.currentPlayers;
    final String slotsText =
        remaining > 0 ? '$remaining slots left!' : 'Currently full';
    final String mapLink = (match.latitude != null && match.longitude != null)
        ? 'https://www.google.com/maps/search/?api=1&query=${match.latitude},${match.longitude}'
        : 'https://www.google.com/maps/search/?api=1&query=${Uri.encodeComponent(match.venue)}';

    final String message = '''
🏆 Join my ${match.sport} match on SportMatch!
📌 ${match.title}
🕒 ${match.smartTime}
📍 ${match.venue} (${match.environment} • ${match.skillLevel})
👥 ${match.currentPlayers}/${match.totalSlots} players ($slotsText)
🗺️ Map: $mapLink
''';

    try {
      await SharePlus.instance.share(ShareParams(text: message.trim()));
    } catch (e) {
      debugPrint('Share Error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open share sheet.'),
            backgroundColor: AppTheme.danger,
          ),
        );
      }
    }
  }

  Future<void> _openEditMatch() async {
    final updated = await Navigator.push(
      context,
      FancyRoute(page: HostMatchScreen(existingMatch: match)),
    );
    if (updated is MatchModel && mounted) {
      setState(() => match = updated);
    }
  }

  Future<void> _joinMatch() async {
    if (_currentUserId.isEmpty) return;
    setState(() => _isLoading = true);

    try {
      final updatedMatch = await MatchService().joinMatch(match);
      if (!mounted) return;
      setState(() => match = updatedMatch);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Joined ${match.sport} match!'),
          backgroundColor: AppTheme.accentDeep,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed: $e'), backgroundColor: AppTheme.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _toggleWaitlist() async {
    if (_currentUserId.isEmpty) return;
    setState(() => _isLoading = true);
    try {
      final updated = await MatchService().toggleWaitlist(match);
      if (!mounted) return;
      setState(() => match = updated);
      final bool isNowOn = updated.waitlistUserIds.contains(_currentUserId);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isNowOn
                ? 'Added to waitlist! We will notify you if a spot opens.'
                : 'Removed from waitlist.',
          ),
          backgroundColor: AppTheme.primary,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: AppTheme.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _leaveOrDeleteMatch() async {
    final bool isHost = match.hostId == _currentUserId;
    final String action = isHost ? 'Delete' : 'Leave';

    final bool? confirm = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('$action Match?'),
        content: Text(
          isHost
              ? 'This will cancel the event entirely. All players will be notified.'
              : 'Are you sure you want to drop out?',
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
      final updatedMatch = await MatchService().leaveOrDeleteMatch(match);
      if (!mounted) return;
      if (updatedMatch == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Match Cancelled & Players Notified')),
        );
        Navigator.pop(context);
      } else {
        setState(() => match = updatedMatch);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('You left the match')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: AppTheme.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _addToCalendar() async {
    final DateTime start = match.effectiveDateTime ?? DateTime.now();
    final DateTime end = start.add(Duration(minutes: match.durationMinutes));
    String fmt(DateTime dt) {
      final u = dt.toUtc();
      String two(int n) => n.toString().padLeft(2, '0');
      return '${u.year}${two(u.month)}${two(u.day)}T${two(u.hour)}${two(u.minute)}00Z';
    }

    final uri = Uri.https('calendar.google.com', '/calendar/render', {
      'action': 'TEMPLATE',
      'text': '${match.sport}: ${match.title}',
      'dates': '${fmt(start)}/${fmt(end)}',
      'location': match.address.isNotEmpty ? match.address : match.venue,
      'details':
          'Hosted on SportMatch (${match.skillLevel} • ${match.environment} • ${match.feeLabel}). ${match.notes}',
    });

    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open Calendar app.')),
        );
      }
    } catch (e) {
      debugPrint('Calendar launch error: $e');
    }
  }

  void _showQrDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Match Invite QR'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: QrImageView(
                data: 'sportmatch://match/${match.id}',
                version: QrVersions.auto,
                size: 190,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              match.title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            const SizedBox(height: 4),
            Text(
              '${match.smartTime} • ${match.venue}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12.5, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.pop(context);
              _shareMatch();
            },
            icon: const Icon(Icons.share_rounded, size: 16),
            label: const Text('Share'),
          ),
        ],
      ),
    );
  }

  Future<void> _setStatus(String status) async {
    try {
      final updated = await MatchService().setPlayerStatus(match, status);
      if (mounted) setState(() => match = updated);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Status update failed: $e')),
        );
      }
    }
  }

  Future<void> _giveKudos(String userId, String userName) async {
    if (_givenKudosIds.contains(userId)) return;
    try {
      await MatchService().sendKudos(
        matchId: match.id,
        targetUserId: userId,
        match: match,
      );
      if (mounted) {
        setState(() {
          _givenKudosIds = {..._givenKudosIds, userId};
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Sent Good Sport kudos to $userName! 👍'),
            backgroundColor: AppTheme.accentDeep,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not send kudos: $e')),
        );
      }
    }
  }

  Future<void> _sendChat({bool isQuestion = false}) async {
    final text = _chatController.text.trim();
    if (text.isEmpty || _isSendingChat) return;

    setState(() => _isSendingChat = true);
    _chatController.clear();
    try {
      await MatchService().sendChatMessage(
        matchId: match.id,
        text: text,
        isQuestion: isQuestion,
        match: match,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to send: $e'), backgroundColor: AppTheme.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _isSendingChat = false);
    }
  }

  void _showReportDialog() {
    const reasons = [
      'Spam or misleading info',
      'Inappropriate language / content',
      'Fake event / no-show host',
      'Safety concern',
    ];
    String selectedReason = reasons.first;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Report Match'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: reasons
                .map(
                  (r) => ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      selectedReason == r
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                      color: AppTheme.primary,
                    ),
                    title: Text(r),
                    onTap: () => setDialogState(() => selectedReason = r),
                  ),
                )
                .toList(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.danger,
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                Navigator.pop(context);
                try {
                  await MatchService().reportContent(
                    targetType: 'match',
                    targetId: match.id,
                    reason: selectedReason,
                  );
                  if (mounted) {
                    ScaffoldMessenger.of(this.context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Report submitted. Thank you for keeping SportMatch safe.',
                        ),
                      ),
                    );
                  }
                } catch (e) {
                  if (mounted) {
                    ScaffoldMessenger.of(this.context).showSnackBar(
                      SnackBar(
                        content: Text('Could not submit report: $e'),
                        backgroundColor: AppTheme.danger,
                      ),
                    );
                  }
                }
              },
              child: const Text('Submit Report'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmRemovePlayer(String playerId, String playerName) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove Player?'),
        content: Text('Remove $playerName from this match? They will be notified.'),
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
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (confirm != true) return;
    setState(() => _isLoading = true);
    try {
      final updated = await MatchService().removePlayerAsHost(match, playerId);
      if (mounted) {
        setState(() => match = updated);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$playerName removed from match')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: AppTheme.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showJoinDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Join Match'),
        content: const Text('Confirm you want to join this game?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              Navigator.pop(context);
              _joinMatch();
            },
            child: const Text('Join'),
          ),
        ],
      ),
    );
  }

  Widget _glassAppBarIcon(IconData icon, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.all(6.0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.28),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: 0.3)),
            ),
            child: IconButton(
              icon: Icon(icon, color: Colors.white, size: 20),
              onPressed: onTap,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream: _matchStream,
      builder: (context, matchSnap) {
        if (matchSnap.hasData && !matchSnap.data!.exists) {
          return Scaffold(
            extendBodyBehindAppBar: true,
            appBar: AppBar(title: const Text('Match Details')),
            body: LiquidGlassBackground(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: LiquidGlassCard(
                    borderRadius: 24,
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.event_busy_rounded,
                          size: 52,
                          color: AppTheme.danger,
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Match Cancelled',
                          style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'This match is no longer available.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Go Back'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        if (matchSnap.hasData && matchSnap.data!.exists) {
          try {
            match = MatchModel.fromFirestore(matchSnap.data!);
          } catch (_) {}
        }

        final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color subTextColor = isDark ? Colors.white70 : const Color(0xFF475569);

    final bool isHost = match.hostId == _currentUserId;
    final bool isJoined = match.joinedUserIds.contains(_currentUserId);
    final bool isFull = match.currentPlayers >= match.totalSlots;
    final bool isWaitlisted = match.waitlistUserIds.contains(_currentUserId);

    final DateTime? matchDate = match.effectiveDateTime;
    final bool isExpired = matchDate != null && matchDate.isBefore(DateTime.now());

    String btnText = 'Join Now';
    List<Color> btnColors = const [AppTheme.primary, AppTheme.primaryBright];
    VoidCallback? btnAction = _showJoinDialog;

    if (isExpired) {
      btnText = 'Match Ended';
      btnColors = [Colors.grey.shade600, Colors.grey.shade700];
      btnAction = null;
    } else if (isHost) {
      btnText = 'Cancel Event';
      btnColors = const [Color(0xFFDC2626), Color(0xFFEF4444)];
      btnAction = _leaveOrDeleteMatch;
    } else if (isJoined) {
      btnText = 'Leave Match';
      btnColors = const [Color(0xFFE11D48), Color(0xFFF43F5E)];
      btnAction = _leaveOrDeleteMatch;
    } else if (isFull) {
      btnText = isWaitlisted ? 'On Waitlist (Tap to Leave)' : 'Notify If Spot Opens';
      btnColors = isWaitlisted
          ? const [Color(0xFF475569), Color(0xFF334155)]
          : const [Color(0xFFD97706), Color(0xFFF59E0B)];
      btnAction = _toggleWaitlist;
    }

    return Scaffold(
      extendBody: true,
      body: LiquidGlassBackground(
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              expandedHeight: 220,
              pinned: true,
              elevation: 0,
              scrolledUnderElevation: 0,
              surfaceTintColor: Colors.transparent,
              backgroundColor: const Color(0xFF14171F),
              leading: _glassAppBarIcon(
                Icons.arrow_back_rounded,
                () => Navigator.pop(context),
              ),
              actions: [
                if (isHost && !isExpired)
                  _glassAppBarIcon(Icons.edit_rounded, _openEditMatch),
                if (!isHost)
                  _glassAppBarIcon(Icons.flag_outlined, _showReportDialog),
                _glassAppBarIcon(Icons.qr_code_rounded, _showQrDialog),
                _glassAppBarIcon(Icons.share_rounded, _shareMatch),
                const SizedBox(width: 6),
              ],
              flexibleSpace: FlexibleSpaceBar(
                background: Stack(
                  fit: StackFit.expand,
                  children: [
                    Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF1D222D), Color(0xFF101318)],
                        ),
                      ),
                    ),
                    // Soft radial spotlight behind the sport icon
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 26),
                        child: Container(
                          width: 170,
                          height: 170,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              colors: [
                                AppTheme.accent.withValues(alpha: 0.22),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 26),
                        child: Hero(
                          tag: 'sport_img_${match.id}',
                          child: SizedBox(
                            width: 150,
                            height: 150,
                            child: Image.asset(
                              SportAssets.getAsset(match.sport),
                              fit: BoxFit.contain,
                              cacheWidth: 420,
                              errorBuilder: (_, _, _) => const Icon(
                                Icons.sports_handball_rounded,
                                size: 72,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    // Subtle bottom curve blending into the page canvas
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: -1,
                      child: Container(
                        height: 22,
                        decoration: BoxDecoration(
                          color: isDark ? AppTheme.darkBg : AppTheme.lightBg,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(28),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 8, 18, 110),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header Glass Card
                    LiquidGlassCard(
                      borderRadius: 24,
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${match.sport.toUpperCase()} • ${match.skillLevel.toUpperCase()} • ${match.environment.toUpperCase()}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                    color: isDark
                                        ? AppTheme.primaryDarkMode
                                        : AppTheme.primary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              _pill(
                                match.feeLabel,
                                (match.feePerPlayer <= 0
                                        ? AppTheme.accent
                                        : AppTheme.primary)
                                    .withValues(alpha: 0.14),
                                match.feePerPlayer <= 0
                                    ? (isDark
                                        ? AppTheme.accent
                                        : AppTheme.accentDeep)
                                    : (isDark
                                        ? AppTheme.primaryDarkMode
                                        : AppTheme.primary),
                              ),
                              if (match.allowedGender != 'Any') ...[
                                const SizedBox(width: 6),
                                _pill(
                                  match.allowedGender,
                                  Colors.purple.withValues(alpha: 0.14),
                                  isDark
                                      ? Colors.purpleAccent.shade100
                                      : Colors.purple.shade700,
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            match.title,
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.6,
                              height: 1.15,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              Icon(Icons.schedule_rounded, size: 16, color: subTextColor),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  '${match.smartTime} • ${match.durationMinutes} min',
                                  style: TextStyle(
                                    color: subTextColor,
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ),
                              TextButton.icon(
                                onPressed: _addToCalendar,
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                icon: Icon(
                                  Icons.calendar_month_rounded,
                                  size: 16,
                                  color: isDark
                                      ? AppTheme.accent
                                      : AppTheme.primary,
                                ),
                                label: Text(
                                  'Add to Calendar',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: isDark
                                        ? AppTheme.accent
                                        : AppTheme.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Stats & Directions Row
                    Row(
                      children: [
                        Expanded(
                          child: LiquidGlassCard(
                            borderRadius: 22,
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.people_alt_rounded,
                                  color: isDark
                                      ? AppTheme.primaryDarkMode
                                      : AppTheme.primary,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  '${match.currentPlayers}/${match.totalSlots}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 20,
                                    color: textColor,
                                  ),
                                ),
                                Text(
                                  'Players Joined',
                                  style: TextStyle(color: subTextColor, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: LiquidGlassCard(
                            borderRadius: 22,
                            padding: const EdgeInsets.all(16),
                            onTap: _launchMaps,
                            customBorder: Border.all(
                              color: AppTheme.accent.withValues(alpha: 0.55),
                              width: 1.4,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.location_on_rounded,
                                      color: AppTheme.accent,
                                      size: 20,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      'Get Directions',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: isDark
                                            ? AppTheme.accent
                                            : AppTheme.accentDeep,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  match.venue,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 16,
                                    color: textColor,
                                  ),
                                ),
                                if (match.address.isNotEmpty)
                                  Text(
                                    match.address,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: subTextColor,
                                      fontSize: 11.5,
                                      height: 1.25,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 16),

                    // Participants Card
                    LiquidGlassCard(
                      borderRadius: 24,
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Who is Playing',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: textColor,
                                ),
                              ),
                              if (isJoined && isExpired)
                                Text(
                                  'Tap 👍 on teammate for kudos',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: isDark
                                        ? AppTheme.accent
                                        : AppTheme.accentDeep,
                                  ),
                                )
                              else if (isHost && match.joinedUserIds.length > 1)
                                Text(
                                  'Hold avatar to remove',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: subTextColor,
                                  ),
                                ),
                            ],
                          ),
                          if (isJoined && !isExpired) ...[
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                _buildStatusChip('ready', 'Ready'),
                                _buildStatusChip('on_the_way', 'On My Way'),
                                _buildStatusChip('late', 'Running Late'),
                              ],
                            ),
                          ],
                          const SizedBox(height: 14),
                          _buildParticipantsList(
                            context,
                            canGiveKudos: isJoined && isExpired,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // Rules & Notes Card
                    LiquidGlassCard(
                      borderRadius: 24,
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Rules & Notes',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: textColor,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            match.notes.isEmpty
                                ? 'No special rules provided.'
                                : match.notes,
                            style: TextStyle(color: subTextColor, height: 1.55),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // In-Match Group Chat Card
                    LiquidGlassCard(
                      borderRadius: 24,
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.chat_bubble_outline_rounded,
                                size: 20,
                                color: AppTheme.accent,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                (isJoined || isHost)
                                    ? 'Match Chat'
                                    : 'Match Chat & Q&A',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: textColor,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _buildChatSection(
                            isJoined || isHost,
                            textColor,
                            subTextColor,
                            isDark,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(18, 0, 18, 16),
        child: GestureDetector(
          onTapDown: (_) => _btnController.forward(),
          onTapUp: (_) => _btnController.reverse(),
          onTapCancel: () => _btnController.reverse(),
          child: ScaleTransition(
            scale: _btnScale,
            child: LiquidGlassButton(
              label: btnText,
              colors: btnColors,
              isLoading: _isLoading,
              onPressed: btnAction,
            ),
          ),
        ),
      ),
    );
      },
    );
  }

  Widget _pill(String text, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: fg,
          fontWeight: FontWeight.w800,
          fontSize: 11.5,
        ),
      ),
    );
  }

  Widget _buildChatSection(
    bool canSend,
    Color textColor,
    Color subTextColor,
    bool isDark,
  ) {
    return Column(
      children: [
        StreamBuilder<QuerySnapshot>(
          stream: _chatStream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'Could not load chat messages.',
                  style: TextStyle(color: AppTheme.danger, fontSize: 13),
                ),
              );
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              );
            }

            final docs = (snapshot.data?.docs ?? const [])
                .where((doc) {
                  final data = (doc.data() as Map<String, dynamic>?) ?? {};
                  return !_blockedUserIds.contains(data['senderId']);
                })
                .toList()
                .reversed
                .toList();
            if (docs.isEmpty) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  canSend
                      ? 'No messages yet. Say hi to your squad!'
                      : 'Join the match to chat with players.',
                  style: TextStyle(color: subTextColor, fontSize: 13),
                ),
              );
            }

            return ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: docs.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final data =
                    (docs[index].data() as Map<String, dynamic>?) ?? {};
                final bool isMe = data['senderId'] == _currentUserId;
                final bool isQuestion = data['isQuestion'] == true;
                final String sender = (data['senderName'] ?? 'Player').toString();
                final String text = (data['text'] ?? '').toString();

                return Align(
                  alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 260),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      gradient: isMe ? AppTheme.brandGradient : null,
                      color: isMe
                          ? null
                          : (isDark
                              ? Colors.white.withValues(alpha: 0.08)
                              : Colors.white.withValues(alpha: 0.78)),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (!isMe || isQuestion)
                          Text(
                            isQuestion ? '$sender • Q&A' : sender,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: isMe
                                  ? Colors.white70
                                  : (isDark
                                      ? AppTheme.accent
                                      : AppTheme.primary),
                            ),
                          ),
                        Text(
                          text,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: isMe ? Colors.white : textColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
        if (_currentUserId.isNotEmpty) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _chatController,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _sendChat(isQuestion: !canSend),
                  decoration: InputDecoration(
                    hintText: canSend
                        ? 'Message squad...'
                        : 'Ask host a question...',
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                decoration: BoxDecoration(
                  gradient: AppTheme.accentGradient,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: IconButton(
                  icon: _isSendingChat
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(Icons.send_rounded, color: Colors.white),
                  onPressed: _isSendingChat
                      ? null
                      : () => _sendChat(isQuestion: !canSend),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildStatusChip(String value, String label) {
    final bool selected = match.playerStatuses[_currentUserId] == value;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color activeColor =
        value == 'late' ? AppTheme.warning : AppTheme.accentDeep;
    return GestureDetector(
      onTap: () => _setStatus(value),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected
              ? activeColor.withValues(alpha: isDark ? 0.25 : 0.16)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected
                ? activeColor
                : Colors.grey.withValues(alpha: 0.35),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: selected
                ? (isDark && value != 'late' ? AppTheme.accent : activeColor)
                : (isDark ? Colors.white70 : const Color(0xFF475569)),
          ),
        ),
      ),
    );
  }

  Widget _buildParticipantsList(
    BuildContext context, {
    bool canGiveKudos = false,
  }) {
    final int realUserCount = match.joinedUserIds.length;
    int guestCount = match.currentPlayers - realUserCount;
    if (guestCount < 0) guestCount = 0;

    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return SizedBox(
      height: 74,
      child: FutureBuilder<List<QueryDocumentSnapshot<Map<String, dynamic>>>>(
        future: _getParticipantsFuture(match.joinedUserIds),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Text(
                'Could not load player list',
                style: TextStyle(
                  color: isDark ? Colors.white60 : Colors.grey[600],
                ),
              ),
            );
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const SizedBox();
          }

          final users = snapshot.data ?? const [];
          final int fetchedCount = users.length;
          final int missingUserCount =
              (realUserCount - fetchedCount).clamp(0, realUserCount);
          final int displayTotal = fetchedCount + missingUserCount + guestCount;

          if (displayTotal == 0) {
            return Center(
              child: Text(
                'No players yet',
                style: TextStyle(
                  color: isDark ? Colors.white60 : Colors.grey[600],
                ),
              ),
            );
          }

          return ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: displayTotal,
            itemBuilder: (context, index) {
              if (index < fetchedCount) {
                final doc = users[index];
                final data = doc.data();
                final String userName = (data['name'] ?? 'Player').toString();
                final String firstLetter =
                    userName.isNotEmpty ? userName[0].toUpperCase() : '?';
                final String photoUrl = (data['photoUrl'] ?? '').toString();
                final String? playerStatus = match.playerStatuses[doc.id];
                final bool showKudosBtn =
                    canGiveKudos && doc.id != _currentUserId;
                final bool kudosSent = _givenKudosIds.contains(doc.id);

                return Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: InkWell(
                    onTap: () {
                      Navigator.push(
                        context,
                        FancyRoute(page: UserProfileView(userId: doc.id)),
                      );
                    },
                    onLongPress: (match.hostId == _currentUserId &&
                            doc.id != _currentUserId)
                        ? () => _confirmRemovePlayer(doc.id, userName)
                        : null,
                    borderRadius: BorderRadius.circular(45),
                    child: Column(
                      children: [
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            UserAvatar(
                              photoUrl: photoUrl,
                              size: 48,
                              fallbackInitial: firstLetter,
                              borderColor: AppTheme.accent,
                              borderWidth: 2,
                              backgroundColor:
                                  isDark ? Colors.grey[800] : Colors.grey[200],
                            ),
                            if (showKudosBtn)
                              Positioned(
                                right: -4,
                                bottom: -2,
                                child: GestureDetector(
                                  onTap: kudosSent
                                      ? null
                                      : () => _giveKudos(doc.id, userName),
                                  child: Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      color: kudosSent
                                          ? AppTheme.accentDeep
                                          : AppTheme.primary,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 1.5,
                                      ),
                                    ),
                                    child: Icon(
                                      kudosSent
                                          ? Icons.check_rounded
                                          : Icons.thumb_up_alt_rounded,
                                      size: 11,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              )
                            else if (playerStatus != null)
                              Positioned(
                                right: -2,
                                bottom: -2,
                                child: Container(
                                  width: 14,
                                  height: 14,
                                  decoration: BoxDecoration(
                                    color: playerStatus == 'late'
                                        ? AppTheme.warning
                                        : (playerStatus == 'on_the_way'
                                            ? AppTheme.primary
                                            : AppTheme.accentDeep),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white,
                                      width: 1.5,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          userName.split(' ')[0],
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: isDark ? Colors.white70 : const Color(0xFF334155),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              final bool isMissingProfile =
                  index < fetchedCount + missingUserCount;
              return Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Column(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : Colors.grey[200],
                        border: Border.all(
                          color: Colors.grey.withValues(alpha: 0.4),
                          width: 1.5,
                        ),
                      ),
                      child: Icon(Icons.person_outline, color: Colors.grey.shade400),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      isMissingProfile ? 'Player' : 'Guest',
                      style: TextStyle(
                        fontSize: 11,
                        color: isDark ? Colors.white60 : Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

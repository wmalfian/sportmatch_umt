// File: lib/features/matches/widgets/match_card.dart
import 'package:flutter/material.dart';
import 'package:sportmatch_umt/core/models/match_model.dart';
import 'package:sportmatch_umt/features/matches/screens/match_details_screen.dart';
import 'package:sportmatch_umt/core/routing/fancy_route.dart';
import 'package:sportmatch_umt/core/services/user_profile_cache.dart';
import 'package:sportmatch_umt/core/theme/app_theme.dart';
import 'package:sportmatch_umt/features/profile/screens/user_profile_view.dart';
import 'package:sportmatch_umt/core/utils/sport_assets.dart';
import 'package:sportmatch_umt/core/widgets/liquid_glass.dart';
import 'package:sportmatch_umt/core/widgets/user_avatar.dart';

class MatchCard extends StatelessWidget {
  final MatchModel match;
  final String? distanceLabel;
  final Widget? footerAction;
  final String heroScope;

  const MatchCard({
    super.key,
    required this.match,
    this.distanceLabel,
    this.footerAction,
    this.heroScope = 'default',
  });

  String get _heroTag => 'sport_img_${heroScope}_${match.id}';

  Color _getStatusColor() {
    final int remaining = match.totalSlots - match.currentPlayers;
    if (remaining <= 0) return AppTheme.danger;
    if (remaining <= 2) return AppTheme.warning;
    return AppTheme.success;
  }

  String _getStatusLabel() {
    final int remaining = match.totalSlots - match.currentPlayers;
    if (remaining <= 0) return 'Full';
    if (remaining == 1) return '1 slot left';
    if (remaining <= 2) return '$remaining left';
    return 'Open';
  }

  @override
  Widget build(BuildContext context) {
    final Color statusColor = _getStatusColor();
    final String statusLabel = _getStatusLabel();
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color subColor = isDark ? Colors.white70 : const Color(0xFF475569);

    return RepaintBoundary(
      child: LiquidGlassCard(
        margin: const EdgeInsets.only(bottom: 12),
        borderRadius: 22,
        padding: const EdgeInsets.all(16),
        onTap: () {
          Navigator.push(
            context,
            FancyRoute(
              page: MatchDetailsScreen(
                match: match,
                heroTag: _heroTag,
              ),
            ),
          );
        },
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Sport Badge
                Container(
                  width: 62,
                  height: 62,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.06)
                        : const Color(0xFFF3F2EE),
                  ),
                  child: Hero(
                    tag: _heroTag,
                    child: Image.asset(
                      SportAssets.getAsset(match.sport),
                      fit: BoxFit.contain,
                      cacheWidth: 160,
                      cacheHeight: 160,
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.sports_handball_rounded,
                        size: 32,
                        color: AppTheme.primary,
                      ),
                    ),
                  ),
                ),

                const SizedBox(width: 14),

                // Match Info
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${match.sport.toUpperCase()} • ${match.skillLevel.toUpperCase()}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.6,
                                color: isDark
                                    ? const Color(0xFFFB923C)
                                    : AppTheme.accentDeep,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: statusColor.withValues(
                                alpha: isDark ? 0.22 : 0.13,
                              ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              statusLabel,
                              style: TextStyle(
                                color: statusColor,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Text(
                        match.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16.5,
                          letterSpacing: -0.3,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            Icons.schedule_rounded,
                            size: 13.5,
                            color: subColor,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              '${match.smartTime} • ${match.durationMinutes}m',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: subColor,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Icon(
                            match.environment == 'Online'
                                ? Icons.wifi_rounded
                                : Icons.location_on_rounded,
                            size: 13.5,
                            color: subColor,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              match.environment == 'Online'
                                  ? 'Online • ${match.venue}'
                                  : (distanceLabel != null
                                      ? '${match.venue} • $distanceLabel'
                                      : match.venue),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: subColor, fontSize: 12.5),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _MatchHostRow(
              hostId: match.hostId,
              initialName: match.hostName,
              initialPhotoUrl: match.hostPhotoUrl,
            ),
            const SizedBox(height: 10),
            // Bottom Slot Progress + Metadata Strip
            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: match.totalSlots > 0
                          ? (match.currentPlayers / match.totalSlots)
                              .clamp(0.0, 1.0)
                          : 0,
                      minHeight: 5,
                      backgroundColor: isDark
                          ? Colors.white.withValues(alpha: 0.08)
                          : const Color(0xFFEAE8E3),
                      valueColor: AlwaysStoppedAnimation<Color>(statusColor),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '${match.currentPlayers}/${match.totalSlots}',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12,
                    color: textColor,
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  flex: 0,
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: match.feePerPlayer <= 0
                              ? AppTheme.success
                                  .withValues(alpha: isDark ? 0.22 : 0.11)
                              : (isDark
                                  ? Colors.white.withValues(alpha: 0.09)
                                  : const Color(0xFFF1F0EC)),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          match.feeLabel,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color: match.feePerPlayer <= 0
                                ? (isDark
                                    ? const Color(0xFF4ADE80)
                                    : AppTheme.success)
                                : textColor,
                          ),
                        ),
                      ),
                      if (match.isPrivate)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.warning.withValues(
                              alpha: isDark ? 0.22 : 0.13,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.lock_outline_rounded,
                                size: 10,
                                color: AppTheme.warning,
                              ),
                              SizedBox(width: 3),
                              Text(
                                'Invite-Only',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.warning,
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (match.allowedGender != 'Any')
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.purple.withValues(
                              alpha: isDark ? 0.22 : 0.11,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            match.allowedGender,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: isDark
                                  ? Colors.purpleAccent.shade100
                                  : Colors.purple.shade700,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            if (footerAction != null) ...[
              const SizedBox(height: 12),
              Divider(
                height: 1,
                color: Colors.grey.withValues(alpha: 0.18),
              ),
              const SizedBox(height: 10),
              footerAction!,
            ],
          ],
        ),
      ),
    );
  }
}

class _MatchHostRow extends StatefulWidget {
  final String hostId;
  final String initialName;
  final String initialPhotoUrl;

  const _MatchHostRow({
    required this.hostId,
    required this.initialName,
    required this.initialPhotoUrl,
  });

  @override
  State<_MatchHostRow> createState() => _MatchHostRowState();
}

class _MatchHostRowState extends State<_MatchHostRow> {
  String _name = '';
  String _photoUrl = '';

  @override
  void initState() {
    super.initState();
    _resolveHost();
  }

  @override
  void didUpdateWidget(covariant _MatchHostRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.hostId != widget.hostId ||
        oldWidget.initialName != widget.initialName ||
        oldWidget.initialPhotoUrl != widget.initialPhotoUrl) {
      _resolveHost();
    }
  }

  void _resolveHost() {
    final cached = UserProfileCache.getCached(widget.hostId);

    // Prefer fresh host metadata carried by the match stream over stale cache.
    if (widget.initialName.isNotEmpty) {
      _name = widget.initialName;
      _photoUrl = widget.initialPhotoUrl;
      if (cached == null ||
          cached.name != widget.initialName ||
          cached.photoUrl != widget.initialPhotoUrl) {
        UserProfileCache.update(
          widget.hostId,
          name: widget.initialName,
          photoUrl: widget.initialPhotoUrl,
        );
      }
      return;
    }

    if (cached != null) {
      _name = cached.name;
      _photoUrl = cached.photoUrl;
      if (!cached.isExpired()) return;
    }

    UserProfileCache.fetch(
      widget.hostId,
      forceRefresh: cached != null && cached.isExpired(),
    ).then((fetched) {
      if (!mounted || fetched == null) return;
      if (fetched.name != _name || fetched.photoUrl != _photoUrl) {
        setState(() {
          _name = fetched.name;
          _photoUrl = fetched.photoUrl;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color subColor = isDark ? Colors.white70 : const Color(0xFF475569);
    final String displayName = _name.isNotEmpty ? _name : 'Host';

    return Align(
      alignment: Alignment.centerLeft,
      child: GestureDetector(
        onTap: widget.hostId.isEmpty
            ? null
            : () {
                Navigator.push(
                  context,
                  FancyRoute(page: UserProfileView(userId: widget.hostId)),
                );
              },
        behavior: HitTestBehavior.opaque,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            UserAvatar(
              photoUrl: _photoUrl,
              size: 22,
              fallbackInitial:
                  displayName.isNotEmpty ? displayName[0].toUpperCase() : 'H',
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: 'Hosted by ',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: subColor,
                      ),
                    ),
                    TextSpan(
                      text: displayName,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: textColor,
                      ),
                    ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (widget.hostId.isNotEmpty) ...[
              const SizedBox(width: 2),
              Icon(
                Icons.chevron_right_rounded,
                size: 15,
                color: subColor.withValues(alpha: 0.7),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

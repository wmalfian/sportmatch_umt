// File: lib/match_card.dart
import 'package:flutter/material.dart';
import 'match_model.dart';
import 'match_details_screen.dart';
import 'fancy_route.dart';
import 'theme/app_theme.dart';
import 'utils/sport_assets.dart';
import 'widgets/liquid_glass.dart';

class MatchCard extends StatelessWidget {
  final MatchModel match;
  final String? distanceLabel;
  final Widget? footerAction;

  const MatchCard({
    super.key,
    required this.match,
    this.distanceLabel,
    this.footerAction,
  });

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
            FancyRoute(page: MatchDetailsScreen(match: match)),
          );
        },
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Sport Badge
                Hero(
                  tag: 'sport_img_${match.id}',
                  child: Container(
                    width: 62,
                    height: 62,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.06)
                          : const Color(0xFFF3F2EE),
                    ),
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
                            Icons.location_on_rounded,
                            size: 13.5,
                            color: subColor,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              distanceLabel != null
                                  ? '${match.venue} • $distanceLabel'
                                  : match.venue,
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
            const SizedBox(height: 12),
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
                if (match.allowedGender != 'Any') ...[
                  const SizedBox(width: 6),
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

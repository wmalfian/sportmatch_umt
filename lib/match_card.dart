// File: lib/match_card.dart
import 'package:flutter/material.dart';
import 'match_model.dart';
import 'match_details_screen.dart'; 
import 'fancy_route.dart'; 

class MatchCard extends StatelessWidget {
  final MatchModel match;

  const MatchCard({super.key, required this.match});

  String _getSportAsset(String sport) {
    switch (sport.toLowerCase()) {
      case 'futsal': case 'football': case 'soccer': return 'assets/images/football.png';
      case 'badminton': return 'assets/images/badminton.png';
      case 'basketball': return 'assets/images/basketball.png';
      case 'chess': return 'assets/images/chess.png';
      case 'hockey': return 'assets/images/hockey.png';
      case 'rugby': return 'assets/images/rugby.png';
      case 'ping pong': case 'table tennis': return 'assets/images/pingpong.png';
      case 'tennis': return 'assets/images/tennis.png';
      default: return 'assets/images/others.png'; 
    }
  }

  // --- NEW: TRICOLOR STATUS LOGIC ---
  Color _getStatusColor() {
    int remaining = match.totalSlots - match.currentPlayers;
    if (remaining <= 0) return Colors.redAccent; // Full
    if (remaining <= 2) return Colors.orange;    // Almost Full (1 or 2 slots left)
    return const Color(0xFF00C9A7);              // Green (Plenty of space)
  }
  // ----------------------------------

  @override
  Widget build(BuildContext context) {
    final Color statusColor = _getStatusColor(); // Calculate color dynamically
    
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color cardColor = Theme.of(context).cardTheme.color ?? Colors.white;
    final Color textColor = isDark ? Colors.white : Colors.black87;

    return GestureDetector(
      onTap: () {
        Navigator.push(context, FancyRoute(page: MatchDetailsScreen(match: match)));
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 16), 
        decoration: BoxDecoration(
          color: cardColor,
          borderRadius: BorderRadius.circular(24),
          boxShadow: [
            BoxShadow(
              color: Theme.of(context).cardTheme.shadowColor ?? Colors.black12,
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: Stack(
            children: [
              // Status Strip (Uses the new color)
              Positioned(
                left: 0, top: 0, bottom: 0,
                child: Container(width: 6, color: statusColor),
              ),

              Padding(
                padding: const EdgeInsets.fromLTRB(24, 20, 20, 20),
                child: Row(
                  children: [
                    // Hero Image
                    Hero(
                      tag: "sport_img_${match.id}", 
                      child: SizedBox(
                        width: 75, height: 75,
                        child: Image.asset(
                          _getSportAsset(match.sport),
                          fit: BoxFit.contain, 
                        ),
                      ),
                    ),
                    
                    const SizedBox(width: 20),

                    // Info Column
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            match.title, 
                            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: textColor)
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Icon(Icons.calendar_today_rounded, size: 14, color: Colors.grey[400]),
                              const SizedBox(width: 6),
                              Text(match.smartTime, style: TextStyle(color: Colors.grey[400], fontSize: 13, fontWeight: FontWeight.w600)),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              Icon(Icons.location_on_rounded, size: 14, color: Colors.grey[400]),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(match.venue, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.grey[400], fontSize: 12))
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // Players Count
                    Column(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(color: statusColor.withValues(alpha: 0.2), width: 3),
                          ),
                          child: Text(
                            "${match.currentPlayers}",
                            style: TextStyle(fontWeight: FontWeight.w900, color: statusColor, fontSize: 14),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text("/${match.totalSlots}", style: TextStyle(color: Colors.grey[400], fontSize: 11)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// File: lib/skeleton_match_card.dart
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

class SkeletonMatchCard extends StatelessWidget {
  const SkeletonMatchCard({super.key});

  @override
  Widget build(BuildContext context) {
    // Colors for Light vs Dark mode
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color baseColor = isDark ? Colors.grey[800]! : Colors.grey[300]!;
    final Color highlightColor = isDark ? Colors.grey[700]! : Colors.grey[100]!;
    final Color cardColor = Theme.of(context).cardTheme.color ?? Colors.white;

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.fromLTRB(24, 20, 20, 20),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(24),
        // No shadow to keep it looking "flat" while loading
      ),
      child: Shimmer.fromColors(
        baseColor: baseColor,
        highlightColor: highlightColor,
        child: Row(
          children: [
            // 1. Fake Image Box
            Container(
              width: 75, height: 75,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
              ),
            ),
            
            const SizedBox(width: 20),

            // 2. Fake Text Lines
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title Bar
                  Container(height: 16, width: double.infinity, color: Colors.white),
                  const SizedBox(height: 10),
                  // Date Bar
                  Container(height: 12, width: 100, color: Colors.white),
                  const SizedBox(height: 8),
                  // Venue Bar
                  Container(height: 12, width: 140, color: Colors.white),
                ],
              ),
            ),

            const SizedBox(width: 10),

            // 3. Fake Circle (Player Count)
            Container(
              width: 40, height: 40,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

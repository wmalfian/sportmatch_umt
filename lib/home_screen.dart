// File: lib/home_screen.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'match_model.dart';
import 'match_card.dart';
import 'notification_screen.dart';
import 'fancy_route.dart';
import 'skeleton_match_card.dart';

enum MatchSort { newest, oldest, soonest, latest, mostSlots, leastSlots }

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String selectedCategory = 'All';
  String selectedDate = 'Anytime';
  bool hideFullGames = false;
  MatchSort _currentSort = MatchSort.newest;

  String searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  // --- UPDATED: PARSE BOTH DATE AND TIME ---
  DateTime? _parseMatchDate(String dateStr) {
    try {
      // Input Format: "January 7, 5:41 PM"
      List<String> mainParts = dateStr.split(',');
      if (mainParts.length < 2) return null;

      String datePart = mainParts[0].trim(); // "January 7"
      String timePart = mainParts[1].trim(); // "5:41 PM"

      // 1. Parse Date
      List<String> dateComponents = datePart.split(' ');
      String monthName = dateComponents[0];
      int day = int.parse(dateComponents[1]);

      Map<String, int> months = {
        "January": 1,
        "February": 2,
        "March": 3,
        "April": 4,
        "May": 5,
        "June": 6,
        "July": 7,
        "August": 8,
        "September": 9,
        "October": 10,
        "November": 11,
        "December": 12,
      };

      int month = months[monthName] ?? 1;
      int year = DateTime.now().year;

      // 2. Parse Time (Handle AM/PM and 24h)
      int hour = 0;
      int minute = 0;

      if (timePart.contains("AM") || timePart.contains("PM")) {
        bool isPM = timePart.contains("PM");
        // Remove text to get "5:41"
        String cleanTime = timePart.replaceAll(RegExp(r'[A-Z]'), '').trim();
        List<String> timeSplit = cleanTime.split(':');
        hour = int.parse(timeSplit[0]);
        minute = int.parse(timeSplit[1]);

        if (isPM && hour != 12) hour += 12;
        if (!isPM && hour == 12) hour = 0;
      } else {
        // Fallback for 24h format
        List<String> timeSplit = timePart.split(':');
        hour = int.parse(timeSplit[0]);
        minute = int.parse(timeSplit[1]);
      }

      return DateTime(year, month, day, hour, minute);
    } catch (e) {
      return null;
    }
  }

  bool _isSameDay(DateTime? d1, DateTime d2) {
    if (d1 == null) return false;
    return d1.year == d2.year && d1.month == d2.month && d1.day == d2.day;
  }

  Future<void> _handleRefresh() async {
    await Future.delayed(const Duration(milliseconds: 1500));
    setState(() {});
  }

  void _showSortBottomSheet() {
    bool isDark = Theme.of(context).brightness == Brightness.dark;

    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        Color sheetTextColor = isDark ? Colors.white : Colors.black87;

        return Container(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "Sort Matches By",
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: sheetTextColor,
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.close, color: sheetTextColor),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              _buildSortOption(
                context,
                "Newest Posted",
                MatchSort.newest,
                Icons.new_releases_outlined,
                sheetTextColor,
              ),
              _buildSortOption(
                context,
                "Oldest Posted",
                MatchSort.oldest,
                Icons.history,
                sheetTextColor,
              ),
              const Divider(color: Colors.grey),

              _buildSortOption(
                context,
                "Soonest Match",
                MatchSort.soonest,
                Icons.access_time,
                sheetTextColor,
              ),
              _buildSortOption(
                context,
                "Latest Match",
                MatchSort.latest,
                Icons.calendar_month,
                sheetTextColor,
              ),
              const Divider(color: Colors.grey),

              _buildSortOption(
                context,
                "Most Open Slots",
                MatchSort.mostSlots,
                Icons.people_outline,
                sheetTextColor,
              ),
              _buildSortOption(
                context,
                "Nearly Full",
                MatchSort.leastSlots,
                Icons.group_add,
                sheetTextColor,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSortOption(
    BuildContext context,
    String label,
    MatchSort sortValue,
    IconData icon,
    Color baseColor,
  ) {
    bool isSelected = _currentSort == sortValue;
    return InkWell(
      onTap: () {
        setState(() => _currentSort = sortValue);
        Navigator.pop(context);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Icon(
              icon,
              color: isSelected
                  ? const Color(0xFF00C9A7)
                  : baseColor.withValues(alpha: 0.5),
            ),
            const SizedBox(width: 15),
            Text(
              label,
              style: TextStyle(
                fontSize: 16,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                color: isSelected ? const Color(0xFF00C9A7) : baseColor,
              ),
            ),
            const Spacer(),
            if (isSelected) const Icon(Icons.check, color: Color(0xFF00C9A7)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color bgColor = Theme.of(context).scaffoldBackgroundColor;
    final Color cardColor = Theme.of(context).cardTheme.color ?? Colors.white;
    final Color textColor = isDark ? Colors.white : Colors.black87;
    final String currentUserId = FirebaseAuth.instance.currentUser?.uid ?? "";

    return Scaffold(
      backgroundColor: bgColor,
      body: RefreshIndicator(
        onRefresh: _handleRefresh,
        color: const Color(0xFF00C9A7),
        backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
        edgeOffset: 280.0,

        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              pinned: true,
              floating: true,
              snap: true,
              elevation: 0,
              backgroundColor: const Color(0xFF00509D),
              expandedHeight: 60,
              flexibleSpace: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF00509D), Color(0xFF003060)],
                  ),
                ),
              ),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Icon(
                      Icons.sports_handball,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Text(
                    "SportMatch UMT",
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 20,
                    ),
                  ),
                ],
              ),
              actions: [
                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('notifications')
                      .where('recipientId', isEqualTo: currentUserId)
                      .where('isRead', isEqualTo: false)
                      .snapshots(),
                  builder: (context, snapshot) {
                    int unreadCount = 0;
                    if (snapshot.hasData) {
                      unreadCount = snapshot.data!.docs.length;
                    }

                    return Stack(
                      alignment: Alignment.center,
                      children: [
                        IconButton(
                          icon: const Icon(
                            Icons.notifications_outlined,
                            color: Colors.white,
                            size: 28,
                          ),
                          onPressed: () {
                            Navigator.push(
                              context,
                              FancyRoute(page: const NotificationScreen()),
                            );
                          },
                        ),
                        if (unreadCount > 0)
                          Positioned(
                            right: 11,
                            top: 11,
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                color: Colors.red,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: Colors.white,
                                  width: 1.5,
                                ),
                              ),
                              constraints: const BoxConstraints(
                                minWidth: 16,
                                minHeight: 16,
                              ),
                              child: Text(
                                unreadCount > 9 ? '9+' : '$unreadCount',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                ),
                const SizedBox(width: 10),
              ],
              automaticallyImplyLeading: false,
            ),

            SliverToBoxAdapter(
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 15, 16, 25),
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: const BorderRadius.vertical(
                    bottom: Radius.circular(25),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: isDark
                          ? Colors.black26
                          : Colors.black.withValues(alpha: 0.05),
                      blurRadius: 15,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _searchController,
                      style: TextStyle(color: textColor),
                      onChanged: (value) => setState(() => searchQuery = value),
                      decoration: InputDecoration(
                        hintText: 'Search games or sports...',
                        hintStyle: TextStyle(color: Colors.grey[400]),
                        prefixIcon: const Icon(
                          Icons.search,
                          color: Color(0xFF00509D),
                        ),
                        filled: true,
                        fillColor: isDark
                            ? Colors.grey[800]
                            : const Color(0xFFF5F7FA),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(15),
                          borderSide: BorderSide.none,
                        ),
                        contentPadding: const EdgeInsets.symmetric(vertical: 0),
                      ),
                    ),
                    const SizedBox(height: 15),

                    Row(
                      children: [
                        _buildDateChip('Anytime'),
                        const SizedBox(width: 8),
                        _buildDateChip('Today'),

                        const Spacer(),

                        GestureDetector(
                          onTap: () =>
                              setState(() => hideFullGames = !hideFullGames),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: hideFullGames
                                  ? const Color(0xFF00C9A7).withValues(alpha: 0.1)
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: hideFullGames
                                    ? const Color(0xFF00C9A7)
                                    : (isDark
                                          ? Colors.grey[700]!
                                          : Colors.grey.shade300),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  hideFullGames
                                      ? Icons.check_circle
                                      : Icons.circle_outlined,
                                  size: 18,
                                  color: hideFullGames
                                      ? const Color(0xFF00C9A7)
                                      : (isDark
                                            ? Colors.grey[400]
                                            : Colors.grey),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  "Hide Full",
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: hideFullGames
                                        ? const Color(0xFF00C9A7)
                                        : (isDark
                                              ? Colors.grey[400]
                                              : Colors.grey[800]),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(width: 8),

                        InkWell(
                          onTap: _showSortBottomSheet,
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.grey[800]
                                  : Colors.grey[100],
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isDark
                                    ? Colors.transparent
                                    : Colors.grey.shade300,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.tune,
                                  size: 16,
                                  color: isDark
                                      ? Colors.white
                                      : Colors.grey[700],
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  "Sort",
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: isDark
                                        ? Colors.white
                                        : Colors.grey[800],
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 15),

                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _buildSportChip('All', Icons.grid_view),
                          _buildSportChip('Futsal', Icons.sports_soccer),
                          _buildSportChip('Football', Icons.sports_soccer),
                          _buildSportChip('Badminton', Icons.sports_tennis),
                          _buildSportChip(
                            'Basketball',
                            Icons.sports_basketball,
                          ),
                          _buildSportChip('Ping Pong', Icons.sports_tennis),
                          _buildSportChip('Rugby', Icons.sports_rugby),
                          _buildSportChip('Chess', Icons.extension),
                          _buildSportChip('Hockey', Icons.sports_hockey),
                          _buildSportChip('Tennis', Icons.sports_tennis),
                          _buildSportChip('Others', Icons.sports_handball),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('matches')
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return SliverPadding(
                    padding: const EdgeInsets.all(16),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => const SkeletonMatchCard(),
                        childCount: 6,
                      ),
                    ),
                  );
                }

                Widget emptyContent = SliverFillRemaining(
                  hasScrollBody: false,
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.sports_soccer_outlined,
                          size: 80,
                          color: Colors.grey[300],
                        ),
                        const SizedBox(height: 15),
                        Text(
                          "No matches found.",
                          style: TextStyle(
                            color: Colors.grey[500],
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          "Why not create the first one?",
                          style: TextStyle(
                            color: Colors.grey[400],
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 25),
                      ],
                    ),
                  ),
                );

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return emptyContent;
                }

                var allMatches = snapshot.data!.docs
                    .map((doc) => MatchModel.fromFirestore(doc))
                    .toList();

                var displayedMatches = allMatches.where((match) {
                  bool matchesCategory =
                      (selectedCategory == 'All') ||
                      (match.sport == selectedCategory);

                  bool matchesSearch =
                      searchQuery.isEmpty ||
                      match.title.toLowerCase().contains(
                        searchQuery.toLowerCase(),
                      ) ||
                      match.sport.toLowerCase().contains(
                        searchQuery.toLowerCase(),
                      );

                  bool matchesFull =
                      !hideFullGames ||
                      (match.currentPlayers < match.totalSlots);

                  // --- FIX: EXACT TIME COMPARISON ---
                  bool matchesDate = true;
                  DateTime? matchDate = _parseMatchDate(match.time);

                  if (matchDate != null) {
                    final now = DateTime.now();

                    // 1. If the exact time (Date + Hour + Min) is BEFORE now, hide it.
                    if (matchDate.isBefore(now)) {
                      return false;
                    }

                    // 2. Chip Logic (Today vs Tomorrow)
                    if (selectedDate == 'Today') {
                      matchesDate = _isSameDay(matchDate, now);
                    } else if (selectedDate == 'Tomorrow') {
                      matchesDate = _isSameDay(
                        matchDate,
                        now.add(const Duration(days: 1)),
                      );
                    }
                  }
                  // ----------------------------------

                  return matchesCategory &&
                      matchesSearch &&
                      matchesFull &&
                      matchesDate;
                }).toList();

                displayedMatches.sort((a, b) {
                  switch (_currentSort) {
                    case MatchSort.newest:
                      return 0;
                    case MatchSort.oldest:
                      return 0;
                    case MatchSort.soonest:
                      DateTime? dateA =
                          _parseMatchDate(a.time) ?? DateTime(2099);
                      DateTime? dateB =
                          _parseMatchDate(b.time) ?? DateTime(2099);
                      return dateA.compareTo(dateB);
                    case MatchSort.latest:
                      DateTime? dateA =
                          _parseMatchDate(a.time) ?? DateTime(1970);
                      DateTime? dateB =
                          _parseMatchDate(b.time) ?? DateTime(1970);
                      return dateB.compareTo(dateA);
                    case MatchSort.mostSlots:
                      int slotsA = a.totalSlots - a.currentPlayers;
                      int slotsB = b.totalSlots - b.currentPlayers;
                      return slotsB.compareTo(slotsA);
                    case MatchSort.leastSlots:
                      int slotsA = a.totalSlots - a.currentPlayers;
                      int slotsB = b.totalSlots - b.currentPlayers;
                      return slotsA.compareTo(slotsB);
                  }
                });

                if (displayedMatches.isEmpty) {
                  return emptyContent;
                }

                return SliverPadding(
                  padding: const EdgeInsets.all(16),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate((context, index) {
                      return TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0.0, end: 1.0),
                        curve: Curves.easeOutQuad,
                        duration: Duration(
                          milliseconds: 400 + (index * 100).clamp(0, 600),
                        ),
                        builder: (context, value, child) {
                          return Transform.translate(
                            offset: Offset(0, 50 * (1 - value)),
                            child: Opacity(opacity: value, child: child),
                          );
                        },
                        child: MatchCard(match: displayedMatches[index]),
                      );
                    }, childCount: displayedMatches.length),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDateChip(String label) {
    bool isSelected = selectedDate == label;
    bool isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: () => setState(() => selectedDate = label),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFF00C9A7).withValues(alpha: 0.2)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected
                ? const Color(0xFF00C9A7)
                : (isDark ? Colors.grey[700]! : Colors.grey[300]!),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected
                ? const Color(0xFF00C9A7)
                : (isDark ? Colors.grey[400] : Colors.grey[600]),
            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  Widget _buildSportChip(String label, IconData icon) {
    bool isSelected = selectedCategory == label;
    bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: () => setState(() => selectedCategory = label),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFF00509D) : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected
                  ? const Color(0xFF00509D)
                  : (isDark ? Colors.grey[700]! : Colors.grey.shade300),
            ),
          ),
          child: Row(
            children: [
              if (label != 'All') ...[
                Icon(
                  icon,
                  size: 16,
                  color: isSelected ? Colors.white : Colors.grey[500],
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  color: isSelected ? Colors.white : Colors.grey[600],
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

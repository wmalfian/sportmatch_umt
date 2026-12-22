// File: lib/main_layout.dart
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'home_screen.dart';
import 'my_games_screen.dart';
import 'profile_screen.dart';
import 'host_match_sheet.dart';
import 'fancy_route.dart';
import 'theme/app_theme.dart';
import 'services/match_service.dart';
import 'utils/url_utils.dart';
import 'widgets/connectivity_banner.dart';
import 'widgets/user_avatar.dart';

class MainLayout extends StatefulWidget {
  const MainLayout({super.key});

  @override
  State<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends State<MainLayout> {
  final PageController _pageController = PageController();
  int _selectedIndex = 0;
  bool _isAnimatingPage = false;

  final List<Widget> _screens = const [
    HomeScreen(),
    MyGamesScreen(),
    ProfileScreen(),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _onItemTapped(int index) async {
    if (_selectedIndex == index) return;
    _isAnimatingPage = true;
    setState(() => _selectedIndex = index);
    await _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
    _isAnimatingPage = false;
  }

  void _onPageChanged(int index) {
    if (_isAnimatingPage) return;
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final String currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';

    return Scaffold(
      extendBody: true,
      body: Column(
        children: [
          const ConnectivityBanner(),
          Expanded(
            child: PageView(
              controller: _pageController,
              onPageChanged: _onPageChanged,
              physics: const BouncingScrollPhysics(),
              children: _screens,
            ),
          ),
        ],
      ),

      // Host Match FAB on Home Screen
      floatingActionButton: _selectedIndex == 0
          ? Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: AppTheme.accentGradient,
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.accent.withValues(alpha: 0.34),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: FloatingActionButton(
                tooltip: 'Host a Match',
                elevation: 0,
                backgroundColor: Colors.transparent,
                onPressed: () async {
                  final gender = await MatchService().getCurrentUserGender();
                  if (!context.mounted) return;
                  if (gender.isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: const Text(
                          'Please set your gender in Edit Profile before hosting a match.',
                        ),
                        backgroundColor: AppTheme.warning,
                        action: SnackBarAction(
                          label: 'Profile',
                          textColor: Colors.white,
                          onPressed: () => _onItemTapped(2),
                        ),
                      ),
                    );
                    return;
                  }
                  await Navigator.push(
                    context,
                    FancyRoute(page: const HostMatchScreen()),
                  );
                },
                child: const Icon(Icons.add_rounded, color: Colors.white, size: 28),
              ),
            )
          : null,

      // Floating Liquid Glass Bottom Navigation Bar
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(18, 0, 18, 14),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
            child: Container(
              height: 68,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isDark
                      ? [
                          Colors.white.withValues(alpha: 0.14),
                          Colors.white.withValues(alpha: 0.06),
                        ]
                      : [
                          Colors.white.withValues(alpha: 0.68),
                          Colors.white.withValues(alpha: 0.44),
                        ],
                ),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.20)
                      : Colors.white.withValues(alpha: 0.94),
                  width: 1.25,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.10),
                    blurRadius: 24,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _NavTabItem(
                    index: 0,
                    selectedIndex: _selectedIndex,
                    icon: Icons.home_outlined,
                    activeIcon: Icons.home_rounded,
                    label: 'Home',
                    onTap: () => _onItemTapped(0),
                  ),
                  _NavTabItem(
                    index: 1,
                    selectedIndex: _selectedIndex,
                    icon: Icons.calendar_today_outlined,
                    activeIcon: Icons.calendar_today_rounded,
                    label: 'My Games',
                    onTap: () => _onItemTapped(1),
                  ),
                  _AccountNavItem(
                    isSelected: _selectedIndex == 2,
                    currentUserId: currentUserId,
                    onTap: () => _onItemTapped(2),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavTabItem extends StatelessWidget {
  final int index;
  final int selectedIndex;
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final VoidCallback onTap;

  const _NavTabItem({
    required this.index,
    required this.selectedIndex,
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bool isSelected = index == selectedIndex;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color activeColor = isDark ? AppTheme.accent : AppTheme.primary;
    final Color inactiveColor = isDark ? Colors.white60 : const Color(0xFF64748B);

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? activeColor.withValues(alpha: isDark ? 0.18 : 0.12)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isSelected ? activeIcon : icon,
              color: isSelected ? activeColor : inactiveColor,
              size: 22,
            ),
            if (isSelected) ...[
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: activeColor,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AccountNavItem extends StatefulWidget {
  final bool isSelected;
  final String currentUserId;
  final VoidCallback onTap;

  const _AccountNavItem({
    required this.isSelected,
    required this.currentUserId,
    required this.onTap,
  });

  @override
  State<_AccountNavItem> createState() => _AccountNavItemState();
}

class _AccountNavItemState extends State<_AccountNavItem> {
  Stream<DocumentSnapshot>? _userStream;

  @override
  void initState() {
    super.initState();
    _initStream();
  }

  @override
  void didUpdateWidget(covariant _AccountNavItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentUserId != widget.currentUserId) {
      _initStream();
    }
  }

  void _initStream() {
    _userStream = widget.currentUserId.isEmpty
        ? null
        : FirebaseFirestore.instance
            .collection('users')
            .doc(widget.currentUserId)
            .snapshots();
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color activeColor = isDark ? AppTheme.accent : AppTheme.primary;
    final Color inactiveColor = isDark ? Colors.white60 : const Color(0xFF64748B);

    return Semantics(
      button: true,
      selected: widget.isSelected,
      label: 'Account',
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: widget.isSelected
                ? activeColor.withValues(alpha: isDark ? 0.18 : 0.12)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_userStream == null)
                Icon(
                  widget.isSelected
                      ? Icons.person_rounded
                      : Icons.person_outline_rounded,
                  color: widget.isSelected ? activeColor : inactiveColor,
                  size: 22,
                )
              else
                StreamBuilder<DocumentSnapshot>(
                  stream: _userStream,
                  builder: (context, snapshot) {
                    String photoUrl = '';
                    if (snapshot.hasData && snapshot.data!.exists) {
                      final data = snapshot.data!.data() as Map<String, dynamic>?;
                      photoUrl = (data?['photoUrl'] ?? '').toString();
                    }

                    if (UrlUtils.isValidHttpUrl(photoUrl) ||
                        UrlUtils.isDataImageUrl(photoUrl)) {
                      return UserAvatar(
                        photoUrl: photoUrl,
                        size: 24,
                        borderColor: widget.isSelected
                            ? activeColor
                            : inactiveColor.withValues(alpha: 0.45),
                        borderWidth: widget.isSelected ? 2 : 1.2,
                      );
                    }

                    return Icon(
                      widget.isSelected
                          ? Icons.person_rounded
                          : Icons.person_outline_rounded,
                      color: widget.isSelected ? activeColor : inactiveColor,
                      size: 22,
                    );
                  },
                ),
              if (widget.isSelected) ...[
                const SizedBox(width: 6),
                Text(
                  'Account',
                  style: TextStyle(
                    color: activeColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

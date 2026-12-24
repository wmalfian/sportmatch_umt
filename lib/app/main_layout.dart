// File: lib/app/main_layout.dart
import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sportmatch_umt/features/auth/services/auth_service.dart';
import 'package:sportmatch_umt/features/discovery/screens/home_screen.dart';
import 'package:sportmatch_umt/features/auth/screens/login_screen.dart';
import 'package:sportmatch_umt/app/app.dart';
import 'package:sportmatch_umt/features/matches/screens/my_games_screen.dart';
import 'package:sportmatch_umt/features/profile/screens/profile_screen.dart';
import 'package:sportmatch_umt/features/discovery/screens/qr_scanner_screen.dart';
import 'package:sportmatch_umt/features/matches/screens/host_match_sheet.dart';
import 'package:sportmatch_umt/core/services/push_notification_service.dart';
import 'package:sportmatch_umt/core/theme/app_theme.dart';
import 'package:sportmatch_umt/core/utils/url_utils.dart';
import 'package:sportmatch_umt/core/widgets/connectivity_banner.dart';
import 'package:sportmatch_umt/core/widgets/liquid_glass.dart';
import 'package:sportmatch_umt/core/widgets/liquid_glass_confirm_dialog.dart';
import 'package:sportmatch_umt/core/widgets/user_avatar.dart';

class MainLayout extends StatefulWidget {
  const MainLayout({super.key});

  @override
  State<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends State<MainLayout> with RouteAware {
  static const int _pageHome = 0;
  static const int _pageUpcoming = 1;
  static const int _pageHistory = 2;
  static const int _pageWaitlist = 3;
  static const int _pageHost = 4;
  static const int _pageScan = 5;
  static const int _pageAccount = 6;

  final PageController _pageController = PageController();
  final List<int> _tabHistory = [];
  int _selectedIndex = _pageHome;
  int _lastNavVisiblePage = _pageHome;
  int _animationToken = 0;
  bool _isAnimatingPage = false;
  bool _isConfirmingExit = false;

  late final String _uid = FirebaseAuth.instance.currentUser?.uid ?? '';
  late final Stream<DocumentSnapshot>? _userDocStream = _uid.isEmpty
      ? null
      : FirebaseFirestore.instance.collection('users').doc(_uid).snapshots();
  final ValueNotifier<AsyncSnapshot<QuerySnapshot>> _myMatchesState =
      ValueNotifier(const AsyncSnapshot.waiting());
  final ValueNotifier<AsyncSnapshot<QuerySnapshot>> _waitlistState =
      ValueNotifier(const AsyncSnapshot.waiting());
  StreamSubscription<QuerySnapshot>? _myMatchesSub;
  StreamSubscription<QuerySnapshot>? _waitlistSub;

  @override
  void initState() {
    super.initState();
    _subscribeMyGames();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        PushNotificationService.consumePendingMatch();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route != null) {
      SportMatchApp.routeObserver.subscribe(this, route);
    }
  }

  void _dismissKeyboard() {
    FocusManager.instance.primaryFocus?.unfocus();
    SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
  }

  @override
  void didPushNext() {
    _dismissKeyboard();
  }

  @override
  void didPopNext() {
    _dismissKeyboard();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _dismissKeyboard();
    });
  }

  void _subscribeMyGames() {
    _myMatchesSub?.cancel();
    _waitlistSub?.cancel();

    if (_uid.isEmpty) {
      _myMatchesState.value = const AsyncSnapshot.nothing();
      _waitlistState.value = const AsyncSnapshot.nothing();
      return;
    }

    _myMatchesState.value = const AsyncSnapshot.waiting();
    _waitlistState.value = const AsyncSnapshot.waiting();

    _myMatchesSub = FirebaseFirestore.instance
        .collection('matches')
        .where('joinedUserIds', arrayContains: _uid)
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
        .where('waitlistUserIds', arrayContains: _uid)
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
    SportMatchApp.routeObserver.unsubscribe(this);
    _myMatchesSub?.cancel();
    _waitlistSub?.cancel();
    _myMatchesState.dispose();
    _waitlistState.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _recordVisit(int fromIndex, int toIndex) {
    if (toIndex == _pageHome) {
      _tabHistory.clear();
      return;
    }
    if (_tabHistory.isEmpty || _tabHistory.last != fromIndex) {
      _tabHistory.add(fromIndex);
      if (_tabHistory.length > 12) {
        _tabHistory.removeAt(0);
      }
    }
  }

  Future<void> _goToPage(int index, {bool recordHistory = true}) async {
    if (_selectedIndex == index) return;
    _dismissKeyboard();
    final int previous = _selectedIndex;
    if (recordHistory) {
      _recordVisit(previous, index);
    }
    if (previous != _pageHost && previous != _pageScan) {
      _lastNavVisiblePage = previous;
    }
    final int token = ++_animationToken;
    _isAnimatingPage = true;
    setState(() => _selectedIndex = index);
    await _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
    if (_animationToken == token) {
      _isAnimatingPage = false;
    }
  }

  void _onPageChanged(int index) {
    if (_isAnimatingPage) return;
    _dismissKeyboard();
    final int previous = _selectedIndex;
    _recordVisit(previous, index);
    if (index != _pageHost && index != _pageScan) {
      _lastNavVisiblePage = index;
    }
    setState(() => _selectedIndex = index);
  }

  Future<void> _handleBackPress() async {
    _dismissKeyboard();
    if (_tabHistory.isNotEmpty) {
      final int prev = _tabHistory.removeLast();
      await _goToPage(prev, recordHistory: false);
      return;
    }
    if (_selectedIndex != _pageHome) {
      await _goToPage(_pageHome, recordHistory: false);
      return;
    }
    if (_isConfirmingExit) return;
    _isConfirmingExit = true;
    try {
      final bool exit = await showLiquidGlassConfirmModal(
        context,
        title: 'Exit SportMatch?',
        message: 'Are you sure you want to close the app?',
        confirmLabel: 'Exit',
        icon: Icons.exit_to_app_rounded,
        tone: ConfirmTone.warning,
      );
      if (exit) {
        await SystemNavigator.pop();
      }
    } finally {
      _isConfirmingExit = false;
    }
  }

  double _navVisibilityForPage(double p) {
    if (p <= _pageWaitlist) return 1.0;
    if (p < _pageHost) return (_pageHost - p).clamp(0.0, 1.0);
    if (p <= _pageScan) return 0.0;
    if (p < _pageAccount) return (p - _pageScan).clamp(0.0, 1.0);
    return 1.0;
  }

  void _onSelectMyGamesSection(MyGamesSection section) {
    switch (section) {
      case MyGamesSection.upcoming:
        _goToPage(_pageUpcoming);
        break;
      case MyGamesSection.history:
        _goToPage(_pageHistory);
        break;
      case MyGamesSection.waitlist:
        _goToPage(_pageWaitlist);
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final String currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';
    final bool isMyGamesActive =
        _selectedIndex >= _pageUpcoming && _selectedIndex <= _pageWaitlist;
    final bool isHostActive = _selectedIndex == _pageHost;

    final List<Widget> pages = [
      const HomeScreen(),
      MyGamesSectionPage(
        section: MyGamesSection.upcoming,
        myMatchesListenable: _myMatchesState,
        waitlistListenable: _waitlistState,
        onSelectSection: _onSelectMyGamesSection,
        onRetry: _subscribeMyGames,
        embedHeaderSpacer: true,
      ),
      MyGamesSectionPage(
        section: MyGamesSection.history,
        myMatchesListenable: _myMatchesState,
        waitlistListenable: _waitlistState,
        onSelectSection: _onSelectMyGamesSection,
        onRetry: _subscribeMyGames,
        embedHeaderSpacer: true,
      ),
      MyGamesSectionPage(
        section: MyGamesSection.waitlist,
        myMatchesListenable: _myMatchesState,
        waitlistListenable: _waitlistState,
        onSelectSection: _onSelectMyGamesSection,
        onRetry: _subscribeMyGames,
        embedHeaderSpacer: true,
      ),
      HostMatchScreen(
        isEmbedded: true,
        onMatchCreated: () {
          _tabHistory.removeWhere((p) => p == _pageHost);
          _goToPage(_pageUpcoming, recordHistory: false);
        },
        onClose: () => _goToPage(_lastNavVisiblePage),
      ),
      QrScannerScreen(
        isEmbedded: true,
        isActive: _selectedIndex == _pageScan,
        onClose: () => _goToPage(_lastNavVisiblePage),
      ),
      const ProfileScreen(),
    ];

    final scaffold = PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, Object? _) {
        if (!didPop) {
          _handleBackPress();
        }
      },
      child: Scaffold(
      extendBody: true,
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
                PageView(
                  controller: _pageController,
                  onPageChanged: _onPageChanged,
                  physics: const BouncingScrollPhysics(),
                  children: List.generate(
                    pages.length,
                    (i) => ExcludeFocus(
                      excluding: _selectedIndex != i,
                      child: pages[i],
                    ),
                  ),
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: AnimatedBuilder(
                    animation: _pageController,
                    builder: (context, _) {
                      final double p = (_pageController.hasClients &&
                              _pageController.position.haveDimensions)
                          ? (_pageController.page ?? _selectedIndex.toDouble())
                          : _selectedIndex.toDouble();

                      if (p <= 0.0 || p >= 4.0) {
                        return const SizedBox.shrink();
                      }

                      final double screenWidth =
                          MediaQuery.sizeOf(context).width;
                      double dx = 0.0;
                      if (p < 1.0) {
                        dx = (1.0 - p) * screenWidth;
                      } else if (p > 3.0) {
                        dx = (3.0 - p) * screenWidth;
                      }

                      final double activeProgress = (p - 1.0).clamp(0.0, 2.0);
                      return IgnorePointer(
                        ignoring: p < 0.9 || p > 3.1,
                        child: Transform.translate(
                          offset: Offset(dx, 0),
                          child: MyGamesHeader(
                            activeProgress: activeProgress,
                            onSelectSection: _onSelectMyGamesSection,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                // Symmetrical Notched Liquid Glass Bottom Navigation Bar:
                // [Home] [My Games]  (+ Host Match)  [Scan] [Account]
                // Rendered as an overlay (not Scaffold.bottomNavigationBar) so
                // inner screens like Host Match keep true device bottom insets.
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: AnimatedBuilder(
                    animation: _pageController,
                    builder: (context, child) {
                      final double p = (_pageController.hasClients &&
                              _pageController.position.haveDimensions)
                          ? (_pageController.page ?? _selectedIndex.toDouble())
                          : _selectedIndex.toDouble();
                      final double visibility = _navVisibilityForPage(p);
                      if (visibility <= 0.0) {
                        return const SizedBox.shrink();
                      }

                      return IgnorePointer(
                        ignoring: visibility < 0.5,
                        child: Opacity(
                          opacity: visibility,
                          child: Transform.translate(
                            offset: Offset(0, (1.0 - visibility) * 130),
                            child: child,
                          ),
                        ),
                      );
                    },
                    child: SafeArea(
                      top: false,
                      minimum: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                      child: SizedBox(
                        height: 98,
                        child: Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.bottomCenter,
                          children: [
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              height: 68,
                              child: _NotchedLiquidGlassBar(
                                isDark: isDark,
                                notchRadius: 35,
                                notchCenterY: -3,
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 8),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: _NavTabItem(
                                          isSelected:
                                              _selectedIndex == _pageHome,
                                          icon: Icons.home_outlined,
                                          activeIcon: Icons.home_rounded,
                                          label: 'Home',
                                          onTap: () => _goToPage(_pageHome),
                                        ),
                                      ),
                                      Expanded(
                                        child: _NavTabItem(
                                          isSelected: isMyGamesActive,
                                          icon: Icons.calendar_today_outlined,
                                          activeIcon:
                                              Icons.calendar_today_rounded,
                                          label: 'My Games',
                                          onTap: () => _goToPage(
                                            isMyGamesActive
                                                ? _selectedIndex
                                                : _pageUpcoming,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 72),
                                      Expanded(
                                        child: _NavTabItem(
                                          isSelected:
                                              _selectedIndex == _pageScan,
                                          icon: Icons.qr_code_scanner_rounded,
                                          activeIcon:
                                              Icons.qr_code_scanner_rounded,
                                          label: 'Scan',
                                          onTap: () => _goToPage(_pageScan),
                                        ),
                                      ),
                                      Expanded(
                                        child: _AccountNavItem(
                                          isSelected:
                                              _selectedIndex == _pageAccount,
                                          currentUserId: currentUserId,
                                          onTap: () => _goToPage(_pageAccount),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              top: 0,
                              child: Semantics(
                                button: true,
                                selected: isHostActive,
                                label: 'Host Match',
                                child: Material(
                                  color: Colors.transparent,
                                  shape: const CircleBorder(),
                                  child: InkWell(
                                    onTap: () => _goToPage(_pageHost),
                                    customBorder: const CircleBorder(),
                                    child: AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 200),
                                      width: 54,
                                      height: 54,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient: AppTheme.accentGradient,
                                        border: Border.all(
                                          color: isHostActive
                                              ? Colors.white
                                              : Colors.white.withValues(
                                                  alpha: isDark ? 0.30 : 0.90,
                                                ),
                                          width: isHostActive ? 2.4 : 1.5,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: AppTheme.accent.withValues(
                                              alpha: isHostActive ? 0.56 : 0.38,
                                            ),
                                            blurRadius: isHostActive ? 22 : 16,
                                            offset: const Offset(0, 6),
                                          ),
                                        ],
                                      ),
                                      child: const Icon(
                                        Icons.add_rounded,
                                        color: Colors.white,
                                        size: 30,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: ConnectivityBanner(),
          ),
        ],
      ),
      ),
    );

    if (_userDocStream == null) return scaffold;

    return StreamBuilder<DocumentSnapshot>(
      stream: _userDocStream,
      builder: (context, snap) {
        final data = snap.data?.data() as Map<String, dynamic>?;
        if (data?['isBanned'] == true) {
          final reason = (data?['banReason'] ??
                  'Your account has been suspended for violating community guidelines.')
              .toString();
          return Scaffold(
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
                          Icons.block_rounded,
                          size: 56,
                          color: AppTheme.danger,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Account Suspended',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.textPrimary(context),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          reason,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: AppTheme.textSecondary(context),
                          ),
                        ),
                        const SizedBox(height: 20),
                        LiquidGlassButton(
                          label: 'Sign Out',
                          colors: const [AppTheme.danger, Color(0xFFB91C1C)],
                          onPressed: () async {
                            await AuthService().signOut();
                            if (context.mounted) {
                              Navigator.of(context).pushAndRemoveUntil(
                                MaterialPageRoute(
                                  builder: (_) => const LoginScreen(),
                                ),
                                (_) => false,
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        }
        return scaffold;
      },
    );
  }
}

class _NotchedLiquidGlassBar extends StatelessWidget {
  final bool isDark;
  final double notchRadius;
  final double notchCenterY;
  final Widget child;

  const _NotchedLiquidGlassBar({
    required this.isDark,
    required this.notchRadius,
    required this.notchCenterY,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final clipper = _NotchedPillClipper(
      borderRadius: 28,
      notchRadius: notchRadius,
      notchCenterY: notchCenterY,
    );

    return CustomPaint(
      painter: _NotchedPillShadowAndBorderPainter(
        clipper: clipper,
        isDark: isDark,
      ),
      child: ClipPath(
        clipper: clipper,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? [
                        Colors.white.withValues(alpha: 0.14),
                        Colors.white.withValues(alpha: 0.06),
                      ]
                    : [
                        Colors.white.withValues(alpha: 0.72),
                        Colors.white.withValues(alpha: 0.48),
                      ],
              ),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _NotchedPillClipper extends CustomClipper<Path> {
  final double borderRadius;
  final double notchRadius;
  final double notchCenterY;

  const _NotchedPillClipper({
    required this.borderRadius,
    required this.notchRadius,
    required this.notchCenterY,
  });

  @override
  Path getClip(Size size) {
    final host = Offset.zero & size;
    final guest = Rect.fromCircle(
      center: Offset(size.width / 2, notchCenterY),
      radius: notchRadius,
    );
    final notchedPath =
        const CircularNotchedRectangle().getOuterPath(host, guest);
    final roundedPill = Path()
      ..addRRect(
        RRect.fromRectAndRadius(host, Radius.circular(borderRadius)),
      );
    return Path.combine(PathOperation.intersect, notchedPath, roundedPill);
  }

  @override
  bool shouldReclip(covariant _NotchedPillClipper oldClipper) {
    return oldClipper.borderRadius != borderRadius ||
        oldClipper.notchRadius != notchRadius ||
        oldClipper.notchCenterY != notchCenterY;
  }
}

class _NotchedPillShadowAndBorderPainter extends CustomPainter {
  final _NotchedPillClipper clipper;
  final bool isDark;

  const _NotchedPillShadowAndBorderPainter({
    required this.clipper,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final path = clipper.getClip(size);

    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: isDark ? 0.40 : 0.11)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18);
    canvas.save();
    canvas.translate(0, 8);
    canvas.drawPath(path, shadowPaint);
    canvas.restore();

    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25
      ..color = isDark
          ? Colors.white.withValues(alpha: 0.22)
          : Colors.white.withValues(alpha: 0.94);
    canvas.drawPath(path, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _NotchedPillShadowAndBorderPainter oldDelegate) {
    return oldDelegate.isDark != isDark || oldDelegate.clipper != clipper;
  }
}

class _NavTabItem extends StatelessWidget {
  final bool isSelected;
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final VoidCallback onTap;

  const _NavTabItem({
    required this.isSelected,
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color activeColor = isDark ? AppTheme.accent : AppTheme.primary;
    final Color inactiveColor = isDark ? Colors.white60 : const Color(0xFF64748B);

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Center(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected
                ? activeColor.withValues(alpha: isDark ? 0.18 : 0.12)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isSelected ? activeIcon : icon,
                color: isSelected ? activeColor : inactiveColor,
                size: 21,
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isSelected ? activeColor : inactiveColor,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  fontSize: 10.5,
                ),
              ),
            ],
          ),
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
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            decoration: BoxDecoration(
              color: widget.isSelected
                  ? activeColor.withValues(alpha: isDark ? 0.18 : 0.12)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_userStream == null)
                  Icon(
                    widget.isSelected
                        ? Icons.person_rounded
                        : Icons.person_outline_rounded,
                    color: widget.isSelected ? activeColor : inactiveColor,
                    size: 21,
                  )
                else
                  StreamBuilder<DocumentSnapshot>(
                    stream: _userStream,
                    builder: (context, snapshot) {
                      String photoUrl = '';
                      if (snapshot.hasData && snapshot.data!.exists) {
                        final data =
                            snapshot.data!.data() as Map<String, dynamic>?;
                        photoUrl = (data?['photoUrl'] ?? '').toString();
                      }

                      if (UrlUtils.isValidHttpUrl(photoUrl) ||
                          UrlUtils.isDataImageUrl(photoUrl)) {
                        return UserAvatar(
                          photoUrl: photoUrl,
                          size: 22,
                          borderColor: widget.isSelected
                              ? activeColor
                              : inactiveColor.withValues(alpha: 0.45),
                          borderWidth: widget.isSelected ? 1.8 : 1.0,
                        );
                      }

                      return Icon(
                        widget.isSelected
                            ? Icons.person_rounded
                            : Icons.person_outline_rounded,
                        color: widget.isSelected ? activeColor : inactiveColor,
                        size: 21,
                      );
                    },
                  ),
                const SizedBox(height: 2),
                Text(
                  'Account',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: widget.isSelected ? activeColor : inactiveColor,
                    fontWeight:
                        widget.isSelected ? FontWeight.w700 : FontWeight.w600,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

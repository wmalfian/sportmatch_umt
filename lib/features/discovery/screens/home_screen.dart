// File: lib/features/discovery/screens/home_screen.dart
import 'dart:async';
import 'dart:ui';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:sportmatch_umt/features/profile/screens/edit_profile_screen.dart';
import 'package:sportmatch_umt/core/models/match_model.dart';
import 'package:sportmatch_umt/features/matches/widgets/match_card.dart';
import 'package:sportmatch_umt/features/notifications/screens/notification_screen.dart';
import 'package:sportmatch_umt/core/routing/fancy_route.dart';
import 'package:sportmatch_umt/core/services/app_preferences.dart';
import 'package:sportmatch_umt/features/matches/widgets/skeleton_match_card.dart';
import 'package:sportmatch_umt/core/theme/app_theme.dart';
import 'package:sportmatch_umt/core/config/app_config.dart';
import 'package:sportmatch_umt/core/utils/distance_utils.dart';
import 'package:sportmatch_umt/core/utils/match_date_utils.dart';
import 'package:sportmatch_umt/core/utils/sport_assets.dart';
import 'package:sportmatch_umt/core/widgets/liquid_glass.dart';
import 'package:sportmatch_umt/core/widgets/stream_error_state.dart';

enum MatchSort {
  newest,
  oldest,
  soonest,
  latest,
  mostSlots,
  leastSlots,
  nearest,
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with AutomaticKeepAliveClientMixin {
  String selectedCategory = 'All';
  String selectedDate = 'Anytime';
  bool hideFullGames = false;
  bool freeOnly = false;
  bool eligibleOnly = false;
  double? _maxRadiusKm;
  List<String> _favoriteSports = const [];
  List<String> _blockedUserIds = const [];
  String? _userGender;
  Map<String, dynamic> _userProfileData = const {};
  bool _showMapView = false;
  MatchModel? _selectedMapMatch;
  LatLng? _userLatLng;
  GoogleMapController? _mapController;
  MatchSort _currentSort = MatchSort.newest;
  bool _prefsApplied = false;
  StreamSubscription<DocumentSnapshot>? _userProfileSub;

  final TextEditingController _searchController = TextEditingController();
  final ValueNotifier<String> _searchQueryNotifier = ValueNotifier<String>('');
  Timer? _searchDebounce;

  String get _currentUserId => FirebaseAuth.instance.currentUser?.uid ?? '';
  late Stream<QuerySnapshot> _matchesStream = _createMatchesStream();
  late final Stream<QuerySnapshot> _notificationsStream = _currentUserId.isEmpty
      ? const Stream<QuerySnapshot>.empty()
      : FirebaseFirestore.instance
          .collection('notifications')
          .where('recipientId', isEqualTo: _currentUserId)
          .where('isRead', isEqualTo: false)
          .limit(50)
          .snapshots();

  Stream<QuerySnapshot> _createMatchesStream() {
    return FirebaseFirestore.instance
        .collection('matches')
        .orderBy('createdAt', descending: true)
        .limit(100)
        .snapshots();
  }

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadUserLocationSilently();
    _loadUserPreferences();
  }

  Future<void> _loadUserPreferences() async {
    if (!_prefsApplied) {
      _prefsApplied = true;
      final defaultRadius = await AppPreferences.getDefaultRadiusKm();
      final defaultEligible = await AppPreferences.getDefaultEligibleOnly();
      final defaultSortName = await AppPreferences.getDefaultMatchSort();
      final MatchSort initialSort = switch (defaultSortName) {
        'soonest' => MatchSort.soonest,
        'nearest' => MatchSort.nearest,
        _ => MatchSort.newest,
      };
      if (mounted) {
        setState(() {
          _maxRadiusKm = defaultRadius;
          eligibleOnly = defaultEligible;
          _currentSort = initialSort;
        });
      }
    }

    if (_currentUserId.isEmpty) return;
    _userProfileSub?.cancel();
    _userProfileSub = FirebaseFirestore.instance
        .collection('users')
        .doc(_currentUserId)
        .snapshots()
        .listen((doc) {
      if (!doc.exists || !mounted) return;
      final data = doc.data() ?? const <String, dynamic>{};
      final rawFavs = data['favoriteSports'];
      final rawBlocked = data['blockedUserIds'];
      setState(() {
        _userProfileData = data;
        _userGender = (data['gender'] ?? '').toString().trim();
        _favoriteSports = rawFavs is List
            ? rawFavs.map((e) => e.toString()).toList()
            : const [];
        _blockedUserIds = rawBlocked is List
            ? rawBlocked.map((e) => e.toString()).toList()
            : const [];
      });
    }, onError: (_) {});
  }

  Future<void> _loadUserLocationSilently() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return;

      final permission = await Geolocator.checkPermission();
      if (permission != LocationPermission.whileInUse &&
          permission != LocationPermission.always) {
        return;
      }

      final pos = await Geolocator.getLastKnownPosition() ??
          await Geolocator.getCurrentPosition();
      if (mounted) {
        setState(() {
          _userLatLng = LatLng(pos.latitude, pos.longitude);
        });
      }
    } catch (_) {}
  }

  Future<void> _requestUserLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Please turn on device location services.'),
            ),
          );
        }
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Location permission is required to show nearby distances.',
              ),
            ),
          );
        }
        return;
      }

      final pos = await Geolocator.getCurrentPosition();
      if (mounted) {
        final target = LatLng(pos.latitude, pos.longitude);
        setState(() {
          _userLatLng = target;
        });
        _mapController?.animateCamera(
          CameraUpdate.newLatLngZoom(target, 15),
        );
      }
    } catch (e) {
      debugPrint('Error getting location: $e');
    }
  }

  double? _distanceMetersFor(MatchModel match) {
    if (match.environment == 'Online' ||
        _userLatLng == null ||
        match.latitude == null ||
        match.longitude == null) {
      return null;
    }
    return DistanceUtils.haversineMeters(
      lat1: _userLatLng!.latitude,
      lng1: _userLatLng!.longitude,
      lat2: match.latitude!,
      lng2: match.longitude!,
    );
  }

  String? _distanceLabelFor(MatchModel match) {
    final meters = _distanceMetersFor(match);
    if (meters == null) return null;
    return DistanceUtils.formatDistance(meters);
  }

  @override
  void dispose() {
    _userProfileSub?.cancel();
    _searchDebounce?.cancel();
    _searchQueryNotifier.dispose();
    _searchController.dispose();
    _mapController?.dispose();
    _mapController = null;
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 200), () {
      if (mounted) {
        _searchQueryNotifier.value = value;
      }
    });
  }

  Future<void> _handleRefresh() async {
    await _loadUserLocationSilently();
    await _loadUserPreferences();
    if (mounted) {
      setState(() {
        _matchesStream = _createMatchesStream();
      });
    }
  }

  void _showSortBottomSheet() {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color sheetTextColor = isDark ? Colors.white : const Color(0xFF0F172A);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: isDark
                    ? AppTheme.darkSurface.withValues(alpha: 0.94)
                    : Colors.white.withValues(alpha: 0.94),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border(
                  top: BorderSide(
                    color: Colors.white.withValues(alpha: isDark ? 0.2 : 0.9),
                  ),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Sort Matches By',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: sheetTextColor,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: Icon(Icons.close_rounded, color: sheetTextColor),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _buildSortOption(
                    'Newest Posted',
                    MatchSort.newest,
                    Icons.new_releases_outlined,
                    sheetTextColor,
                  ),
                  _buildSortOption(
                    'Oldest Posted',
                    MatchSort.oldest,
                    Icons.history_rounded,
                    sheetTextColor,
                  ),
                  Divider(color: Colors.grey.withValues(alpha: 0.25)),
                  _buildSortOption(
                    'Soonest Match',
                    MatchSort.soonest,
                    Icons.access_time_rounded,
                    sheetTextColor,
                  ),
                  _buildSortOption(
                    'Latest Match',
                    MatchSort.latest,
                    Icons.calendar_month_rounded,
                    sheetTextColor,
                  ),
                  Divider(color: Colors.grey.withValues(alpha: 0.25)),
                  _buildSortOption(
                    'Most Open Slots',
                    MatchSort.mostSlots,
                    Icons.people_outline_rounded,
                    sheetTextColor,
                  ),
                  _buildSortOption(
                    'Nearly Full',
                    MatchSort.leastSlots,
                    Icons.group_add_rounded,
                    sheetTextColor,
                  ),
                  Divider(color: Colors.grey.withValues(alpha: 0.25)),
                  _buildSortOption(
                    'Nearest First',
                    MatchSort.nearest,
                    Icons.near_me_rounded,
                    sheetTextColor,
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _cycleRadiusFilter() async {
    if (_userLatLng == null) {
      await _requestUserLocation();
      if (_userLatLng == null) return;
    }
    setState(() {
      if (_maxRadiusKm == null) {
        _maxRadiusKm = 5;
      } else if (_maxRadiusKm == 5) {
        _maxRadiusKm = 10;
      } else if (_maxRadiusKm == 10) {
        _maxRadiusKm = 25;
      } else {
        _maxRadiusKm = null;
      }
    });
  }

  Widget _buildSortOption(
    String label,
    MatchSort sortValue,
    IconData icon,
    Color baseColor,
  ) {
    final bool isSelected = _currentSort == sortValue;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color activeColor = isDark ? AppTheme.accent : AppTheme.accentDeep;
    return InkWell(
      onTap: () {
        setState(() => _currentSort = sortValue);
        Navigator.pop(context);
      },
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
        child: Row(
          children: [
            Icon(
              icon,
              color: isSelected
                  ? activeColor
                  : baseColor.withValues(alpha: 0.65),
            ),
            const SizedBox(width: 14),
            Text(
              label,
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: isSelected ? activeColor : baseColor,
              ),
            ),
            const Spacer(),
            if (isSelected)
              const Icon(Icons.check_circle_rounded, color: AppTheme.accent),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);

    return Scaffold(
      body: LiquidGlassBackground(
        child: RefreshIndicator(
          onRefresh: _handleRefresh,
          color: AppTheme.accent,
          backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
          edgeOffset: 120.0,
          child: CustomScrollView(
            slivers: [
              // Frosted Liquid Glass App Bar
              SliverAppBar(
                pinned: true,
                floating: false,
                snap: false,
                elevation: 0,
                automaticallyImplyLeading: false,
                backgroundColor: Colors.transparent,
                flexibleSpace: ClipRRect(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                    child: Container(
                      decoration: BoxDecoration(
                        color: isDark
                            ? const Color(0xFF070B14).withValues(alpha: 0.65)
                            : Colors.white.withValues(alpha: 0.55),
                        border: Border(
                          bottom: BorderSide(
                            color: Colors.white
                                .withValues(alpha: isDark ? 0.10 : 0.75),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                title: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        gradient: AppTheme.accentGradient,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.sports_handball_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'SportMatch',
                      style: TextStyle(
                        color: textColor,
                        fontWeight: FontWeight.w800,
                        fontSize: 20,
                        letterSpacing: -0.4,
                      ),
                    ),
                  ],
                ),
                actions: [
                  IconButton(
                    tooltip: _showMapView ? 'List View' : 'Map View',
                    icon: Icon(
                      _showMapView
                          ? Icons.view_list_rounded
                          : Icons.map_outlined,
                      color: textColor,
                      size: 25,
                    ),
                    onPressed: () {
                      setState(() {
                        if (_showMapView) {
                          _mapController?.dispose();
                          _mapController = null;
                        }
                        _showMapView = !_showMapView;
                        _selectedMapMatch = null;
                      });
                    },
                  ),
                  StreamBuilder<QuerySnapshot>(
                    stream: _notificationsStream,
                    builder: (context, snapshot) {
                      final int unreadCount =
                          snapshot.hasData ? snapshot.data!.docs.length : 0;

                      return Stack(
                        alignment: Alignment.center,
                        children: [
                          IconButton(
                            icon: Icon(
                              Icons.notifications_outlined,
                              color: textColor,
                              size: 26,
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
                              right: 10,
                              top: 10,
                              child: Container(
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  color: AppTheme.danger,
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
                                    fontSize: 9.5,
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
                  const SizedBox(width: 8),
                ],
              ),

              if (_userGender != null && _userGender!.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: LiquidGlassCard(
                      borderRadius: 20,
                      padding: const EdgeInsets.all(14),
                      tintColor: AppTheme.warning,
                      onTap: () async {
                        await Navigator.push(
                          context,
                          FancyRoute(
                            page: EditProfileScreen(
                              currentName:
                                  (_userProfileData['name'] ?? '').toString(),
                              currentPhone:
                                  (_userProfileData['phone'] ?? '').toString(),
                              currentBio:
                                  (_userProfileData['bio'] ?? '').toString(),
                              currentPhotoUrl:
                                  (_userProfileData['photoUrl'] ?? '')
                                      .toString(),
                              currentEmail:
                                  (_userProfileData['email'] ?? '').toString(),
                              currentGender: _userGender ?? '',
                              currentSkillLevel:
                                  (_userProfileData['skillLevel'] ?? '')
                                      .toString(),
                              currentHomeCity:
                                  (_userProfileData['homeCity'] ?? '')
                                      .toString(),
                              currentFavoriteSports: _favoriteSports,
                            ),
                          ),
                        );
                        await _loadUserPreferences();
                      },
                      child: const Row(
                        children: [
                          Icon(
                            Icons.wc_rounded,
                            color: AppTheme.warning,
                          ),
                          SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              'Complete your profile: Set your gender to host or join matches.',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Icon(Icons.chevron_right_rounded),
                        ],
                      ),
                    ),
                  ),
                ),

              // Search & Filters Glass Dock
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                  child: LiquidGlassCard(
                    borderRadius: 26,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextField(
                          controller: _searchController,
                          style: TextStyle(color: textColor),
                          onChanged: _onSearchChanged,
                          onTapOutside: (_) =>
                              FocusManager.instance.primaryFocus?.unfocus(),
                          decoration: InputDecoration(
                            hintText: 'Search games, venues, or sports...',
                            prefixIcon: Icon(
                              Icons.search_rounded,
                              color: isDark
                                  ? AppTheme.primaryDarkMode
                                  : AppTheme.primary,
                            ),
                            contentPadding:
                                const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                        const SizedBox(height: 12),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _buildDateChip('Anytime'),
                              const SizedBox(width: 6),
                              _buildDateChip('Today'),
                              const SizedBox(width: 6),
                              _buildDateChip('Tomorrow'),
                              const SizedBox(width: 6),
                              GestureDetector(
                                onTap: () => setState(
                                  () => hideFullGames = !hideFullGames,
                                ),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: hideFullGames
                                        ? AppTheme.accent.withValues(alpha: 0.16)
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: hideFullGames
                                          ? AppTheme.accent
                                          : Colors.grey.withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        hideFullGames
                                            ? Icons.check_circle_rounded
                                            : Icons.circle_outlined,
                                        size: 15,
                                        color: hideFullGames
                                            ? (isDark
                                                ? AppTheme.accent
                                                : AppTheme.accentDeep)
                                            : (isDark
                                                ? Colors.white60
                                                : AppTheme.lightSubtext),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Open',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: hideFullGames
                                              ? (isDark
                                                  ? AppTheme.accent
                                                  : AppTheme.accentDeep)
                                              : textColor.withValues(
                                                  alpha: 0.78,
                                                ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              GestureDetector(
                                onTap: () => setState(
                                  () => freeOnly = !freeOnly,
                                ),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: freeOnly
                                        ? AppTheme.accent.withValues(alpha: 0.16)
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: freeOnly
                                          ? AppTheme.accent
                                          : Colors.grey.withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        freeOnly
                                            ? Icons.check_circle_rounded
                                            : Icons.payments_outlined,
                                        size: 15,
                                        color: freeOnly
                                            ? (isDark
                                                ? AppTheme.accent
                                                : AppTheme.accentDeep)
                                            : (isDark
                                                ? Colors.white60
                                                : AppTheme.lightSubtext),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Free',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: freeOnly
                                              ? (isDark
                                                  ? AppTheme.accent
                                                  : AppTheme.accentDeep)
                                              : textColor.withValues(
                                                  alpha: 0.78,
                                                ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              GestureDetector(
                                onTap: () => setState(
                                  () => eligibleOnly = !eligibleOnly,
                                ),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: eligibleOnly
                                        ? AppTheme.accent.withValues(alpha: 0.16)
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: eligibleOnly
                                          ? AppTheme.accent
                                          : Colors.grey.withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        eligibleOnly
                                            ? Icons.check_circle_rounded
                                            : Icons.wc_rounded,
                                        size: 15,
                                        color: eligibleOnly
                                            ? (isDark
                                                ? AppTheme.accent
                                                : AppTheme.accentDeep)
                                            : (isDark
                                                ? Colors.white60
                                                : AppTheme.lightSubtext),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Eligible',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: eligibleOnly
                                              ? (isDark
                                                  ? AppTheme.accent
                                                  : AppTheme.accentDeep)
                                              : textColor.withValues(
                                                  alpha: 0.78,
                                                ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              GestureDetector(
                                onTap: _cycleRadiusFilter,
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: _maxRadiusKm != null
                                        ? AppTheme.primary.withValues(alpha: 0.14)
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: _maxRadiusKm != null
                                          ? AppTheme.primary
                                          : Colors.grey.withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.radar_rounded,
                                        size: 15,
                                        color: _maxRadiusKm != null
                                            ? (isDark
                                                ? AppTheme.primaryDarkMode
                                                : AppTheme.primary)
                                            : Colors.grey,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        _maxRadiusKm == null
                                            ? 'Radius'
                                            : '≤ ${_maxRadiusKm!.toInt()} km',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: _maxRadiusKm != null
                                              ? (isDark
                                                  ? AppTheme.primaryDarkMode
                                                  : AppTheme.primary)
                                              : textColor.withValues(alpha: 0.7),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              InkWell(
                                onTap: _showSortBottomSheet,
                                borderRadius: BorderRadius.circular(14),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? Colors.white.withValues(alpha: 0.08)
                                        : Colors.white.withValues(alpha: 0.7),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: Colors.grey.withValues(alpha: 0.3),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.tune_rounded,
                                        size: 15,
                                        color: textColor,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        'Sort',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: textColor,
                                          fontSize: 11.5,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              _buildSportChip('All', Icons.grid_view_rounded),
                              _buildSportChip(
                                'For You',
                                Icons.favorite_rounded,
                              ),
                              ...SportAssets.sports.map(
                                (sport) => _buildSportChip(
                                  sport,
                                  _iconForSport(sport),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Matches Feed
              StreamBuilder<QuerySnapshot>(
                stream: _matchesStream,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.only(top: 40, bottom: 110),
                        child: StreamErrorState(
                          message:
                              'Could not load matches. Check your connection.',
                          onRetry: _handleRefresh,
                        ),
                      ),
                    );
                  }
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 110),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) => const SkeletonMatchCard(),
                          childCount: 5,
                        ),
                      ),
                    );
                  }

                  final Widget emptyContent = SliverToBoxAdapter(
                    child: SizedBox(
                      height: 320,
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.sports_soccer_outlined,
                              size: 72,
                              color: Colors.grey.withValues(alpha: 0.45),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'No matches found',
                              style: TextStyle(
                                color: textColor.withValues(alpha: 0.7),
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Tap + to host the first game!',
                              style: TextStyle(
                                color: textColor.withValues(alpha: 0.5),
                                fontSize: 14,
                              ),
                            ),
                            if (selectedCategory != 'All' ||
                                selectedDate != 'Anytime' ||
                                hideFullGames ||
                                freeOnly ||
                                eligibleOnly ||
                                _maxRadiusKm != null ||
                                _searchQueryNotifier.value.isNotEmpty) ...[
                              const SizedBox(height: 14),
                              TextButton.icon(
                                onPressed: () {
                                  _searchController.clear();
                                  _searchQueryNotifier.value = '';
                                  setState(() {
                                    selectedCategory = 'All';
                                    selectedDate = 'Anytime';
                                    hideFullGames = false;
                                    freeOnly = false;
                                    eligibleOnly = false;
                                    _maxRadiusKm = null;
                                  });
                                },
                                icon: const Icon(Icons.filter_alt_off_rounded),
                                label: const Text('Clear Filters'),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );

                  if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                    return emptyContent;
                  }

                  final List<MatchModel> allMatches = [];
                  for (final doc in snapshot.data!.docs) {
                    try {
                      allMatches.add(MatchModel.fromFirestore(doc));
                    } catch (e) {
                      debugPrint('Skipping malformed match ${doc.id}: $e');
                    }
                  }

                  return ValueListenableBuilder<String>(
                    valueListenable: _searchQueryNotifier,
                    builder: (context, searchQuery, _) {
                      final lowerQuery = searchQuery.toLowerCase();
                      final displayedMatches = allMatches.where((match) {
                        if (match.isPrivate) return false;
                        if (_blockedUserIds.contains(match.hostId)) {
                          return false;
                        }

                        final bool matchesCategory;
                        if (selectedCategory == 'All') {
                          matchesCategory = true;
                        } else if (selectedCategory == 'For You') {
                          matchesCategory = _favoriteSports.isEmpty ||
                              _favoriteSports.contains(match.sport);
                        } else {
                          matchesCategory = match.sport == selectedCategory;
                        }

                        final bool matchesSearch = lowerQuery.isEmpty ||
                            match.title.toLowerCase().contains(lowerQuery) ||
                            match.sport.toLowerCase().contains(lowerQuery) ||
                            match.venue.toLowerCase().contains(lowerQuery);

                        final bool matchesFull = !hideFullGames ||
                            (match.currentPlayers < match.totalSlots);

                        final bool matchesFree =
                            !freeOnly || match.feePerPlayer <= 0;

                        bool matchesEligible = true;
                        if (eligibleOnly) {
                          if (_userGender == null || _userGender!.isEmpty) {
                            matchesEligible = match.allowedGender == 'Any' ||
                                match.allowedGender == 'All';
                          } else if (match.allowedGender == 'Male Only') {
                            matchesEligible = _userGender == 'Male';
                          } else if (match.allowedGender == 'Female Only') {
                            matchesEligible = _userGender == 'Female';
                          }
                        }

                        bool matchesRadius = true;
                        if (_maxRadiusKm != null) {
                          final distM = _distanceMetersFor(match);
                          matchesRadius =
                              distM != null && distM <= (_maxRadiusKm! * 1000);
                        }

                        bool matchesDate = true;
                        if (match.isEnded) {
                          return false;
                        }
                        final DateTime? matchDate = match.effectiveDateTime;
                        if (matchDate == null) {
                          matchesDate = selectedDate == 'Anytime';
                        } else {
                          final now = DateTime.now();
                          if (selectedDate == 'Today') {
                            matchesDate =
                                MatchDateUtils.isSameDay(matchDate, now);
                          } else if (selectedDate == 'Tomorrow') {
                            matchesDate = MatchDateUtils.isSameDay(
                              matchDate,
                              now.add(const Duration(days: 1)),
                            );
                          }
                        }

                        return matchesCategory &&
                            matchesSearch &&
                            matchesFull &&
                            matchesFree &&
                            matchesEligible &&
                            matchesRadius &&
                            matchesDate;
                      }).toList();

                      displayedMatches.sort((a, b) {
                        switch (_currentSort) {
                          case MatchSort.newest:
                            final createdA = a.createdAt ?? DateTime(1970);
                            final createdB = b.createdAt ?? DateTime(1970);
                            return createdB.compareTo(createdA);
                          case MatchSort.oldest:
                            final createdA = a.createdAt ?? DateTime(2099);
                            final createdB = b.createdAt ?? DateTime(2099);
                            return createdA.compareTo(createdB);
                          case MatchSort.soonest:
                            final dateA =
                                a.effectiveDateTime ?? DateTime(2099);
                            final dateB =
                                b.effectiveDateTime ?? DateTime(2099);
                            return dateA.compareTo(dateB);
                          case MatchSort.latest:
                            final dateA =
                                a.effectiveDateTime ?? DateTime(1970);
                            final dateB =
                                b.effectiveDateTime ?? DateTime(1970);
                            return dateB.compareTo(dateA);
                          case MatchSort.mostSlots:
                            final slotsA = a.totalSlots - a.currentPlayers;
                            final slotsB = b.totalSlots - b.currentPlayers;
                            return slotsB.compareTo(slotsA);
                          case MatchSort.leastSlots:
                            final slotsA = a.totalSlots - a.currentPlayers;
                            final slotsB = b.totalSlots - b.currentPlayers;
                            return slotsA.compareTo(slotsB);
                          case MatchSort.nearest:
                            final distA =
                                _distanceMetersFor(a) ?? double.infinity;
                            final distB =
                                _distanceMetersFor(b) ?? double.infinity;
                            return distA.compareTo(distB);
                        }
                      });

                      if (displayedMatches.isEmpty) {
                        return emptyContent;
                      }

                      if (_showMapView) {
                        return SliverToBoxAdapter(
                          child: _buildMapView(displayedMatches),
                        );
                      }

                      return SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 10, 16, 110),
                        sliver: SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              final match = displayedMatches[index];
                              return MatchCard(
                                match: match,
                                heroScope: 'home_list',
                                distanceLabel: _distanceLabelFor(match),
                              );
                            },
                            childCount: displayedMatches.length,
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMapView(List<MatchModel> matches) {
    final mappableMatches = matches
        .where((m) => m.latitude != null && m.longitude != null)
        .toList();

    final LatLng initialCenter = _userLatLng ??
        (mappableMatches.isNotEmpty
            ? LatLng(
                mappableMatches.first.latitude!,
                mappableMatches.first.longitude!,
              )
            : const LatLng(
                AppConfig.defaultLatitude,
                AppConfig.defaultLongitude,
              ));

    final Set<Marker> markers = mappableMatches.map((match) {
      return Marker(
        markerId: MarkerId(match.id),
        position: LatLng(match.latitude!, match.longitude!),
        infoWindow: InfoWindow(
          title: '${match.sport}: ${match.title}',
          snippet: '${match.venue} • ${match.currentPlayers}/${match.totalSlots}',
        ),
        onTap: () {
          setState(() => _selectedMapMatch = match);
        },
      );
    }).toSet();

    final MatchModel? activeSelectedMatch = _selectedMapMatch == null
        ? null
        : matches
            .cast<MatchModel?>()
            .firstWhere((m) => m?.id == _selectedMapMatch!.id, orElse: () => null);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 110),
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(26),
            child: SizedBox(
              height: 410,
              child: Stack(
                children: [
                  GoogleMap(
                    initialCameraPosition: CameraPosition(
                      target: initialCenter,
                      zoom: 15,
                    ),
                    onMapCreated: (controller) => _mapController = controller,
                    markers: markers,
                    myLocationEnabled: _userLatLng != null,
                    myLocationButtonEnabled: _userLatLng != null,
                    zoomControlsEnabled: false,
                    gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
                      Factory<OneSequenceGestureRecognizer>(
                        EagerGestureRecognizer.new,
                      ),
                    },
                    onTap: (_) {
                      if (_selectedMapMatch != null) {
                        setState(() => _selectedMapMatch = null);
                      }
                    },
                  ),
                  if (mappableMatches.isEmpty)
                    Positioned(
                      top: 14,
                      left: 14,
                      right: 14,
                      child: LiquidGlassCard(
                        borderRadius: 16,
                        enableBlur: true,
                        padding: const EdgeInsets.all(12),
                        child: const Text(
                          'No matches with map coordinates right now.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  if (_userLatLng == null)
                    Positioned(
                      bottom: 14,
                      right: 14,
                      child: LiquidGlassCard(
                        borderRadius: 18,
                        enableBlur: true,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        onTap: _requestUserLocation,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.my_location_rounded,
                              size: 18,
                              color: Theme.of(context).brightness ==
                                      Brightness.dark
                                  ? AppTheme.primaryDarkMode
                                  : AppTheme.primary,
                            ),
                            const SizedBox(width: 8),
                            const Text(
                              'Use My Location',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (activeSelectedMatch != null) ...[
            const SizedBox(height: 12),
            MatchCard(
              match: activeSelectedMatch,
              heroScope: 'home_map',
              distanceLabel: _distanceLabelFor(activeSelectedMatch),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDateChip(String label) {
    final bool isSelected = selectedDate == label;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return GestureDetector(
      onTap: () => setState(() => selectedDate = label),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark
                  ? AppTheme.accent.withValues(alpha: 0.22)
                  : AppTheme.primary.withValues(alpha: 0.08))
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? (isDark ? AppTheme.accent : AppTheme.primary)
                : (isDark
                    ? Colors.white.withValues(alpha: 0.14)
                    : AppTheme.lightBorder),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected
                ? (isDark ? AppTheme.accent : AppTheme.primary)
                : (isDark ? Colors.white70 : AppTheme.lightSubtext),
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            fontSize: 11.5,
          ),
        ),
      ),
    );
  }

  IconData _iconForSport(String sport) {
    switch (sport) {
      case 'Futsal':
      case 'Football':
        return Icons.sports_soccer;
      case 'Badminton':
      case 'Ping Pong':
      case 'Tennis':
        return Icons.sports_tennis;
      case 'Basketball':
        return Icons.sports_basketball;
      case 'Rugby':
        return Icons.sports_rugby;
      case 'Chess':
        return Icons.extension;
      case 'Hockey':
        return Icons.sports_hockey;
      default:
        return Icons.sports_handball;
    }
  }

  Widget _buildSportChip(String label, IconData icon) {
    final bool isSelected = selectedCategory == label;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: () => setState(() => selectedCategory = label),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected
                ? (isDark ? AppTheme.accent : AppTheme.primary)
                : (isDark
                    ? Colors.white.withValues(alpha: 0.06)
                    : const Color(0xFFF6F5F2)),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected
                  ? Colors.transparent
                  : (isDark
                      ? Colors.white.withValues(alpha: 0.10)
                      : AppTheme.lightBorder),
            ),
          ),
          child: Row(
            children: [
              if (label != 'All') ...[
                Icon(
                  icon,
                  size: 15,
                  color: isSelected
                      ? Colors.white
                      : (isDark ? Colors.white60 : const Color(0xFF475569)),
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  color: isSelected
                      ? Colors.white
                      : (isDark ? Colors.white70 : const Color(0xFF334155)),
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

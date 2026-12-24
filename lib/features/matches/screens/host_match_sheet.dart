// File: lib/features/matches/screens/host_match_sheet.dart
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:sportmatch_umt/features/matches/screens/location_picker_screen.dart';
import 'package:sportmatch_umt/core/models/match_model.dart';
import 'package:sportmatch_umt/features/matches/services/match_service.dart';
import 'package:sportmatch_umt/core/services/reminder_service.dart';
import 'package:sportmatch_umt/core/theme/app_theme.dart';
import 'package:sportmatch_umt/core/config/app_config.dart';
import 'package:sportmatch_umt/core/utils/match_date_utils.dart';
import 'package:sportmatch_umt/core/utils/sport_assets.dart';
import 'package:sportmatch_umt/core/config/venue_presets.dart';
import 'package:sportmatch_umt/core/widgets/liquid_glass.dart';
import 'package:sportmatch_umt/core/widgets/liquid_glass_confirm_dialog.dart';
import 'package:sportmatch_umt/core/widgets/liquid_glass_dropdown.dart';

class HostMatchScreen extends StatefulWidget {
  /// Provide [existingMatch] to edit an existing match, or [templateMatch] to
  /// pre-fill a new match ("Play Again").
  final MatchModel? existingMatch;
  final MatchModel? templateMatch;
  final bool isEmbedded;
  final VoidCallback? onMatchCreated;
  final VoidCallback? onClose;

  const HostMatchScreen({
    super.key,
    this.existingMatch,
    this.templateMatch,
    this.isEmbedded = false,
    this.onMatchCreated,
    this.onClose,
  });

  @override
  State<HostMatchScreen> createState() => _HostMatchScreenState();
}

class _HostMatchScreenState extends State<HostMatchScreen>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => widget.isEmbedded;
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _venueNameController = TextEditingController();
  final TextEditingController _mapAddressController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _feeController = TextEditingController();

  late ScrollController _scrollController;
  final String _googleMapsApiKey = AppConfig.googleMapsApiKey;

  double? _selectedLat;
  double? _selectedLng;

  int currentPlayers = 1;
  int totalSlots = 10;
  String selectedSport = '';
  String selectedSkillLevel = 'Casual';
  String selectedEnvironment = 'Outdoor';
  String selectedGenderRestriction = 'Any';
  int selectedDurationMinutes = 120;
  int selectedDateIndex = 0;
  bool isPrivate = false;
  bool _userPickedDate = false;

  late TimeOfDay selectedTime;
  DateTime currentMonth = DateTime.now();
  bool _isLoading = false;

  bool get _isEditing => widget.existingMatch != null;

  List<String> get sportsList => SportAssets.sports;
  List<String> get skillLevels => SportAssets.skillLevels;
  List<String> get environments => SportAssets.environments;
  List<String> get genderOptions => SportAssets.matchGenderOptions;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();

    final seed = widget.existingMatch ?? widget.templateMatch;
    if (seed != null) {
      _titleController.text = seed.title;
      _venueNameController.text = seed.venue;
      _mapAddressController.text = seed.address;
      _notesController.text = seed.notes;
      if (seed.feePerPlayer > 0) {
        _feeController.text = seed.feePerPlayer % 1 == 0
            ? seed.feePerPlayer.toInt().toString()
            : seed.feePerPlayer.toStringAsFixed(2);
      }
      _selectedLat = seed.latitude;
      _selectedLng = seed.longitude;
      selectedSport = seed.sport;
      selectedSkillLevel = seed.skillLevel;
      selectedEnvironment = seed.environment;
      selectedGenderRestriction = seed.allowedGender;
      selectedDurationMinutes = seed.durationMinutes;
      isPrivate = seed.isPrivate;
      totalSlots = seed.totalSlots > 0 ? seed.totalSlots : 10;
      currentPlayers = _isEditing
          ? (seed.currentPlayers > 0 ? seed.currentPlayers : 1)
          : 1;

      if (_isEditing && seed.effectiveDateTime != null) {
        final dt = seed.effectiveDateTime!;
        currentMonth = DateTime(dt.year, dt.month, dt.day);
        selectedDateIndex = dt.day - 1;
        selectedTime = TimeOfDay(hour: dt.hour, minute: dt.minute);
      } else {
        final defaultStart = DateTime.now().add(const Duration(hours: 1));
        currentMonth = DateTime(
          defaultStart.year,
          defaultStart.month,
          defaultStart.day,
        );
        selectedTime = TimeOfDay.fromDateTime(defaultStart);
        selectedDateIndex = defaultStart.day - 1;
      }
    } else {
      final defaultStart = DateTime.now().add(const Duration(hours: 1));
      currentMonth = DateTime(
        defaultStart.year,
        defaultStart.month,
        defaultStart.day,
      );
      selectedTime = TimeOfDay.fromDateTime(defaultStart);
      selectedDateIndex = defaultStart.day - 1;
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _titleController.dispose();
    _venueNameController.dispose();
    _mapAddressController.dispose();
    _notesController.dispose();
    _feeController.dispose();
    super.dispose();
  }

  void _applyVenuePreset(VenuePreset preset) {
    setState(() {
      _venueNameController.text = preset.name;
      _mapAddressController.text = preset.address;
      _selectedLat = preset.latitude;
      _selectedLng = preset.longitude;
    });
  }

  void _openMapPicker() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => LocationPickerScreen(apiKey: _googleMapsApiKey),
      ),
    );

    if (!mounted) return;
    if (result != null && result is Map) {
      final address = (result['address'] ?? '').toString();
      final lat = (result['lat'] as num?)?.toDouble();
      final lng = (result['lng'] as num?)?.toDouble();
      setState(() {
        _mapAddressController.text = address;
        _selectedLat = lat;
        _selectedLng = lng;

        if (_venueNameController.text.isEmpty && address.isNotEmpty) {
          _venueNameController.text = address.split(',')[0];
        }
      });
    }
  }

  void _pickTime() {
    final DateTime tempDate =
        DateTime(2023, 1, 1, selectedTime.hour, selectedTime.minute);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color btnColor = isDark ? AppTheme.accent : AppTheme.primary;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext builder) {
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
            child: Container(
              height: 290,
              padding: const EdgeInsets.only(top: 10),
              decoration: BoxDecoration(
                color: isDark
                    ? const Color(0xFF0F172A).withValues(alpha: 0.90)
                    : Colors.white.withValues(alpha: 0.92),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(26)),
              ),
              child: Column(
                children: [
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Pick Time',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 18,
                            color: btnColor,
                          ),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(
                            'Done',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                              color: btnColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 0),
                  Expanded(
                    child: CupertinoTheme(
                      data: CupertinoThemeData(
                        brightness: isDark ? Brightness.dark : Brightness.light,
                        textTheme: CupertinoTextThemeData(
                          dateTimePickerTextStyle: TextStyle(
                            color: isDark ? Colors.white : Colors.black,
                            fontSize: 20,
                          ),
                        ),
                      ),
                      child: CupertinoDatePicker(
                        mode: CupertinoDatePickerMode.time,
                        initialDateTime: tempDate,
                        use24hFormat: false,
                        onDateTimeChanged: (DateTime newDateTime) {
                          setState(
                            () => selectedTime = TimeOfDay(
                              hour: newDateTime.hour,
                              minute: newDateTime.minute,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  String _getMonthName(int month) {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return months[month - 1];
  }

  String _getWeekdayName(int weekday) {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return days[weekday - 1];
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          message,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        backgroundColor: AppTheme.danger,
      ),
    );
  }

  void _resetFormAfterCreate() {
    final defaultStart = DateTime.now().add(const Duration(hours: 1));
    setState(() {
      _titleController.clear();
      _venueNameController.clear();
      _mapAddressController.clear();
      _notesController.clear();
      _feeController.clear();
      _selectedLat = null;
      _selectedLng = null;
      currentPlayers = 1;
      totalSlots = 10;
      selectedSport = '';
      selectedSkillLevel = 'Casual';
      selectedEnvironment = 'Outdoor';
      selectedGenderRestriction = 'Any';
      selectedDurationMinutes = 120;
      isPrivate = false;
      currentMonth = DateTime(
        defaultStart.year,
        defaultStart.month,
        defaultStart.day,
      );
      selectedTime = TimeOfDay.fromDateTime(defaultStart);
      selectedDateIndex = defaultStart.day - 1;
    });
  }

  String _formatDurationLabel(int minutes) {
    if (minutes < 60) return '$minutes min';
    final int hrs = minutes ~/ 60;
    final int mins = minutes % 60;
    final String hrLabel = hrs == 1 ? '1 hour' : '$hrs hours';
    if (mins == 0) return hrLabel;
    return '$hrLabel $mins min';
  }

  Future<void> _pickCustomDuration() async {
    final controller =
        TextEditingController(text: selectedDurationMinutes.toString());
    String? errorMsg;

    final int? customMinutes = await showDialog<int>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Custom Duration'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Enter match length in minutes (15 to 720):',
                      style: TextStyle(fontSize: 13),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: controller,
                      keyboardType: TextInputType.number,
                      autofocus: true,
                      decoration: InputDecoration(
                        labelText: 'Duration (minutes)',
                        hintText: 'e.g. 75',
                        errorText: errorMsg,
                        prefixIcon: const Icon(Icons.timelapse_rounded),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [20, 45, 75, 105, 150, 240]
                          .map(
                            (mins) => ActionChip(
                              label: Text(_formatDurationLabel(mins)),
                              onPressed: () {
                                controller.text = mins.toString();
                                setDialogState(() => errorMsg = null);
                              },
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    final parsed = int.tryParse(controller.text.trim());
                    if (parsed == null || parsed < 15 || parsed > 720) {
                      setDialogState(
                        () => errorMsg = 'Enter between 15 and 720 minutes.',
                      );
                      return;
                    }
                    Navigator.pop(dialogContext, parsed);
                  },
                  child: const Text('Apply'),
                ),
              ],
            );
          },
        );
      },
    );

    controller.dispose();
    if (customMinutes != null && mounted) {
      setState(() => selectedDurationMinutes = customMinutes);
    }
  }

  Future<void> _submitMatch() async {
    final User? currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return;

    if (selectedSport.isEmpty) {
      _showError('Please select a sport.');
      return;
    }
    if (_titleController.text.trim().isEmpty) {
      _showError('Please enter a match name.');
      return;
    }
    final bool isOnline = selectedEnvironment == 'Online';
    if (_venueNameController.text.trim().isEmpty) {
      _showError(
        isOnline
            ? 'Please enter a platform or lobby name.'
            : 'Please enter a venue name.',
      );
      return;
    }
    if (!isOnline && (_selectedLat == null || _selectedLng == null)) {
      _showError('Please pick a venue or location on the map.');
      return;
    }
    final int minJoinedPlayers = _isEditing
        ? (widget.existingMatch!.joinedUserIds.isNotEmpty
            ? widget.existingMatch!.joinedUserIds.length
            : 1)
        : 1;

    if (currentPlayers < minJoinedPlayers) {
      _showError('Current players cannot be less than joined users ($minJoinedPlayers)!');
      return;
    }
    if (currentPlayers > totalSlots) {
      _showError('Current players cannot exceed total slots!');
      return;
    }

    final int totalDaysInMonth =
        DateTime(currentMonth.year, currentMonth.month + 1, 0).day;
    final int safeDateIndex =
        selectedDateIndex.clamp(0, totalDaysInMonth - 1);
    final DateTime matchDateTime = DateTime(
      currentMonth.year,
      currentMonth.month,
      safeDateIndex + 1,
      selectedTime.hour,
      selectedTime.minute,
    );
    if (!matchDateTime.isAfter(DateTime.now())) {
      _showError('Please pick a future date and time!');
      return;
    }

    setState(() => _isLoading = true);

    final String userGender = await MatchService().getCurrentUserGender();
    if (!mounted) return;
    if (userGender.isEmpty) {
      setState(() => _isLoading = false);
      _showError('Please set your gender in Edit Profile before hosting a match.');
      return;
    }
    if ((selectedGenderRestriction == 'Male Only' && userGender != 'Male') ||
        (selectedGenderRestriction == 'Female Only' &&
            userGender != 'Female')) {
      setState(() => _isLoading = false);
      _showError(
        'You can only host "$userGender Only" or "Any" gender matches.',
      );
      return;
    }

    final String dateString = MatchDateUtils.formatMatchDateTime(matchDateTime);
    final double feePerPlayer =
        double.tryParse(_feeController.text.trim()) ?? 0.0;
    final double safeFee = feePerPlayer < 0 ? 0.0 : feePerPlayer;

    if (mounted) setState(() => _isLoading = false);
    if (!mounted) return;
    final String feeSummary = safeFee <= 0
        ? 'Free'
        : 'RM ${safeFee % 1 == 0 ? safeFee.toInt() : safeFee.toStringAsFixed(2)}';
    final bool confirm = await showLiquidGlassConfirmModal(
      context,
      title: _isEditing ? 'Update Match?' : 'Publish Match?',
      message: _isEditing
          ? 'Save changes to "${_titleController.text.trim()}"? All joined players will be notified.'
          : '$selectedSport • ${_titleController.text.trim()}\n$dateString • ${_venueNameController.text.trim()}\n$currentPlayers/$totalSlots players • $feeSummary',
      confirmLabel: _isEditing ? 'Save Changes' : 'Publish',
      icon: _isEditing ? Icons.edit_calendar_rounded : Icons.sports_rounded,
      tone: _isEditing ? ConfirmTone.primary : ConfirmTone.accent,
    );
    if (!confirm || !mounted) return;

    setState(() => _isLoading = true);

    try {
      if (_isEditing) {
        final updated = await MatchService().updateMatch(
          existingMatch: widget.existingMatch!,
          sport: selectedSport,
          title: _titleController.text.trim(),
          time: dateString,
          matchDateTime: matchDateTime,
          venue: _venueNameController.text.trim(),
          address: _mapAddressController.text.trim(),
          latitude: isOnline ? null : _selectedLat,
          longitude: isOnline ? null : _selectedLng,
          totalSlots: totalSlots,
          currentPlayers: _isEditing ? currentPlayers : null,
          notes: _notesController.text.trim(),
          skillLevel: selectedSkillLevel,
          environment: selectedEnvironment,
          allowedGender: selectedGenderRestriction,
          durationMinutes: selectedDurationMinutes,
          feePerPlayer: safeFee,
          isPrivate: isPrivate,
        );
        if (mounted) {
          Navigator.pop(context, updated);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Match Updated & Players Notified!'),
              backgroundColor: AppTheme.accentDeep,
            ),
          );
        }
      } else {
        String hostName = (currentUser.displayName ?? '').trim();
        String hostPhotoUrl = (currentUser.photoURL ?? '').trim();
        try {
          final userDoc = await FirebaseFirestore.instance
              .collection('users')
              .doc(currentUser.uid)
              .get();
          if (userDoc.exists) {
            final uData = userDoc.data() ?? const {};
            final dbName = (uData['name'] ?? '').toString().trim();
            final dbPhoto = (uData['photoUrl'] ?? '').toString().trim();
            if (dbName.isNotEmpty) hostName = dbName;
            if (dbPhoto.isNotEmpty) hostPhotoUrl = dbPhoto;
          }
        } catch (_) {}

        final Map<String, dynamic> matchData = {
          'sport': selectedSport,
          'title': _titleController.text.trim(),
          'time': dateString,
          'matchDateTime': Timestamp.fromDate(matchDateTime),
          'venue': _venueNameController.text.trim(),
          'address': _mapAddressController.text.trim(),
          'latitude': isOnline ? null : _selectedLat,
          'longitude': isOnline ? null : _selectedLng,
          'totalSlots': totalSlots,
          'currentPlayers': currentPlayers,
          'notes': _notesController.text.trim(),
          'skillLevel': selectedSkillLevel,
          'environment': selectedEnvironment,
          'allowedGender': selectedGenderRestriction,
          'durationMinutes': selectedDurationMinutes,
          'feePerPlayer': safeFee,
          'isPrivate': isPrivate,
          'hostId': currentUser.uid,
          'hostName': hostName.isNotEmpty ? hostName : 'Player',
          'hostPhotoUrl': hostPhotoUrl,
          'joinedUserIds': [currentUser.uid],
          'waitlistUserIds': <String>[],
          'createdAt': FieldValue.serverTimestamp(),
        };

        final docRef =
            await FirebaseFirestore.instance.collection('matches').add(matchData);
        final createdMatch = MatchModel.fromMap(docRef.id, {
          ...matchData,
          'matchDateTime': matchDateTime,
        });
        try {
          await ReminderService.scheduleMatchReminder(createdMatch);
        } catch (e) {
          debugPrint('Reminder schedule warning: $e');
        }
        if (mounted) {
          if (widget.isEmbedded) {
            _resetFormAfterCreate();
            FocusScope.of(context).unfocus();
            widget.onMatchCreated?.call();
          } else {
            Navigator.pop(context);
          }
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Match Created Successfully!'),
              backgroundColor: AppTheme.accentDeep,
            ),
          );
        }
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

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color sectionLabelColor =
        isDark ? AppTheme.primaryDarkMode : AppTheme.primary;

    final DateTime now = DateTime.now();
    final DateTime todayDate = DateTime(now.year, now.month, now.day);
    final DateTime selectedDayDate = DateTime(
      currentMonth.year,
      currentMonth.month,
      selectedDateIndex + 1,
    );
    if (!_isEditing && !_userPickedDate && selectedDayDate.isBefore(todayDate)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final defaultStart = DateTime.now().add(const Duration(hours: 1));
        setState(() {
          currentMonth = DateTime(
            defaultStart.year,
            defaultStart.month,
            defaultStart.day,
          );
          selectedDateIndex = defaultStart.day - 1;
          selectedTime = TimeOfDay.fromDateTime(defaultStart);
        });
      });
    }

    final bool isCurrentMonth =
        currentMonth.year == now.year && currentMonth.month == now.month;
    final int startDay = isCurrentMonth ? now.day : 1;
    final int totalDaysInMonth =
        DateTime(currentMonth.year, currentMonth.month + 1, 0).day;
    final int itemCount = totalDaysInMonth - startDay + 1;

    return Scaffold(
      extendBodyBehindAppBar: true,
      extendBody: true,
      appBar: AppBar(
        automaticallyImplyLeading: !widget.isEmbedded || widget.onClose != null,
        title: Text(_isEditing ? 'Edit Match' : 'Host a Game'),
        leading: (widget.isEmbedded && widget.onClose == null)
            ? null
            : IconButton(
                icon: const Icon(Icons.close_rounded),
                onPressed: widget.isEmbedded
                    ? widget.onClose
                    : () => Navigator.pop(context),
              ),
      ),
      body: LiquidGlassBackground(
        child: SafeArea(
          bottom: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 110),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Date & Time',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: sectionLabelColor,
                  ),
                ),
                const SizedBox(height: 10),
                LiquidGlassCard(
                  borderRadius: 24,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${_getMonthName(currentMonth.month)} ${currentMonth.year}',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                color: textColor,
                              ),
                            ),
                            Row(
                              children: [
                                GestureDetector(
                                  onTap: _pickTime,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 7,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.accent
                                          .withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Row(
                                      children: [
                                        const Icon(
                                          Icons.access_time_rounded,
                                          size: 16,
                                          color: AppTheme.accentDeep,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          selectedTime.format(context),
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13.5,
                                            color: isDark
                                                ? AppTheme.accent
                                                : AppTheme.accentDeep,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                IconButton(
                                  icon: Icon(
                                    Icons.calendar_today_rounded,
                                    color: sectionLabelColor,
                                    size: 20,
                                  ),
                                  onPressed: () async {
                                    final DateTime today =
                                        DateTime(now.year, now.month, now.day);
                                    final DateTime safeInitial =
                                        currentMonth.isBefore(today)
                                            ? today
                                            : currentMonth;
                                    final DateTime? picked =
                                        await showDatePicker(
                                      context: context,
                                      initialDate: safeInitial,
                                      firstDate: today,
                                      lastDate: DateTime(2030),
                                    );
                                    if (picked != null && mounted) {
                                      setState(() {
                                        _userPickedDate = true;
                                        currentMonth = picked;
                                        selectedDateIndex = picked.day - 1;
                                      });
                                    }
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      SingleChildScrollView(
                        controller: _scrollController,
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          children: List.generate(itemCount, (index) {
                            final int dayNumber = startDay + index;
                            final bool isSelected =
                                (dayNumber - 1) == selectedDateIndex;

                            return GestureDetector(
                              onTap: () => setState(() {
                                _userPickedDate = true;
                                selectedDateIndex = dayNumber - 1;
                              }),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                width: 58,
                                height: 74,
                                margin: const EdgeInsets.only(right: 10),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? (isDark
                                          ? AppTheme.accent
                                          : AppTheme.primary)
                                      : (isDark
                                          ? Colors.white.withValues(alpha: 0.06)
                                          : const Color(0xFFF6F5F2)),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: isSelected
                                        ? Colors.transparent
                                        : (isDark
                                            ? Colors.white
                                                .withValues(alpha: 0.10)
                                            : AppTheme.lightBorder),
                                  ),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      '$dayNumber',
                                      style: TextStyle(
                                        fontSize: 19,
                                        fontWeight: FontWeight.w800,
                                        color: isSelected
                                            ? Colors.white
                                            : textColor,
                                      ),
                                    ),
                                    Text(
                                      _getWeekdayName(
                                        DateTime(
                                          currentMonth.year,
                                          currentMonth.month,
                                          dayNumber,
                                        ).weekday,
                                      ),
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: isSelected
                                            ? Colors.white70
                                            : Colors.grey,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 22),

                Text(
                  'Select Sport',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: sectionLabelColor,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: sportsList.map((sport) {
                    final bool isSelected = selectedSport == sport;
                    return ChoiceChip(
                      showCheckmark: false,
                      label: Text(sport),
                      selected: isSelected,
                      onSelected: (_) => setState(() => selectedSport = sport),
                      selectedColor: isDark ? AppTheme.accent : AppTheme.primary,
                      backgroundColor: isDark
                          ? AppTheme.darkSurface
                          : Colors.white,
                      labelStyle: TextStyle(
                        color: isSelected ? Colors.white : textColor,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: isSelected
                              ? Colors.transparent
                              : (isDark
                                  ? Colors.white.withValues(alpha: 0.10)
                                  : AppTheme.lightBorder),
                        ),
                      ),
                    );
                  }).toList(),
                ),

                const SizedBox(height: 20),

                Text(
                  'Vibe & Setting',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: sectionLabelColor,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Skill Level',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textSecondary(context),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: skillLevels.map((level) {
                    final isSelected = selectedSkillLevel == level;
                    return ChoiceChip(
                      showCheckmark: false,
                      label: Text(level),
                      selected: isSelected,
                      onSelected: (_) =>
                          setState(() => selectedSkillLevel = level),
                      selectedColor:
                          isDark ? AppTheme.accent : AppTheme.primary,
                      backgroundColor:
                          isDark ? AppTheme.darkSurface : Colors.white,
                      labelStyle: TextStyle(
                        color: isSelected ? Colors.white : textColor,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: isSelected
                              ? Colors.transparent
                              : (isDark
                                  ? Colors.white.withValues(alpha: 0.10)
                                  : AppTheme.lightBorder),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                Text(
                  'Match Format',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textSecondary(context),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: environments.map((env) {
                    final isSelected = selectedEnvironment == env;
                    final IconData envIcon = switch (env) {
                      'Indoor' => Icons.roofing_rounded,
                      'Online' => Icons.wifi_rounded,
                      _ => Icons.wb_sunny_outlined,
                    };
                    return ChoiceChip(
                      showCheckmark: false,
                      avatar: Icon(
                        envIcon,
                        size: 16,
                        color: isSelected ? Colors.white : AppTheme.accent,
                      ),
                      label: Text(env),
                      selected: isSelected,
                      onSelected: (_) => setState(() {
                        selectedEnvironment = env;
                        if (env == 'Online') {
                          if (_selectedLat != null || _selectedLng != null) {
                            _mapAddressController.clear();
                          }
                          _selectedLat = null;
                          _selectedLng = null;
                        }
                      }),
                      selectedColor: AppTheme.accent,
                      backgroundColor:
                          isDark ? AppTheme.darkSurface : Colors.white,
                      labelStyle: TextStyle(
                        color: isSelected ? Colors.white : textColor,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: isSelected
                              ? Colors.transparent
                              : (isDark
                                  ? Colors.white.withValues(alpha: 0.10)
                                  : AppTheme.lightBorder),
                        ),
                      ),
                    );
                  }).toList(),
                ),

                if (selectedEnvironment != 'Online') ...[
                  const SizedBox(height: 22),

                  Text(
                    'Popular Venues',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: sectionLabelColor,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: VenuePresets.presets.map((preset) {
                        final bool isSelected =
                            _venueNameController.text.trim() == preset.name;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ActionChip(
                            avatar: Icon(
                              Icons.place_rounded,
                              size: 16,
                              color: isSelected ? Colors.white : AppTheme.accent,
                            ),
                            label: Text(preset.name),
                            backgroundColor: isSelected
                                ? AppTheme.primary
                                : (isDark
                                    ? Colors.white.withValues(alpha: 0.08)
                                    : Colors.white.withValues(alpha: 0.78)),
                            labelStyle: TextStyle(
                              color: isSelected ? Colors.white : textColor,
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                            ),
                            onPressed: () => _applyVenuePreset(preset),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],

                const SizedBox(height: 18),

                Text(
                  'Match Details',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: sectionLabelColor,
                  ),
                ),
                const SizedBox(height: 10),
                LiquidGlassCard(
                  borderRadius: 24,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      TextField(
                        controller: _titleController,
                        style: TextStyle(color: textColor),
                        decoration: const InputDecoration(
                          labelText: 'Match Name',
                          hintText: 'Required (e.g. Evening Futsal)',
                          prefixIcon: Icon(Icons.label_outline_rounded),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _venueNameController,
                        style: TextStyle(color: textColor),
                        decoration: InputDecoration(
                          labelText: selectedEnvironment == 'Online'
                              ? 'Platform / Game Client'
                              : 'Venue Name',
                          hintText: selectedEnvironment == 'Online'
                              ? 'e.g. Discord, Chess.com, Zoom'
                              : 'e.g. Field A, Court 2',
                          prefixIcon: Icon(
                            selectedEnvironment == 'Online'
                                ? Icons.laptop_chromebook_rounded
                                : Icons.stadium_outlined,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      if (selectedEnvironment == 'Online')
                        TextField(
                          controller: _mapAddressController,
                          style: TextStyle(color: textColor),
                          decoration: const InputDecoration(
                            labelText: 'Lobby / Invite Link (Optional)',
                            hintText: 'https://... or Room ID / Server',
                            prefixIcon: Icon(Icons.link_rounded),
                          ),
                        )
                      else
                        GestureDetector(
                          onTap: _openMapPicker,
                          child: AbsorbPointer(
                            child: TextField(
                              controller: _mapAddressController,
                              style: TextStyle(color: textColor),
                              maxLines: 2,
                              minLines: 1,
                              decoration: const InputDecoration(
                                labelText: 'Exact Location',
                                hintText: 'Tap to pick on map',
                                prefixIcon: Icon(
                                  Icons.map_rounded,
                                  color: AppTheme.danger,
                                ),
                                suffixIcon: Icon(
                                  Icons.arrow_forward_ios_rounded,
                                  size: 14,
                                ),
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _notesController,
                        maxLines: 3,
                        style: TextStyle(color: textColor),
                        decoration: const InputDecoration(
                          labelText: 'Notes & Rules',
                          hintText: 'Optional gear, rules, or instructions',
                          prefixIcon: Icon(Icons.notes_rounded),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _feeController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        style: TextStyle(color: textColor),
                        decoration: const InputDecoration(
                          labelText: 'Entry Fee (RM)',
                          hintText: '0.00 (Free if blank)',
                          helperText: 'Leave blank for a free match',
                          prefixIcon: Icon(Icons.payments_outlined),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 22),

                Text(
                  'Players',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: sectionLabelColor,
                  ),
                ),
                const SizedBox(height: 10),
                LiquidGlassCard(
                  borderRadius: 24,
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Expanded(
                        child: _buildCounter(
                          context,
                          'Total Slots',
                          totalSlots,
                          minValue: currentPlayers,
                          (val) {
                            setState(() {
                              totalSlots = val;
                              if (currentPlayers > totalSlots) {
                                currentPlayers = totalSlots;
                              }
                            });
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildCounter(
                          context,
                          'Current Players',
                          currentPlayers,
                          minValue: _isEditing
                              ? (widget.existingMatch!.joinedUserIds.isNotEmpty
                                  ? widget.existingMatch!.joinedUserIds.length
                                  : 1)
                              : 1,
                          (val) {
                            setState(() {
                              currentPlayers =
                                  val <= totalSlots ? val : totalSlots;
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 22),

                Text(
                  'Preferences & Duration',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: sectionLabelColor,
                  ),
                ),
                const SizedBox(height: 10),
                LiquidGlassCard(
                  borderRadius: 24,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      LiquidGlassDropdown<String>(
                        value:
                            genderOptions.contains(selectedGenderRestriction)
                                ? selectedGenderRestriction
                                : 'Any',
                        labelText: 'Gender Preference',
                        prefixIcon: Icons.wc_rounded,
                        options: const [
                          LiquidGlassDropdownOption(
                            value: 'Any',
                            label: 'Any Gender',
                            subtitle: 'Open to all players',
                            icon: Icons.groups_rounded,
                          ),
                          LiquidGlassDropdownOption(
                            value: 'Male Only',
                            label: 'Male Only',
                            subtitle: 'Restricted to male players',
                            icon: Icons.male_rounded,
                          ),
                          LiquidGlassDropdownOption(
                            value: 'Female Only',
                            label: 'Female Only',
                            subtitle: 'Restricted to female players',
                            icon: Icons.female_rounded,
                          ),
                        ],
                        onChanged: (val) {
                          setState(() => selectedGenderRestriction = val);
                        },
                      ),
                      const SizedBox(height: 14),
                      Builder(
                        builder: (context) {
                          const presetValues = [30, 45, 60, 90, 120, 180, 240];
                          final bool isCustom =
                              !presetValues.contains(selectedDurationMinutes);
                          return LiquidGlassDropdown<int>(
                            value: selectedDurationMinutes,
                            labelText: 'Match Duration',
                            prefixIcon: Icons.timelapse_rounded,
                            options: [
                              if (isCustom)
                                LiquidGlassDropdownOption(
                                  value: selectedDurationMinutes,
                                  label:
                                      _formatDurationLabel(selectedDurationMinutes),
                                  subtitle: 'Custom duration',
                                  icon: Icons.tune_rounded,
                                ),
                              const LiquidGlassDropdownOption(
                                value: 30,
                                label: '30 minutes',
                                subtitle: 'Quick half-hour session',
                                icon: Icons.bolt_rounded,
                              ),
                              const LiquidGlassDropdownOption(
                                value: 45,
                                label: '45 minutes',
                                subtitle: 'Short training or match',
                                icon: Icons.schedule_rounded,
                              ),
                              const LiquidGlassDropdownOption(
                                value: 60,
                                label: '1 hour',
                                subtitle: 'Standard 60-minute game',
                                icon: Icons.schedule_rounded,
                              ),
                              const LiquidGlassDropdownOption(
                                value: 90,
                                label: '1.5 hours',
                                subtitle: '90-minute match',
                                icon: Icons.schedule_rounded,
                              ),
                              const LiquidGlassDropdownOption(
                                value: 120,
                                label: '2 hours',
                                subtitle: 'Standard 120-minute booking',
                                icon: Icons.schedule_rounded,
                              ),
                              const LiquidGlassDropdownOption(
                                value: 180,
                                label: '3 hours',
                                subtitle: 'Extended 180-minute session',
                                icon: Icons.schedule_rounded,
                              ),
                              const LiquidGlassDropdownOption(
                                value: 240,
                                label: '4 hours',
                                subtitle: 'Tournament or long session',
                                icon: Icons.schedule_rounded,
                              ),
                              const LiquidGlassDropdownOption(
                                value: -1,
                                label: 'Custom Duration...',
                                subtitle: 'Enter exact minutes (15–720)',
                                icon: Icons.edit_outlined,
                              ),
                            ],
                            onChanged: (val) {
                              if (val == -1) {
                                _pickCustomDuration();
                              } else {
                                setState(() => selectedDurationMinutes = val);
                              }
                            },
                          );
                        },
                      ),
                      const SizedBox(height: 10),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        secondary: Icon(
                          Icons.lock_outline_rounded,
                          color: isDark
                              ? AppTheme.primaryDarkMode
                              : AppTheme.primary,
                        ),
                        title: Text(
                          'Invite-Only Match',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                            color: textColor,
                          ),
                        ),
                        subtitle: Text(
                          'Hide from public Home feed — join via QR or share link',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary(context),
                          ),
                        ),
                        activeThumbColor: AppTheme.accent,
                        value: isPrivate,
                        onChanged: (val) => setState(() => isPrivate = val),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(18, 0, 18, 16),
        child: LiquidGlassButton(
          label: _isEditing ? 'Save Changes' : 'Create Match',
          icon: Icons.check_circle_outline_rounded,
          isLoading: _isLoading,
          onPressed: _submitMatch,
        ),
      ),
    );
  }

  Widget _buildCounter(
    BuildContext context,
    String label,
    int value,
    Function(int) onChanged, {
    int minValue = 1,
  }) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            maxLines: 1,
            style: TextStyle(
              fontSize: 13,
              color: isDark ? Colors.white70 : const Color(0xFF475569),
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          decoration: BoxDecoration(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.white.withValues(alpha: 0.75),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: Colors.grey.withValues(alpha: 0.25),
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  constraints:
                      const BoxConstraints(minWidth: 36, minHeight: 36),
                  padding: EdgeInsets.zero,
                  icon: const Icon(
                    Icons.remove_circle_rounded,
                    color: Colors.grey,
                  ),
                  onPressed: () =>
                      onChanged(value > minValue ? value - 1 : minValue),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    '$value',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 18,
                      color: textColor,
                    ),
                  ),
                ),
                IconButton(
                  constraints:
                      const BoxConstraints(minWidth: 36, minHeight: 36),
                  padding: EdgeInsets.zero,
                  icon: const Icon(
                    Icons.add_circle_rounded,
                    color: AppTheme.accent,
                  ),
                  onPressed: () => onChanged(value + 1),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

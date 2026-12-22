// File: lib/host_match_sheet.dart
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'location_picker_screen.dart';
import 'match_model.dart';
import 'services/match_service.dart';
import 'services/reminder_service.dart';
import 'theme/app_theme.dart';
import 'utils/app_config.dart';
import 'utils/match_date_utils.dart';
import 'utils/sport_assets.dart';
import 'utils/venue_presets.dart';
import 'widgets/liquid_glass.dart';

class HostMatchScreen extends StatefulWidget {
  /// Provide [existingMatch] to edit an existing match, or [templateMatch] to
  /// pre-fill a new match ("Play Again").
  final MatchModel? existingMatch;
  final MatchModel? templateMatch;

  const HostMatchScreen({
    super.key,
    this.existingMatch,
    this.templateMatch,
  });

  @override
  State<HostMatchScreen> createState() => _HostMatchScreenState();
}

class _HostMatchScreenState extends State<HostMatchScreen> {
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
    if (_venueNameController.text.trim().isEmpty) {
      _showError('Please enter a venue name.');
      return;
    }
    if (_selectedLat == null || _selectedLng == null) {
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
    if (userGender.isEmpty) {
      if (mounted) setState(() => _isLoading = false);
      _showError('Please set your gender in Edit Profile before hosting a match.');
      return;
    }
    if ((selectedGenderRestriction == 'Male Only' && userGender != 'Male') ||
        (selectedGenderRestriction == 'Female Only' &&
            userGender != 'Female')) {
      if (mounted) setState(() => _isLoading = false);
      _showError(
        'You can only host "$userGender Only" or "Any" gender matches.',
      );
      return;
    }

    final String dateString = MatchDateUtils.formatMatchDateTime(matchDateTime);
    final double feePerPlayer =
        double.tryParse(_feeController.text.trim()) ?? 0.0;
    final double safeFee = feePerPlayer < 0 ? 0.0 : feePerPlayer;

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
          latitude: _selectedLat!,
          longitude: _selectedLng!,
          totalSlots: totalSlots,
          notes: _notesController.text.trim(),
          skillLevel: selectedSkillLevel,
          environment: selectedEnvironment,
          allowedGender: selectedGenderRestriction,
          durationMinutes: selectedDurationMinutes,
          feePerPlayer: safeFee,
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
        final Map<String, dynamic> matchData = {
          'sport': selectedSport,
          'title': _titleController.text.trim(),
          'time': dateString,
          'matchDateTime': Timestamp.fromDate(matchDateTime),
          'venue': _venueNameController.text.trim(),
          'address': _mapAddressController.text.trim(),
          'latitude': _selectedLat,
          'longitude': _selectedLng,
          'totalSlots': totalSlots,
          'currentPlayers': currentPlayers,
          'notes': _notesController.text.trim(),
          'skillLevel': selectedSkillLevel,
          'environment': selectedEnvironment,
          'allowedGender': selectedGenderRestriction,
          'durationMinutes': selectedDurationMinutes,
          'feePerPlayer': safeFee,
          'hostId': currentUser.uid,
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
          Navigator.pop(context);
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
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color sectionLabelColor =
        isDark ? AppTheme.primaryDarkMode : AppTheme.primary;

    final DateTime now = DateTime.now();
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
        title: Text(_isEditing ? 'Edit Match' : 'Host a Game'),
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.pop(context),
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
                              onTap: () => setState(
                                () => selectedDateIndex = dayNumber - 1,
                              ),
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
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ...skillLevels.map((level) {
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
                    }),
                    ...environments.map((env) {
                      final isSelected = selectedEnvironment == env;
                      return ChoiceChip(
                        showCheckmark: false,
                        avatar: Icon(
                          env == 'Indoor'
                              ? Icons.roofing_rounded
                              : Icons.wb_sunny_outlined,
                          size: 16,
                          color: isSelected ? Colors.white : AppTheme.accent,
                        ),
                        label: Text(env),
                        selected: isSelected,
                        onSelected: (_) =>
                            setState(() => selectedEnvironment = env),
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
                    }),
                  ],
                ),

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
                          labelText: 'Match Name (Required)',
                          prefixIcon: Icon(Icons.label_outline_rounded),
                        ),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _venueNameController,
                        style: TextStyle(color: textColor),
                        decoration: const InputDecoration(
                          labelText: 'Venue Name (e.g. Field A)',
                          prefixIcon: Icon(Icons.stadium_outlined),
                        ),
                      ),
                      const SizedBox(height: 14),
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
                          labelText: 'Notes / Rules (Optional)',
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
                          labelText: 'Cost per Player (RM) — leave blank if Free',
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
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _buildCounter(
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
                      _buildCounter(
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
                      DropdownButtonFormField<String>(
                        initialValue: selectedGenderRestriction,
                        decoration: const InputDecoration(
                          labelText: 'Gender Preference',
                          prefixIcon: Icon(Icons.wc_rounded),
                        ),
                        items: genderOptions
                            .map(
                              (option) => DropdownMenuItem(
                                value: option,
                                child: Text(option),
                              ),
                            )
                            .toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setState(() => selectedGenderRestriction = val);
                          }
                        },
                      ),
                      const SizedBox(height: 14),
                      DropdownButtonFormField<int>(
                        initialValue: const [60, 90, 120, 180]
                                .contains(selectedDurationMinutes)
                            ? selectedDurationMinutes
                            : 120,
                        decoration: const InputDecoration(
                          labelText: 'Match Duration',
                          prefixIcon: Icon(Icons.timelapse_rounded),
                        ),
                        items: const [
                          DropdownMenuItem(value: 60, child: Text('1 hour')),
                          DropdownMenuItem(
                            value: 90,
                            child: Text('1.5 hours'),
                          ),
                          DropdownMenuItem(value: 120, child: Text('2 hours')),
                          DropdownMenuItem(value: 180, child: Text('3 hours')),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            setState(() => selectedDurationMinutes = val);
                          }
                        },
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
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            color: isDark ? Colors.white70 : const Color(0xFF475569),
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          decoration: BoxDecoration(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : Colors.white.withValues(alpha: 0.75),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: Colors.grey.withValues(alpha: 0.25),
            ),
          ),
          child: Row(
            children: [
              IconButton(
                icon: const Icon(Icons.remove_circle_rounded, color: Colors.grey),
                onPressed: () =>
                    onChanged(value > minValue ? value - 1 : minValue),
              ),
              Text(
                '$value',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                  color: textColor,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.add_circle_rounded, color: AppTheme.accent),
                onPressed: () => onChanged(value + 1),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// File: lib/host_match_sheet.dart
import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart'; 
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class HostMatchScreen extends StatefulWidget {
  const HostMatchScreen({super.key});

  @override
  State<HostMatchScreen> createState() => _HostMatchScreenState();
}

class _HostMatchScreenState extends State<HostMatchScreen> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _venueController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  
  late ScrollController _scrollController;
  
  int currentPlayers = 1;
  int totalSlots = 10;
  
  String selectedSport = ''; 
  int selectedDateIndex = 0; 
  
  TimeOfDay selectedTime = const TimeOfDay(hour: 17, minute: 0);
  DateTime currentMonth = DateTime.now();
  bool _isLoading = false;

  final List<String> sportsList = [
    'Futsal', 'Football', 'Badminton', 'Basketball', 'Ping Pong',
    'Rugby', 'Chess', 'Hockey', 'Tennis', 'Others'
  ];

  @override
  void initState() {
    super.initState();
    selectedTime = TimeOfDay.now(); 

    selectedDateIndex = DateTime.now().day - 1;
    double initialScrollOffset = (selectedDateIndex * 75.0) - 20; 
    if (initialScrollOffset < 0) initialScrollOffset = 0;
    _scrollController = ScrollController(initialScrollOffset: initialScrollOffset);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  // --- DARK MODE AWARE PICKER ---
  void _pickTime() {
    DateTime tempDate = DateTime(2023, 1, 1, selectedTime.hour, selectedTime.minute);
    
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    Color sheetColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    Color btnColor = isDark ? Colors.white : const Color(0xFF00509D);

    showModalBottomSheet(
      context: context,
      backgroundColor: sheetColor, 
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext builder) {
        return Container(
          height: 280,
          padding: const EdgeInsets.only(top: 10),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text("Pick Time", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: btnColor)),
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: Text("Done", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: btnColor)),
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
                        fontSize: 20
                      ),
                    ),
                  ),
                  child: CupertinoDatePicker(
                    mode: CupertinoDatePickerMode.time,
                    initialDateTime: tempDate,
                    use24hFormat: false, 
                    onDateTimeChanged: (DateTime newDateTime) {
                      setState(() {
                        selectedTime = TimeOfDay(hour: newDateTime.hour, minute: newDateTime.minute);
                      });
                    },
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // --- HELPER FUNCTIONS ---
  String _getMonthName(int month) {
    const months = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
    return months[month - 1];
  }
  String _getWeekdayName(int weekday) {
    const days = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];
    return days[weekday - 1];
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontWeight: FontWeight.bold)), 
        backgroundColor: Colors.red,
        behavior: SnackBarBehavior.floating,
      )
    );
  }

  Future<void> _createMatch() async {
     User? currentUser = FirebaseAuth.instance.currentUser;
     if (currentUser == null) return;

     if (selectedSport.isEmpty) {
       _showError("Please select a Sport! ⚽");
       return;
     }
     if (_titleController.text.trim().isEmpty) {
       _showError("Please enter a Match Name 📝");
       return;
     }
     if (_venueController.text.trim().isEmpty) {
       _showError("Please enter a Venue 📍");
       return;
     }

     setState(() => _isLoading = true);
     
     String dateString = "${_getMonthName(currentMonth.month)} ${selectedDateIndex + 1}, ${selectedTime.format(context)}";
     
     String finalTitle = _titleController.text.trim();
     String finalVenue = _venueController.text.trim();

     Map<String, dynamic> matchData = {
       'sport': selectedSport,
       'title': finalTitle,
       'time': dateString,
       'venue': finalVenue,
       'totalSlots': totalSlots,
       'currentPlayers': currentPlayers,
       'notes': _notesController.text.trim(), 
       'hostId': currentUser.uid,
       'joinedUserIds': [currentUser.uid], 
       'createdAt': FieldValue.serverTimestamp(),
     };

     try {
       await FirebaseFirestore.instance.collection('matches').add(matchData);
       if (mounted) {
         Navigator.pop(context);
         ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Match Created Successfully!"), backgroundColor: Colors.green));
       }
     } catch (e) {
       if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red));
     } finally {
       if (mounted) setState(() => _isLoading = false);
     }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color bgColor = Theme.of(context).scaffoldBackgroundColor;
    final Color cardColor = Theme.of(context).cardTheme.color ?? Colors.white;
    final Color textColor = isDark ? Colors.white : Colors.black87;
    final Color inputFill = isDark ? Colors.grey[800]! : Colors.white;

    int daysInMonth = DateTime(currentMonth.year, currentMonth.month + 1, 0).day;

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft, end: Alignment.bottomRight,
              colors: [Color(0xFF00509D), Color(0xFF003060)], 
            ),
          ),
        ),
        title: const Text("Host a Game", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. DATE PICKER
                  const Text("When?", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF00509D))),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(15)),
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 15),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text("${_getMonthName(currentMonth.month)} ${currentMonth.year}", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: textColor)),
                              IconButton(
                                icon: const Icon(Icons.calendar_today, color: Color(0xFF00509D)),
                                onPressed: () async {
                                  final DateTime? picked = await showDatePicker(
                                    context: context, 
                                    initialDate: currentMonth, 
                                    firstDate: DateTime.now(), 
                                    lastDate: DateTime(2030), 
                                  );
                                  if (picked != null) setState(() => currentMonth = picked);
                                },
                              ),
                            ],
                          ),
                        ),
                        SingleChildScrollView(
                          controller: _scrollController,
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: List.generate(daysInMonth, (index) {
                              int dayNumber = index + 1;
                              DateTime date = DateTime(currentMonth.year, currentMonth.month, dayNumber);
                              bool isSelected = index == selectedDateIndex;
                              
                              return GestureDetector(
                                onTap: () => setState(() => selectedDateIndex = index),
                                child: Container(
                                  width: 60, height: 75,
                                  margin: const EdgeInsets.only(left: 10),
                                  decoration: BoxDecoration(
                                    color: isSelected ? const Color(0xFF00509D) : (isDark ? Colors.grey[700] : Colors.grey[50]),
                                    borderRadius: BorderRadius.circular(12),
                                    border: isSelected ? null : Border.all(color: isDark ? Colors.transparent : Colors.grey.shade200),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text("$dayNumber", style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: isSelected ? Colors.white : textColor)),
                                      Text(_getWeekdayName(date.weekday), style: TextStyle(fontSize: 12, color: isSelected ? Colors.white70 : Colors.grey)),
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

                  const SizedBox(height: 25),

                  // 2. TIME PICKER
                  Row(
                    children: [
                      const Text("Time:", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF00509D))),
                      const Spacer(),
                      // Clickable Time Box
                      GestureDetector(
                        onTap: _pickTime, 
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF003060) : const Color(0xFFE3F2FD),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFF00509D).withOpacity(0.3)),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.access_time_rounded, size: 20, color: isDark ? Colors.white : const Color(0xFF00509D)),
                              const SizedBox(width: 8),
                              Text(
                                selectedTime.format(context), 
                                style: TextStyle(
                                  fontWeight: FontWeight.bold, 
                                  fontSize: 18, 
                                  color: isDark ? Colors.white : const Color(0xFF00509D)
                                )
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 25),

                  // 3. SPORT SELECTION
                  const Text("Sport:", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF00509D))),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10, runSpacing: 10,
                    children: sportsList.map((sport) {
                      bool isSelected = selectedSport == sport;
                      return ChoiceChip(
                        label: Text(sport),
                        selected: isSelected,
                        onSelected: (val) => setState(() => selectedSport = sport),
                        selectedColor: const Color(0xFF00C9A7),
                        backgroundColor: cardColor,
                        labelStyle: TextStyle(color: isSelected ? Colors.white : textColor, fontWeight: FontWeight.bold),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20), side: BorderSide(color: isSelected ? Colors.transparent : Colors.grey.shade300)),
                      );
                    }).toList(),
                  ),

                  const SizedBox(height: 25),

                  // 4. INPUT FIELDS
                  _buildInput(context, _titleController, "Match Name (Required)", Icons.label_outline, inputFill, textColor),
                  const SizedBox(height: 15),
                  _buildInput(context, _venueController, "Venue (Required)", Icons.location_on_outlined, inputFill, textColor),

                  const SizedBox(height: 25),

                  // 5. COUNTERS (FIXED: LEFT LABEL + RIGHT BOX)
                  Row(
                    children: [
                      // Label on the Left
                      const Text("Players:", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFF00509D))),
                      
                      const Spacer(), // Pushes box to the right
                      
                      // Grey Box on the Right
                      Container(
                        padding: const EdgeInsets.all(15),
                        decoration: BoxDecoration(color: cardColor, borderRadius: BorderRadius.circular(15)),
                        child: Row(
                          mainAxisSize: MainAxisSize.min, // Shrinks to fit content
                          children: [
                            _buildCounter(context, "Total Slots", totalSlots, (val) => setState(() => totalSlots = val)),
                            const SizedBox(width: 20),
                            _buildCounter(context, "Current Players", currentPlayers, (val) => setState(() => currentPlayers = val)),
                          ],
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 25),
                  
                  // Notes
                  _buildInput(context, _notesController, "Notes / Rules (Optional)", Icons.notes, inputFill, textColor, maxLines: 3),
                  const SizedBox(height: 100),
                ],
              ),
            ),
          ),
        ],
      ),
      
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: Padding(
        padding: const EdgeInsets.all(20),
        child: Container(
          width: double.infinity,
          height: 55,
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF00509D), Color(0xFF0075E1)]),
            borderRadius: BorderRadius.circular(15),
            boxShadow: [BoxShadow(color: const Color(0xFF00509D).withOpacity(0.4), blurRadius: 10, offset: const Offset(0, 5))],
          ),
          child: ElevatedButton(
            onPressed: _isLoading ? null : _createMatch,
            style: ElevatedButton.styleFrom(backgroundColor: Colors.transparent, shadowColor: Colors.transparent, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15))),
            child: _isLoading 
              ? const CircularProgressIndicator(color: Colors.white) 
              : const Text("Create Match", style: TextStyle(fontSize: 18, color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ),
      ),
    );
  }

  Widget _buildInput(BuildContext context, TextEditingController controller, String label, IconData icon, Color fill, Color text, {int maxLines = 1}) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      style: TextStyle(color: text),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: Colors.grey[500]),
        filled: true, fillColor: fill,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
        prefixIcon: Icon(icon, color: const Color(0xFF00509D)),
      ),
    );
  }

  Widget _buildCounter(BuildContext context, String label, int value, Function(int) onChanged) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    Color textColor = isDark ? Colors.white : Colors.black87;

    return Column(
      children: [
        Text(label, style: const TextStyle(fontSize: 14, color: Colors.grey, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 5),
          decoration: BoxDecoration(color: isDark ? Colors.grey[800] : const Color(0xFFF8F9FE), borderRadius: BorderRadius.circular(30)),
          child: Row(
            children: [
              IconButton(icon: const Icon(Icons.remove_circle, color: Colors.grey), onPressed: () => onChanged(value > 1 ? value - 1 : 1)),
              Text("$value", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: textColor)),
              IconButton(icon: const Icon(Icons.add_circle, color: Color(0xFF00C9A7)), onPressed: () => onChanged(value + 1)),
            ],
          ),
        )
      ],
    );
  }
}
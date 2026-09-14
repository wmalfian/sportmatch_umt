// File: lib/main_layout.dart
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'home_screen.dart';
import 'my_games_screen.dart';
import 'profile_screen.dart';
import 'host_match_sheet.dart'; 
import 'fancy_route.dart'; // <--- The animation import

class MainLayout extends StatefulWidget {
  const MainLayout({super.key});

  @override
  State<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends State<MainLayout> {
  final PageController _pageController = PageController();
  int _selectedIndex = 0;

  // 3 MAIN SCREENS
  final List<Widget> _screens = [
    const HomeScreen(),
    const MyGamesScreen(),
    const ProfileScreen(),
  ];

  void _onItemTapped(int index) {
    setState(() => _selectedIndex = index);
    _pageController.animateToPage(
      index,
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  void _onPageChanged(int index) {
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color navBgColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final Color selectedColor = const Color(0xFF00509D); 
    final Color unselectedColor = Colors.grey;
    final String currentUserId = FirebaseAuth.instance.currentUser?.uid ?? "";

    return Scaffold(
      body: PageView(
        controller: _pageController,
        onPageChanged: _onPageChanged,
        physics: const BouncingScrollPhysics(),
        children: _screens,
      ),
      
      // HOST BUTTON (Only shows when on Home Screen)
      floatingActionButton: _selectedIndex == 0 
          ? FloatingActionButton(
              onPressed: () async {
                // --- USE FANCY ROUTE FOR ANIMATION ---
                await Navigator.push(
                  context,
                  FancyRoute(page: const HostMatchScreen()), 
                );
              },
              backgroundColor: const Color(0xFF00509D), 
              child: const Icon(Icons.add, color: Colors.white),
            )
          : null,

      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: navBgColor,
          boxShadow: [BoxShadow(blurRadius: 20, color: Colors.black.withValues(alpha: 0.1))],
        ),
        child: BottomNavigationBar(
          backgroundColor: navBgColor,
          elevation: 0,
          currentIndex: _selectedIndex,
          onTap: _onItemTapped,
          type: BottomNavigationBarType.fixed,
          selectedItemColor: selectedColor,
          unselectedItemColor: unselectedColor,
          showUnselectedLabels: true,
          selectedLabelStyle: const TextStyle(fontWeight: FontWeight.bold),
          items: [
            const BottomNavigationBarItem(icon: Icon(Icons.home_outlined), activeIcon: Icon(Icons.home), label: 'Home'),
            const BottomNavigationBarItem(icon: Icon(Icons.calendar_today_outlined), activeIcon: Icon(Icons.calendar_today), label: 'My Games'),
            BottomNavigationBarItem(
              icon: StreamBuilder<DocumentSnapshot>(
                stream: FirebaseFirestore.instance.collection('users').doc(currentUserId).snapshots(),
                builder: (context, snapshot) {
                  Widget iconWidget = const Icon(Icons.person_outline);
                  if (snapshot.hasData && snapshot.data!.exists) {
                    var data = snapshot.data!.data() as Map<String, dynamic>;
                    if (data['photoUrl'] != null && data['photoUrl'] != "") {
                      iconWidget = Container(
                        width: 24, height: 24,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          image: DecorationImage(image: NetworkImage(data['photoUrl']), fit: BoxFit.cover),
                          border: _selectedIndex == 2 ? Border.all(color: selectedColor, width: 2) : null,
                        ),
                      );
                    }
                  }
                  return iconWidget;
                },
              ),
              activeIcon: const Icon(Icons.person),
              label: 'Account',
            ),
          ],
        ),
      ),
    );
  }
}

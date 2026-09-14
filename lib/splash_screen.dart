// File: lib/splash_screen.dart
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart'; 
import 'onboarding_screen.dart';
import 'main_layout.dart'; // <--- UPDATED: Import the new Swipe Layout

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _checkUserAndNavigate();
  }

  // Check if user is already logged in
  void _checkUserAndNavigate() async {
    // Wait 2 seconds for the logo effect (so it doesn't flash too fast)
    await Future.delayed(const Duration(seconds: 2));

    if (!mounted) return;

    // Ask Firebase: "Do we have a user?"
    User? user = FirebaseAuth.instance.currentUser;

    if (user != null) {
      // User is logged in -> Go to MainLayout (Swipeable Tabs)
      Navigator.pushReplacement(
        context, 
        MaterialPageRoute(builder: (context) => const MainLayout()) // <--- CHANGED HERE
      );
    } else {
      // No user -> Go to Onboarding
      Navigator.pushReplacement(
        context, 
        MaterialPageRoute(builder: (context) => const OnboardingScreen())
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF00509D), 
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(Icons.sports_handball, size: 60, color: Color(0xFF00509D)),
            ),
            const SizedBox(height: 20),
            const Text(
              "SportMatch UMT",
              style: TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 10),
            const CircularProgressIndicator(color: Colors.white),
          ],
        ),
      ),
    );
  }
}

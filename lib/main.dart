// File: lib/main.dart
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shared_preferences/shared_preferences.dart'; // <--- IMPORT THIS
import 'splash_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();

  // 1. LOAD SAVED THEME
  final prefs = await SharedPreferences.getInstance();
  final bool isDark = prefs.getBool('isDarkMode') ?? false; // Default to Light (false)

  // 2. APPLY SAVED THEME
  SportMatchApp.themeNotifier.value = isDark ? ThemeMode.dark : ThemeMode.light;

  // 3. LISTEN FOR CHANGES (Auto-Save)
  // Whenever the theme changes, this code runs to save it to storage
  SportMatchApp.themeNotifier.addListener(() async {
    final prefs = await SharedPreferences.getInstance();
    final bool isDarkMode = SportMatchApp.themeNotifier.value == ThemeMode.dark;
    await prefs.setBool('isDarkMode', isDarkMode);
  });

  runApp(const SportMatchApp());
}

class SportMatchApp extends StatelessWidget {
  const SportMatchApp({super.key});

  // Global Theme Notifier//just want to update repo
  static final ValueNotifier<ThemeMode> themeNotifier = ValueNotifier(ThemeMode.light);

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (context, mode, child) {
        return GestureDetector(
          onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
          child: MaterialApp(
            title: 'SportMatch UMT',
            debugShowCheckedModeBanner: false,

            // --- LIGHT THEME ---
            theme: ThemeData(
              brightness: Brightness.light,
              colorScheme: ColorScheme.fromSeed(
                seedColor: const Color(0xFF00509D), // UMT Blue
                secondary: const Color(0xFF00C9A7), // Teal
                surface: const Color(0xFFF8F9FE),   
              ),
              useMaterial3: true,
              scaffoldBackgroundColor: const Color(0xFFF8F9FE),
              appBarTheme: const AppBarTheme(
                backgroundColor: Colors.transparent,
                elevation: 0,
                iconTheme: IconThemeData(color: Colors.black),
              ),
            ),

            // --- DARK THEME ---
            darkTheme: ThemeData(
              brightness: Brightness.dark,
              colorScheme: ColorScheme.fromSeed(
                brightness: Brightness.dark,
                seedColor: const Color(0xFF00509D),
                primary: const Color(0xFF90CAF9),   
                secondary: const Color(0xFF00C9A7), 
                surface: const Color(0xFF1E293B),   
                onSurface: Colors.white,
              ),
              useMaterial3: true,
              scaffoldBackgroundColor: const Color(0xFF0F172A), 
              appBarTheme: const AppBarTheme(
                backgroundColor: Colors.transparent,
                elevation: 0,
                iconTheme: IconThemeData(color: Colors.white),
              ),
              
              cardTheme: const CardThemeData( 
                color: Color(0xFF1E293B), 
                elevation: 4,
                shadowColor: Colors.black, 
              ),
            ),

            themeMode: mode, 
            home: const SplashScreen(),
          ),
        );
      },
    );
  }
}

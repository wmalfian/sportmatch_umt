// File: lib/main.dart
import 'dart:async';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'splash_screen.dart';
import 'services/push_notification_service.dart';
import 'services/reminder_service.dart';
import 'theme/app_theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Friendly fallback UI if any widget throws during build in release mode.
  ErrorWidget.builder = (FlutterErrorDetails details) {
    return Material(
      color: AppTheme.lightBg,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 48,
                color: AppTheme.danger,
              ),
              const SizedBox(height: 12),
              const Text(
                'Something went wrong',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              Text(
                kDebugMode
                    ? details.exceptionAsString()
                    : 'Please restart or try again.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.grey),
              ),
            ],
          ),
        ),
      ),
    );
  };

  try {
    await Firebase.initializeApp();

    // Record uncaught Flutter & async errors in release/profile builds.
    if (!kDebugMode) {
      FlutterError.onError =
          FirebaseCrashlytics.instance.recordFlutterFatalError;
      PlatformDispatcher.instance.onError = (error, stack) {
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
        return true;
      };
    }

    // Initialize FCM & local reminders in background so startup never blocks.
    unawaited(PushNotificationService.initialize());
    unawaited(ReminderService.initialize());
  } catch (e) {
    debugPrint('Firebase init error: $e');
  }

  try {
    final prefs = await SharedPreferences.getInstance();
    final bool isDark = prefs.getBool('isDarkMode') ?? false;
    SportMatchApp.themeNotifier.value =
        isDark ? ThemeMode.dark : ThemeMode.light;

    SportMatchApp.themeNotifier.addListener(() async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final bool isDarkMode =
            SportMatchApp.themeNotifier.value == ThemeMode.dark;
        await prefs.setBool('isDarkMode', isDarkMode);
      } catch (e) {
        debugPrint('Theme save error: $e');
      }
    });
  } catch (e) {
    debugPrint('Theme prefs error: $e');
  }

  runApp(const SportMatchApp());
}

class SportMatchApp extends StatelessWidget {
  const SportMatchApp({super.key});

  static final ValueNotifier<ThemeMode> themeNotifier =
      ValueNotifier(ThemeMode.light);

  static FirebaseAnalyticsObserver? _analyticsObserver() {
    try {
      if (Firebase.apps.isEmpty) return null;
      return FirebaseAnalyticsObserver(analytics: FirebaseAnalytics.instance);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final observer = _analyticsObserver();

    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (context, mode, child) {
        return GestureDetector(
          onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
          child: MaterialApp(
            title: 'SportMatch',
            debugShowCheckedModeBanner: false,
            navigatorObservers: [
              ?observer,
            ],
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: mode,
            home: const SplashScreen(),
          ),
        );
      },
    );
  }
}

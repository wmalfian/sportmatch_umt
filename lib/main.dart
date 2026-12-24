import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sportmatch_umt/app/app.dart';
import 'package:sportmatch_umt/core/routing/fancy_route.dart';
import 'package:sportmatch_umt/core/services/deep_link_service.dart';
import 'package:sportmatch_umt/core/services/push_notification_service.dart';
import 'package:sportmatch_umt/core/services/reminder_service.dart';
import 'package:sportmatch_umt/core/theme/app_theme.dart';
import 'package:sportmatch_umt/features/matches/screens/match_details_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Friendly fallback UI if any widget throws during build in release mode.
  ErrorWidget.builder = (FlutterErrorDetails details) {
    final bool isDark =
        SportMatchApp.themeNotifier.value == ThemeMode.dark;
    return Material(
      color: isDark ? AppTheme.darkBg : AppTheme.lightBg,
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
              Text(
                'Something went wrong',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : AppTheme.lightText,
                ),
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

    // Initialize FCM then local reminders sequentially in background so
    // startup never blocks and OS permission prompts do not overlap.
    unawaited(
      DeepLinkService.initialize(
        onMatchLink: PushNotificationService.queueOrOpenMatch,
      ),
    );
    unawaited(
      PushNotificationService.initialize(
        navigatorKey: SportMatchApp.navigatorKey,
        buildMatchDetailsRoute: (match) =>
            FancyRoute(page: MatchDetailsScreen(match: match)),
      ).then((_) {
        return ReminderService.initialize(
          onNotificationTap: PushNotificationService.queueOrOpenMatch,
          requestPermission: true,
        );
      }),
    );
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

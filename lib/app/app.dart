import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:sportmatch_umt/core/theme/app_theme.dart';
import 'package:sportmatch_umt/features/auth/screens/splash_screen.dart';

/// Root MaterialApp shell managing global navigation, route observation,
/// analytics tracking, and light/dark theme state.
class SportMatchApp extends StatelessWidget {
  const SportMatchApp({super.key});

  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();
  static final RouteObserver<ModalRoute<void>> routeObserver =
      RouteObserver<ModalRoute<void>>();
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
            navigatorKey: navigatorKey,
            debugShowCheckedModeBanner: false,
            navigatorObservers: [
              routeObserver,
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

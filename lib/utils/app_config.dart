/// Application configuration values.
///
/// Pass `--dart-define=GOOGLE_MAPS_API_KEY=...` in CI/release builds to override
/// the default key without modifying source files.
class AppConfig {
  static const String googleMapsApiKey = String.fromEnvironment(
    'GOOGLE_MAPS_API_KEY',
    defaultValue: 'AIzaSyDiZX8ENtf3EYzDrhUy2Pn5fuk50BrNfrg',
  );

  // Default fallback map center (Kuala Lumpur) when location is unavailable.
  static const double defaultLatitude = 3.1390;
  static const double defaultLongitude = 101.6869;

  // Default phone dial code prefix for registration.
  static const String defaultCountryDialCode = '+60';
}

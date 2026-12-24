import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Listens for incoming `sportmatch://match/<id>` OS deep links via the
/// platform channel and forwards parsed match IDs to [onMatchLink].
class DeepLinkService {
  static const MethodChannel _channel =
      MethodChannel('com.sportmatch.app/deep_link');
  static bool _initialized = false;
  static void Function(String matchId)? _onMatchLink;

  static Future<void> initialize({
    required void Function(String matchId) onMatchLink,
  }) async {
    _onMatchLink = onMatchLink;
    if (_initialized) return;
    _initialized = true;

    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onDeepLink' && call.arguments is String) {
        _handleLink(call.arguments as String);
      }
    });

    try {
      final initialLink = await _channel.invokeMethod<String>('getInitialLink');
      if (initialLink != null && initialLink.isNotEmpty) {
        _handleLink(initialLink);
      }
    } on MissingPluginException {
      // Ignored on platforms/tests without the native channel registered.
    } catch (e) {
      debugPrint('DeepLinkService init skipped: $e');
    }
  }

  /// Extracts a match ID from `sportmatch://match/<id>` URLs.
  static String? parseMatchIdFromUri(String rawLink) {
    final uri = Uri.tryParse(rawLink.trim());
    if (uri == null || uri.scheme.toLowerCase() != 'sportmatch') {
      return null;
    }
    if (uri.host.toLowerCase() == 'match' && uri.pathSegments.isNotEmpty) {
      final id = uri.pathSegments.first.trim();
      return id.isEmpty ? null : id;
    }
    return null;
  }

  static void _handleLink(String rawLink) {
    final matchId = parseMatchIdFromUri(rawLink);
    if (matchId != null) {
      _onMatchLink?.call(matchId);
    }
  }
}

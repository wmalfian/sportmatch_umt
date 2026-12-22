import 'dart:convert';
import 'dart:typed_data';

/// URL and Base64 data-URI helpers for profile images.
class UrlUtils {
  static bool isValidHttpUrl(String? url) {
    if (url == null) return false;
    final trimmed = url.trim();
    return trimmed.startsWith('http://') || trimmed.startsWith('https://');
  }

  static bool isDataImageUrl(String? url) {
    if (url == null) return false;
    final trimmed = url.trim();
    return trimmed.startsWith('data:image/') && trimmed.contains(';base64,');
  }

  static Uint8List? decodeDataImage(String? url) {
    if (!isDataImageUrl(url)) return null;
    try {
      final base64Part = url!.split(';base64,').last.trim();
      if (base64Part.isEmpty) return null;
      return base64Decode(base64Part);
    } catch (_) {
      return null;
    }
  }
}

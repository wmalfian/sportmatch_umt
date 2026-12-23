import 'dart:typed_data';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:sportmatch_umt/core/theme/app_theme.dart';
import 'package:sportmatch_umt/core/utils/url_utils.dart';

/// Displays a circular user avatar supporting Base64 data URIs (for Spark-plan
/// Firestore storage), HTTPS URLs, and graceful icon/initial fallbacks.
class UserAvatar extends StatefulWidget {
  final String? photoUrl;
  final double size;
  final String? fallbackInitial;
  final Color? borderColor;
  final double borderWidth;
  final Color? backgroundColor;
  final double? iconSize;
  final Color? iconColor;

  const UserAvatar({
    super.key,
    required this.photoUrl,
    required this.size,
    this.fallbackInitial,
    this.borderColor,
    this.borderWidth = 0,
    this.backgroundColor,
    this.iconSize,
    this.iconColor,
  });

  @override
  State<UserAvatar> createState() => _UserAvatarState();
}

class _UserAvatarState extends State<UserAvatar> {
  Uint8List? _cachedMemoryBytes;
  bool _isHttp = false;

  @override
  void initState() {
    super.initState();
    _decodePhoto();
  }

  @override
  void didUpdateWidget(covariant UserAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.photoUrl != widget.photoUrl) {
      _decodePhoto();
    }
  }

  void _decodePhoto() {
    _cachedMemoryBytes = UrlUtils.decodeDataImage(widget.photoUrl);
    _isHttp = _cachedMemoryBytes == null && UrlUtils.isValidHttpUrl(widget.photoUrl);
  }

  Widget _buildFallback(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final initial = widget.fallbackInitial?.trim();
    if (initial != null && initial.isNotEmpty) {
      return Center(
        child: Text(
          initial[0].toUpperCase(),
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: isDark ? Colors.white : AppTheme.primary,
            fontSize: widget.size * 0.38,
          ),
        ),
      );
    }
    return Icon(
      Icons.person_rounded,
      size: widget.iconSize ?? widget.size * 0.54,
      color: widget.iconColor ?? (isDark ? Colors.white70 : Colors.grey[600]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    Widget imageChild;
    if (_cachedMemoryBytes != null) {
      imageChild = Image.memory(
        _cachedMemoryBytes!,
        width: widget.size,
        height: widget.size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _buildFallback(context),
      );
    } else if (_isHttp) {
      imageChild = CachedNetworkImage(
        imageUrl: widget.photoUrl!.trim(),
        width: widget.size,
        height: widget.size,
        fit: BoxFit.cover,
        memCacheWidth: (widget.size * 2.5).round(),
        memCacheHeight: (widget.size * 2.5).round(),
        placeholder: (_, _) => const Center(
          child: SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
        errorWidget: (_, _, _) => _buildFallback(context),
      );
    } else {
      imageChild = _buildFallback(context);
    }

    return Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: widget.backgroundColor ??
            (isDark ? const Color(0xFF262B36) : Colors.grey[200]),
        border: widget.borderColor != null && widget.borderWidth > 0
            ? Border.all(color: widget.borderColor!, width: widget.borderWidth)
            : null,
      ),
      child: ClipOval(child: imageChild),
    );
  }
}

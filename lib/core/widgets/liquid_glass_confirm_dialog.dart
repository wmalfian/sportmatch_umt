import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:sportmatch_umt/core/theme/app_theme.dart';

enum ConfirmTone { primary, accent, warning, danger }

/// Displays a frosted Liquid Glass confirmation modal dialog and returns `true`
/// if confirmed, or `false` if cancelled/dismissed.
Future<bool> showLiquidGlassConfirmModal(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Cancel',
  IconData icon = Icons.help_outline_rounded,
  ConfirmTone tone = ConfirmTone.primary,
}) async {
  final result = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (dialogContext, _, _) => LiquidGlassConfirmModal(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      icon: icon,
      tone: tone,
    ),
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.92, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
  return result == true;
}

/// Reusable frosted Liquid Glass confirmation modal dialog.
class LiquidGlassConfirmModal extends StatelessWidget {
  final String title;
  final String message;
  final String confirmLabel;
  final String cancelLabel;
  final IconData icon;
  final ConfirmTone tone;

  const LiquidGlassConfirmModal({
    super.key,
    required this.title,
    required this.message,
    required this.confirmLabel,
    this.cancelLabel = 'Cancel',
    this.icon = Icons.help_outline_rounded,
    this.tone = ConfirmTone.primary,
  });

  Color _toneColor(bool isDark) {
    switch (tone) {
      case ConfirmTone.danger:
        return AppTheme.danger;
      case ConfirmTone.warning:
        return AppTheme.warning;
      case ConfirmTone.accent:
        return isDark ? AppTheme.accent : AppTheme.accentDeep;
      case ConfirmTone.primary:
        return isDark ? AppTheme.primaryDarkMode : AppTheme.primary;
    }
  }

  List<Color> _confirmGradient(bool isDark) {
    switch (tone) {
      case ConfirmTone.danger:
        return const [Color(0xFFEF4444), Color(0xFFB91C1C)];
      case ConfirmTone.warning:
        return const [Color(0xFFF59E0B), Color(0xFFD97706)];
      case ConfirmTone.accent:
        return const [Color(0xFFF25C2A), Color(0xFFD94111)];
      case ConfirmTone.primary:
        return isDark
            ? const [AppTheme.accent, AppTheme.accentDeep]
            : const [Color(0xFF1E222D), Color(0xFF111318)];
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color subColor = isDark ? Colors.white70 : const Color(0xFF475569);
    final Color toneColor = _toneColor(isDark);

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Material(
            color: Colors.transparent,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                child: Container(
                  padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: isDark
                          ? [
                              AppTheme.darkSurface.withValues(alpha: 0.94),
                              const Color(0xFF0F1218).withValues(alpha: 0.96),
                            ]
                          : [
                              Colors.white.withValues(alpha: 0.92),
                              const Color(0xFFF6F5F2).withValues(alpha: 0.95),
                            ],
                    ),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.20)
                          : Colors.white.withValues(alpha: 0.95),
                      width: 1.3,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: isDark ? 0.55 : 0.16,
                        ),
                        blurRadius: 28,
                        offset: const Offset(0, 14),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: toneColor.withValues(alpha: 0.14),
                          border: Border.all(
                            color: toneColor.withValues(alpha: 0.30),
                          ),
                        ),
                        child: Icon(icon, size: 26, color: toneColor),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          color: textColor,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        message,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.8,
                          height: 1.45,
                          color: subColor,
                        ),
                      ),
                      const SizedBox(height: 22),
                      Row(
                        children: [
                          Expanded(
                            child: TextButton(
                              onPressed: () => Navigator.pop(context, false),
                              style: TextButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 13),
                                backgroundColor: isDark
                                    ? Colors.white.withValues(alpha: 0.08)
                                    : Colors.black.withValues(alpha: 0.05),
                                foregroundColor: textColor,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                              ),
                              child: Text(
                                cancelLabel,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: _confirmGradient(isDark),
                                ),
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: [
                                  BoxShadow(
                                    color: _confirmGradient(isDark)
                                        .first
                                        .withValues(alpha: 0.32),
                                    blurRadius: 12,
                                    offset: const Offset(0, 5),
                                  ),
                                ],
                              ),
                              child: TextButton(
                                onPressed: () => Navigator.pop(context, true),
                                style: TextButton.styleFrom(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 13),
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                ),
                                child: Text(
                                  confirmLabel,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

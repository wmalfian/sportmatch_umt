import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:sportmatch_umt/core/theme/app_theme.dart';

/// Editorial Liquid Glass canvas with warm architectural depth (sand, soft
/// terracotta glow, and slate shadow) so translucent glass cards visibly
/// refract and shine without looking like generic neon AI templates.
class LiquidGlassBackground extends StatelessWidget {
  final Widget child;

  const LiquidGlassBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Stack(
      children: [
        RepaintBoundary(
          child: Stack(
            children: [
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isDark
                        ? const [
                            Color(0xFF0A0C10),
                            Color(0xFF13161E),
                            Color(0xFF0D0F14),
                          ]
                        : const [
                            Color(0xFFEAE7E0),
                            Color(0xFFF4F2EC),
                            Color(0xFFE7E5DF),
                          ],
                  ),
                ),
              ),
              // Warm terracotta top-right light pool
              Positioned(
                top: -90,
                right: -80,
                child: _TonalLightPool(
                  size: 340,
                  color: isDark
                      ? AppTheme.accent.withValues(alpha: 0.22)
                      : AppTheme.accent.withValues(alpha: 0.14),
                ),
              ),
              // Cool pewter/graphite mid-left depth pool
              Positioned(
                top: 220,
                left: -110,
                child: _TonalLightPool(
                  size: 360,
                  color: isDark
                      ? const Color(0xFF94A3B8).withValues(alpha: 0.12)
                      : const Color(0xFF64748B).withValues(alpha: 0.14),
                ),
              ),
              // Warm sand bottom-right reflection
              Positioned(
                bottom: -110,
                right: -40,
                child: _TonalLightPool(
                  size: 340,
                  color: isDark
                      ? const Color(0xFFD97706).withValues(alpha: 0.14)
                      : const Color(0xFFD6B995).withValues(alpha: 0.28),
                ),
              ),
            ],
          ),
        ),
        child,
      ],
    );
  }
}

class _TonalLightPool extends StatelessWidget {
  final double size;
  final Color color;

  const _TonalLightPool({required this.size, required this.color});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: [
              color,
              color.withValues(alpha: color.a * 0.35),
              color.withValues(alpha: 0.0),
            ],
            stops: const [0.0, 0.5, 1.0],
          ),
        ),
      ),
    );
  }
}

/// Translucent Liquid Glass container with specular highlight border and subtle
/// inner gradient sheen. Set [enableBlur] to `true` only for static floating
/// chrome; keep `false` (default) for scrolling list items to avoid GPU blur jank.
class LiquidGlassCard extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double blurSigma;
  final bool enableBlur;
  final VoidCallback? onTap;
  final Color? tintColor;
  final Border? customBorder;

  const LiquidGlassCard({
    super.key,
    required this.child,
    this.borderRadius = 24,
    this.padding,
    this.margin,
    this.blurSigma = 16,
    this.enableBlur = false,
    this.onTap,
    this.tintColor,
    this.customBorder,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(borderRadius);

    final List<Color> glassColors = tintColor != null
        ? [
            tintColor!.withValues(alpha: isDark ? 0.22 : 0.15),
            tintColor!.withValues(alpha: isDark ? 0.10 : 0.06),
          ]
        : (isDark
            ? [
                Colors.white.withValues(alpha: enableBlur ? 0.14 : 0.11),
                Colors.white.withValues(alpha: enableBlur ? 0.06 : 0.04),
              ]
            : [
                Colors.white.withValues(alpha: enableBlur ? 0.72 : 0.78),
                Colors.white.withValues(alpha: enableBlur ? 0.46 : 0.52),
              ]);

    final BoxDecoration glassDecoration = BoxDecoration(
      borderRadius: radius,
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: glassColors,
      ),
      border: customBorder ??
          Border.all(
            color: tintColor != null
                ? tintColor!.withValues(alpha: isDark ? 0.40 : 0.32)
                : (isDark
                    ? Colors.white.withValues(alpha: 0.16)
                    : Colors.white.withValues(alpha: 0.92)),
            width: 1.15,
          ),
      boxShadow: [
        BoxShadow(
          color: isDark
              ? Colors.black.withValues(alpha: 0.28)
              : const Color(0xFF111318).withValues(alpha: 0.055),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
      ],
    );

    Widget content = Container(
      decoration: glassDecoration,
      child: onTap != null
          ? Material(
              color: Colors.transparent,
              borderRadius: radius,
              child: InkWell(
                onTap: onTap,
                borderRadius: radius,
                child: Padding(
                  padding: padding ?? EdgeInsets.zero,
                  child: child,
                ),
              ),
            )
          : Padding(
              padding: padding ?? EdgeInsets.zero,
              child: child,
            ),
    );

    if (enableBlur) {
      content = ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: content,
        ),
      );
    } else {
      content = ClipRRect(
        borderRadius: radius,
        child: content,
      );
    }

    if (margin != null) {
      return Container(margin: margin, child: content);
    }
    return content;
  }
}

/// Primary gradient CTA button with subtle specular top edge and glow.
class LiquidGlassButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final IconData? icon;
  final List<Color>? colors;
  final double height;

  const LiquidGlassButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.icon,
    this.colors,
    this.height = 54,
  });

  @override
  Widget build(BuildContext context) {
    final bool disabled = onPressed == null && !isLoading;
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final List<Color> gradientColors = disabled
        ? [Colors.grey.shade500, Colors.grey.shade600]
        : (colors ??
            (isDark
                ? const [Color(0xFFF25C2A), Color(0xFFD94111)]
                : const [AppTheme.primary, AppTheme.primaryBright]));

    return Container(
      width: double.infinity,
      height: height,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: gradientColors,
        ),
        borderRadius: BorderRadius.circular(14),
        boxShadow: disabled
            ? null
            : [
                BoxShadow(
                  color: gradientColors.first.withValues(alpha: 0.18),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: ElevatedButton(
        onPressed: isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
        child: isLoading
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2.5,
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, color: Colors.white, size: 20),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

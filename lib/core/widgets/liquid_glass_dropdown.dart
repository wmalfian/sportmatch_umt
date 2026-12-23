import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:sportmatch_umt/core/theme/app_theme.dart';

/// Option model for [LiquidGlassDropdown].
class LiquidGlassDropdownOption<T> {
  final T value;
  final String label;
  final String? subtitle;
  final IconData? icon;

  const LiquidGlassDropdownOption({
    required this.value,
    required this.label,
    this.subtitle,
    this.icon,
  });
}

/// Specialized Liquid Glass selector widget replacing default Material
/// dropdown popups with a frosted translucent bottom-sheet picker.
class LiquidGlassDropdown<T> extends StatelessWidget {
  final T value;
  final List<LiquidGlassDropdownOption<T>> options;
  final ValueChanged<T> onChanged;
  final String labelText;
  final String? hintText;
  final String? helperText;
  final String? sheetTitle;
  final IconData? prefixIcon;
  final bool enabled;

  const LiquidGlassDropdown({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    required this.labelText,
    this.hintText,
    this.helperText,
    this.sheetTitle,
    this.prefixIcon,
    this.enabled = true,
  });

  LiquidGlassDropdownOption<T>? _selectedOption() {
    for (final option in options) {
      if (option.value == value) return option;
    }
    return null;
  }

  /// Internal modal opener using an option index so nullable T values (like
  /// `null` for "Any distance") remain distinct from dismissing the sheet.
  Future<void> _openPicker(BuildContext context) async {
    if (!enabled) return;
    FocusManager.instance.primaryFocus?.unfocus();

    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color subColor = isDark ? Colors.white70 : const Color(0xFF475569);

    final int? pickedIndex = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        final double maxHeight = MediaQuery.of(sheetContext).size.height * 0.65;
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
            child: Container(
              constraints: BoxConstraints(maxHeight: maxHeight),
              padding: EdgeInsets.fromLTRB(
                20,
                12,
                20,
                MediaQuery.of(sheetContext).padding.bottom + 20,
              ),
              decoration: BoxDecoration(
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
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(28)),
                border: Border(
                  top: BorderSide(
                    color: Colors.white.withValues(alpha: isDark ? 0.20 : 0.95),
                    width: 1.2,
                  ),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.24)
                            : Colors.black.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      if (prefixIcon != null) ...[
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppTheme.accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Icon(
                            prefixIcon,
                            size: 18,
                            color: isDark
                                ? AppTheme.accent
                                : AppTheme.accentDeep,
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Text(
                          sheetTitle ?? labelText,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                            color: textColor,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close_rounded, color: subColor),
                        onPressed: () => Navigator.pop(sheetContext),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: options.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final option = options[index];
                        final bool isSelected = option.value == value;
                        return InkWell(
                          borderRadius: BorderRadius.circular(18),
                          onTap: () => Navigator.pop(sheetContext, index),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 13,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              color: isSelected
                                  ? AppTheme.accent.withValues(
                                      alpha: isDark ? 0.18 : 0.11,
                                    )
                                  : (isDark
                                      ? Colors.white.withValues(alpha: 0.05)
                                      : Colors.white.withValues(alpha: 0.65)),
                              border: Border.all(
                                color: isSelected
                                    ? AppTheme.accent.withValues(alpha: 0.75)
                                    : (isDark
                                        ? Colors.white.withValues(alpha: 0.10)
                                        : AppTheme.lightBorder),
                                width: isSelected ? 1.4 : 1.0,
                              ),
                            ),
                            child: Row(
                              children: [
                                if (option.icon != null) ...[
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? AppTheme.accent
                                              .withValues(alpha: 0.18)
                                          : (isDark
                                              ? Colors.white
                                                  .withValues(alpha: 0.08)
                                              : Colors.black
                                                  .withValues(alpha: 0.05)),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      option.icon,
                                      size: 18,
                                      color: isSelected
                                          ? (isDark
                                              ? AppTheme.accent
                                              : AppTheme.accentDeep)
                                          : subColor,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                ],
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        option.label,
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: isSelected
                                              ? FontWeight.w800
                                              : FontWeight.w600,
                                          color: textColor,
                                        ),
                                      ),
                                      if (option.subtitle != null) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          option.subtitle!,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: subColor,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Icon(
                                  isSelected
                                      ? Icons.check_circle_rounded
                                      : Icons.circle_outlined,
                                  size: 20,
                                  color: isSelected
                                      ? (isDark
                                          ? AppTheme.accent
                                          : AppTheme.accentDeep)
                                      : subColor.withValues(alpha: 0.35),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (pickedIndex != null &&
        pickedIndex >= 0 &&
        pickedIndex < options.length) {
      onChanged(options[pickedIndex].value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final Color textColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final Color subColor = isDark ? Colors.white70 : const Color(0xFF475569);
    final selected = _selectedOption();

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: enabled ? () => _openPicker(context) : null,
      child: InputDecorator(
        isEmpty: false,
        decoration: InputDecoration(
          labelText: labelText,
          helperText: helperText,
          prefixIcon: prefixIcon != null ? Icon(prefixIcon) : null,
          suffixIcon: Container(
            margin: const EdgeInsets.only(right: 10),
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : Colors.black.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 18,
              color: enabled ? subColor : subColor.withValues(alpha: 0.4),
            ),
          ),
          suffixIconConstraints: const BoxConstraints(
            minWidth: 36,
            minHeight: 28,
          ),
        ),
        child: Text(
          selected?.label ?? (hintText ?? 'Select'),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: selected != null
                ? (enabled ? textColor : subColor)
                : subColor.withValues(alpha: 0.7),
          ),
        ),
      ),
    );
  }
}

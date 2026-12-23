import 'package:flutter/material.dart';
import 'package:sportmatch_umt/core/theme/app_theme.dart';

/// Centralized SnackBar helper to avoid repeating ScaffoldMessenger boilerplate.
class AppSnackBar {
  static void show(
    BuildContext context,
    String message, {
    Color? backgroundColor,
  }) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: backgroundColor,
      ),
    );
  }

  static void success(BuildContext context, String message) =>
      show(context, message, backgroundColor: AppTheme.accentDeep);

  static void warning(BuildContext context, String message) =>
      show(context, message, backgroundColor: AppTheme.warning);

  static void error(BuildContext context, String message) =>
      show(context, message, backgroundColor: AppTheme.danger);
}

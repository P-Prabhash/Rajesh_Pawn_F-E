// lib/widgets/app_notification.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../config/theme.dart';

enum AppNotificationType {
  error,
  warning,
  validation,
  duplicate,
  info,
  success,
}

class AppNotification {
  static String _lastMessage = '';
  static DateTime? _lastTime;

  static String sanitizeErrorMessage(String rawMessage) {
    final clean = rawMessage.replaceFirst('Exception: ', '').trim();
    final lower = clean.toLowerCase();

    if (lower.contains('mobile') &&
        (lower.contains('already') ||
            lower.contains('duplicate') ||
            lower.contains('exists') ||
            lower.contains('registered'))) {
      return 'This mobile number is already registered. Please search for the existing customer instead of creating a duplicate record.';
    }
    if (lower.contains('aadhaar') &&
        (lower.contains('already') ||
            lower.contains('duplicate') ||
            lower.contains('exists'))) {
      return 'This Aadhaar number is already registered. Please verify customer records.';
    }
    if (lower.contains('pan') &&
        (lower.contains('already') ||
            lower.contains('duplicate') ||
            lower.contains('exists'))) {
      return 'This PAN number is already registered. Please verify customer records.';
    }
    if (lower.contains('loan') &&
        (lower.contains('already') ||
            lower.contains('duplicate') ||
            lower.contains('exists'))) {
      return 'This loan number is already assigned. A new system number will be auto-generated.';
    }
    if (lower.contains('receipt') &&
        (lower.contains('already') ||
            lower.contains('duplicate') ||
            lower.contains('exists'))) {
      return 'This receipt or payment reference number has already been recorded.';
    }
    if (lower.contains('released') &&
        (lower.contains('already') || lower.contains('collateral'))) {
      return 'This gold collateral item has already been released.';
    }

    if (lower.contains('sql') ||
        lower.contains('database') ||
        lower.contains('syntax error') ||
        lower.contains('mysql') ||
        lower.contains('table')) {
      return 'A database communication error occurred. Please try again or contact system support.';
    }

    return clean;
  }

  static void show({
    required BuildContext context,
    required String message,
    String? title,
    AppNotificationType type = AppNotificationType.info,
    Duration? duration,
  }) {
    final cleanMsg = sanitizeErrorMessage(message);
    if (cleanMsg.isEmpty) return;

    // Deduplication check: ignore if exact same message within 2 seconds
    final now = DateTime.now();
    if (_lastMessage == cleanMsg &&
        _lastTime != null &&
        now.difference(_lastTime!) < const Duration(seconds: 2)) {
      return;
    }
    _lastMessage = cleanMsg;
    _lastTime = now;

    IconData icon;
    Color primaryColor;
    Color bgColor;
    Color borderColor;
    String defaultTitle;

    switch (type) {
      case AppNotificationType.error:
        icon = Icons.error_outline_rounded;
        primaryColor = AppTheme.statusDanger;
        bgColor = const Color(0xFFFEF2F2);
        borderColor = const Color(0xFFFCA5A5);
        defaultTitle = 'Error';
        break;
      case AppNotificationType.warning:
        icon = Icons.warning_amber_rounded;
        primaryColor = const Color(0xFFD97706);
        bgColor = const Color(0xFFFFFBEB);
        borderColor = const Color(0xFFFCD34D);
        defaultTitle = 'Warning';
        break;
      case AppNotificationType.duplicate:
        icon = Icons.copy_outlined;
        primaryColor = const Color(0xFFD97706);
        bgColor = const Color(0xFFFFFBEB);
        borderColor = const Color(0xFFFCD34D);
        defaultTitle = 'Customer Already Exists';
        break;
      case AppNotificationType.validation:
        icon = Icons.assignment_late_outlined;
        primaryColor = const Color(0xFFB45309);
        bgColor = const Color(0xFFFFFBEB);
        borderColor = const Color(0xFFFDE68A);
        defaultTitle = 'Validation Required';
        break;
      case AppNotificationType.success:
        icon = Icons.check_circle_outline_rounded;
        primaryColor = const Color(0xFF065F46);
        bgColor = const Color(0xFFECFDF5);
        borderColor = const Color(0xFFA7F3D0);
        defaultTitle = 'Success';
        break;
      case AppNotificationType.info:
        icon = Icons.info_outline_rounded;
        primaryColor = const Color(0xFF2563EB);
        bgColor = const Color(0xFFEFF6FF);
        borderColor = const Color(0xFFBFDBFE);
        defaultTitle = 'Notice';
        break;
    }

    final displayTitle = title ?? defaultTitle;

    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => AppNotificationPopupDialog(
        title: displayTitle,
        message: cleanMsg,
        icon: icon,
        primaryColor: primaryColor,
        bgColor: bgColor,
        borderColor: borderColor,
      ),
    );
  }

  static void error(BuildContext context, String message, {String? title}) {
    show(
      context: context,
      message: message,
      title: title,
      type: AppNotificationType.error,
    );
  }

  static void warning(BuildContext context, String message, {String? title}) {
    show(
      context: context,
      message: message,
      title: title,
      type: AppNotificationType.warning,
    );
  }

  static void duplicate(BuildContext context, String message, {String? title}) {
    show(
      context: context,
      message: message,
      title: title ?? 'Customer Already Exists',
      type: AppNotificationType.duplicate,
    );
  }

  static void validation(BuildContext context, String message, {String? title}) {
    show(
      context: context,
      message: message,
      title: title,
      type: AppNotificationType.validation,
    );
  }

  static void success(BuildContext context, String message, {String? title}) {
    show(
      context: context,
      message: message,
      title: title,
      type: AppNotificationType.success,
    );
  }

  static void info(BuildContext context, String message, {String? title}) {
    show(
      context: context,
      message: message,
      title: title,
      type: AppNotificationType.info,
    );
  }
}

class AppNotificationPopupDialog extends StatelessWidget {
  final String title;
  final String message;
  final IconData icon;
  final Color primaryColor;
  final Color bgColor;
  final Color borderColor;

  const AppNotificationPopupDialog({
    super.key,
    required this.title,
    required this.message,
    required this.icon,
    required this.primaryColor,
    required this.bgColor,
    required this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 600;

    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      elevation: 12,
      backgroundColor: Colors.white,
      child: Container(
        constraints: BoxConstraints(maxWidth: isMobile ? 320 : 400),
        padding: EdgeInsets.all(isMobile ? 20 : 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Icon Badge
            Container(
              width: isMobile ? 52 : 60,
              height: isMobile ? 52 : 60,
              decoration: BoxDecoration(
                color: primaryColor.withValues(alpha: 0.12),
                shape: BoxShape.circle,
                border: Border.all(
                  color: primaryColor.withValues(alpha: 0.35),
                  width: 1.5,
                ),
              ),
              child: Center(
                child: Icon(
                  icon,
                  color: primaryColor,
                  size: isMobile ? 30 : 36,
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Title
            Text(
              title,
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: isMobile ? 17 : 19,
                fontWeight: FontWeight.bold,
                color: AppTheme.darkNavy,
              ),
            ),
            const SizedBox(height: 8),

            // Message Body
            Text(
              message,
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: isMobile ? 13 : 14,
                color: const Color(0xFF475569),
                height: 1.4,
              ),
            ),
            const SizedBox(height: 22),

            // OK / Dismiss Button
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: primaryColor,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  elevation: 0,
                ),
                child: Text(
                  'OK',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13.5,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

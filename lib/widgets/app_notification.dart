// lib/widgets/app_notification.dart

import 'dart:async';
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
  static OverlayEntry? _activeOverlay;
  static Timer? _activeTimer;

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
    Duration defaultDuration;

    switch (type) {
      case AppNotificationType.error:
        icon = Icons.error_outline_rounded;
        primaryColor = AppTheme.statusDanger;
        bgColor = const Color(0xFFFEF2F2);
        borderColor = const Color(0xFFFCA5A5);
        defaultTitle = 'Error';
        defaultDuration = const Duration(seconds: 6);
        break;
      case AppNotificationType.warning:
        icon = Icons.warning_amber_rounded;
        primaryColor = const Color(0xFFD97706);
        bgColor = const Color(0xFFFFFBEB);
        borderColor = const Color(0xFFFCD34D);
        defaultTitle = 'Warning';
        defaultDuration = const Duration(seconds: 5);
        break;
      case AppNotificationType.duplicate:
        icon = Icons.copy_outlined;
        primaryColor = const Color(0xFFD97706);
        bgColor = const Color(0xFFFFFBEB);
        borderColor = const Color(0xFFFCD34D);
        defaultTitle = 'Customer Already Exists';
        defaultDuration = const Duration(seconds: 6);
        break;
      case AppNotificationType.validation:
        icon = Icons.assignment_late_outlined;
        primaryColor = const Color(0xFFB45309);
        bgColor = const Color(0xFFFFFBEB);
        borderColor = const Color(0xFFFDE68A);
        defaultTitle = 'Validation Required';
        defaultDuration = const Duration(seconds: 4);
        break;
      case AppNotificationType.success:
        icon = Icons.check_circle_outline_rounded;
        primaryColor = const Color(0xFF065F46);
        bgColor = const Color(0xFFECFDF5);
        borderColor = const Color(0xFFA7F3D0);
        defaultTitle = 'Success';
        defaultDuration = const Duration(seconds: 4);
        break;
      case AppNotificationType.info:
        icon = Icons.info_outline_rounded;
        primaryColor = const Color(0xFF2563EB);
        bgColor = const Color(0xFFEFF6FF);
        borderColor = const Color(0xFFBFDBFE);
        defaultTitle = 'Notice';
        defaultDuration = const Duration(seconds: 4);
        break;
    }

    final displayTitle = title ?? defaultTitle;
    final displayDuration = duration ?? defaultDuration;

    _dismissCurrent();

    final overlayState = Overlay.of(context, rootOverlay: true);

    late OverlayEntry overlayEntry;
    overlayEntry = OverlayEntry(
      builder: (context) {
        final mediaQuery = MediaQuery.of(context);
        final screenWidth = mediaQuery.size.width;
        final isMobile = screenWidth < 600;

        return Positioned(
          top: mediaQuery.padding.top + 10,
          left: isMobile ? 12 : (screenWidth - 520) / 2,
          width: isMobile ? screenWidth - 24 : 520,
          child: Material(
            color: Colors.transparent,
            child: _NotificationBannerWidget(
              title: displayTitle,
              message: cleanMsg,
              icon: icon,
              primaryColor: primaryColor,
              bgColor: bgColor,
              borderColor: borderColor,
              onClose: () {
                _dismissCurrent();
              },
            ),
          ),
        );
      },
    );

    _activeOverlay = overlayEntry;
    overlayState.insert(overlayEntry);

    _activeTimer = Timer(displayDuration, () {
      _dismissCurrent();
    });
  }

  static void _dismissCurrent() {
    _activeTimer?.cancel();
    _activeTimer = null;
    _activeOverlay?.remove();
    _activeOverlay = null;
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

class _NotificationBannerWidget extends StatefulWidget {
  final String title;
  final String message;
  final IconData icon;
  final Color primaryColor;
  final Color bgColor;
  final Color borderColor;
  final VoidCallback onClose;

  const _NotificationBannerWidget({
    required this.title,
    required this.message,
    required this.icon,
    required this.primaryColor,
    required this.bgColor,
    required this.borderColor,
    required this.onClose,
  });

  @override
  State<_NotificationBannerWidget> createState() =>
      __NotificationBannerWidgetState();
}

class __NotificationBannerWidgetState
    extends State<_NotificationBannerWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  late Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, -0.3),
      end: Offset.zero,
    ).animate(CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    ));
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SlideTransition(
      position: _slideAnimation,
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: widget.bgColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: widget.borderColor, width: 1.2),
            boxShadow: const [
              BoxShadow(
                color: Colors.black12,
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 2),
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: widget.primaryColor.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  widget.icon,
                  color: widget.primaryColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: GoogleFonts.plusJakartaSans(
                        color: AppTheme.darkNavy,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.message,
                      style: GoogleFonts.plusJakartaSans(
                        color: AppTheme.darkNavyLight,
                        fontSize: 12,
                        height: 1.35,
                      ),
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: widget.onClose,
                borderRadius: BorderRadius.circular(12),
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(
                    Icons.close,
                    size: 18,
                    color: AppTheme.silverDark,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

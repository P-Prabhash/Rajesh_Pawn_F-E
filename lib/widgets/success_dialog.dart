// lib/widgets/success_dialog.dart

import 'package:flutter/material.dart';
import 'package:flutter_confetti/flutter_confetti.dart';
import 'package:google_fonts/google_fonts.dart';
import '../config/theme.dart';

class SuccessDialog extends StatefulWidget {
  final String title;
  final String message;
  final String okLabel;
  final VoidCallback? onOk;
  final String? nextLabel;
  final VoidCallback? onNext;
  final String? printLabel;
  final VoidCallback? onPrint;

  const SuccessDialog({
    super.key,
    required this.title,
    required this.message,
    this.okLabel = 'OK',
    this.onOk,
    this.nextLabel,
    this.onNext,
    this.printLabel,
    this.onPrint,
  });

  static Future<void> show({
    required BuildContext context,
    required String title,
    required String message,
    String okLabel = 'OK',
    VoidCallback? onOk,
    String? nextLabel,
    VoidCallback? onNext,
    String? printLabel,
    VoidCallback? onPrint,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => SuccessDialog(
        title: title,
        message: message,
        okLabel: okLabel,
        onOk: onOk,
        nextLabel: nextLabel,
        onNext: onNext,
        printLabel: printLabel,
        onPrint: onPrint,
      ),
    );
  }

  @override
  State<SuccessDialog> createState() => _SuccessDialogState();
}

class _SuccessDialogState extends State<SuccessDialog> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Confetti.launch(
        context,
        options: const ConfettiOptions(
          particleCount: 110,
          spread: 80,
          y: 0.5,
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final hasNext = widget.onNext != null;
    final hasPrint = widget.onPrint != null;
    final isMobile = MediaQuery.of(context).size.width < 600;

    return Dialog(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      elevation: 10,
      backgroundColor: Colors.white,
      child: Container(
        constraints: BoxConstraints(maxWidth: isMobile ? double.infinity : 440),
        padding: EdgeInsets.all(isMobile ? 16 : 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: isMobile ? 48 : 56,
              height: isMobile ? 48 : 56,
              decoration: BoxDecoration(
                color: const Color(0xFF065F46).withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.check_circle_rounded,
                color: const Color(0xFF065F46),
                size: isMobile ? 28 : 36,
              ),
            ),
            SizedBox(height: isMobile ? 12 : 16),
            Text(
              widget.title,
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: isMobile ? 16 : 18,
                fontWeight: FontWeight.bold,
                color: AppTheme.darkNavy,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              widget.message,
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: isMobile ? 12.5 : 14,
                color: const Color(0xFF64748B),
                height: 1.4,
              ),
            ),
            SizedBox(height: isMobile ? 18 : 24),
            LayoutBuilder(
              builder: (context, constraints) {
                final isNarrow = constraints.maxWidth < 360;

                final okBtn = OutlinedButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                    if (widget.onOk != null) widget.onOk!();
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.darkNavy,
                    side: const BorderSide(color: AppTheme.silverBorder),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text(
                    widget.okLabel,
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                );

                final nextBtn = hasNext
                    ? ElevatedButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                          if (widget.onNext != null) widget.onNext!();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.goldDark,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        child: Text(
                          widget.nextLabel ?? 'Next',
                          style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      )
                    : null;

                final printBtn = hasPrint
                    ? ElevatedButton.icon(
                        onPressed: () {
                          Navigator.of(context).pop();
                          if (widget.onPrint != null) widget.onPrint!();
                        },
                        icon: const Icon(Icons.print, size: 18),
                        label: Text(
                          widget.printLabel ?? 'Print Receipt',
                          style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.darkNavy,
                          foregroundColor: AppTheme.goldPrimary,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      )
                    : null;

                if (isNarrow) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (nextBtn != null) ...[nextBtn, const SizedBox(height: 8)],
                      if (printBtn != null) ...[printBtn, const SizedBox(height: 8)],
                      okBtn,
                    ],
                  );
                }

                return Row(
                  children: [
                    Expanded(child: okBtn),
                    if (nextBtn != null) ...[
                      const SizedBox(width: 8),
                      Expanded(child: nextBtn),
                    ],
                    if (printBtn != null) ...[
                      const SizedBox(width: 8),
                      Expanded(child: printBtn),
                    ],
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

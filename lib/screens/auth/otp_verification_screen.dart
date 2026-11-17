// lib/screens/auth/otp_verification_screen.dart

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_confetti/flutter_confetti.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../config/theme.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_service.dart';
import '../../widgets/admin_already_logged_in_dialog.dart';
import '../../widgets/app_logo.dart';
import '../../widgets/app_notification.dart';

class OtpVerificationScreen extends StatefulWidget {
  final String challengeId;
  final String? email;
  final String? username;
  final String? debugOtp;

  const OtpVerificationScreen({
    super.key,
    required this.challengeId,
    this.email,
    this.username,
    this.debugOtp,
  });

  @override
  State<OtpVerificationScreen> createState() => _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends State<OtpVerificationScreen> {
  final List<TextEditingController> _controllers = List.generate(4, (_) => TextEditingController());
  final List<FocusNode> _focusNodes = List.generate(4, (_) => FocusNode());

  late String _currentChallengeId;

  bool _isSubmitting = false;
  bool _isResending = false;

  // 5-minute expiration countdown (300 seconds)
  Timer? _expireTimer;
  int _expireSeconds = 300;

  // 60-second resend cooldown
  Timer? _resendTimer;
  int _resendCooldown = 60;

  @override
  void initState() {
    super.initState();
    _currentChallengeId = widget.challengeId;

    _startExpireTimer();
    _startResendTimer();

    if (widget.debugOtp != null && widget.debugOtp!.trim().length == 4) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final code = widget.debugOtp!.trim();
        for (int i = 0; i < 4; i++) {
          _controllers[i].text = code[i];
        }
        setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _expireTimer?.cancel();
    _resendTimer?.cancel();
    for (var c in _controllers) {
      c.dispose();
    }
    for (var f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  void _startExpireTimer() {
    _expireTimer?.cancel();
    setState(() => _expireSeconds = 300);
    _expireTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_expireSeconds <= 1) {
        timer.cancel();
        setState(() => _expireSeconds = 0);
      } else {
        setState(() => _expireSeconds--);
      }
    });
  }

  void _startResendTimer() {
    _resendTimer?.cancel();
    setState(() => _resendCooldown = 60);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_resendCooldown <= 1) {
        timer.cancel();
        setState(() => _resendCooldown = 0);
      } else {
        setState(() => _resendCooldown--);
      }
    });
  }

  String _formatDuration(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String get _otpCode {
    return _controllers.map((c) => c.text.trim()).join();
  }

  void _clearOtpFields() {
    for (var c in _controllers) {
      c.clear();
    }
    if (_focusNodes.isNotEmpty) {
      _focusNodes[0].requestFocus();
    }
    setState(() {});
  }

  Future<void> _verifyOtp() async {
    FocusScope.of(context).unfocus();

    final otp = _otpCode;
    if (otp.length != 4) {
      AppNotification.warning(context, 'Please enter all 4 digits of the verification code.');
      return;
    }

    if (_expireSeconds <= 0) {
      AppNotification.error(context, 'OTP expired. Please click Resend OTP to get a new code.');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final authProvider = context.read<AuthProvider>();
      final success = await authProvider.verifyOtp(_currentChallengeId, otp);

      if (!mounted) return;

      if (success) {
        final user = authProvider.currentUser;
        final String fullName = user?['full_name']?.toString() ?? user?['username']?.toString() ?? 'Admin';

        Confetti.launch(
          context,
          options: const ConfettiOptions(
            particleCount: 140,
            spread: 90,
            y: 0.5,
          ),
        );

        AppNotification.success(context, 'Verification successful! Welcome, $fullName.');

        await Future.delayed(const Duration(milliseconds: 800));
        if (!mounted) return;

        Navigator.of(context).pushNamedAndRemoveUntil('/main', (route) => false);
        return;
      }

      final msg = authProvider.errorMessage ?? 'Invalid OTP code. Please check and try again.';
      if (msg.contains('ADMIN_ALREADY_LOGGED_IN') ||
          msg.toLowerCase().contains('active on another device')) {
        AdminAlreadyLoggedInDialog.show(
          context,
          onOk: () {
            Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
          },
        );
        return;
      }
      AppNotification.error(context, msg);
    } catch (e) {
      if (!mounted) return;
      if (e is AdminAlreadyLoggedInException ||
          e.toString().contains('ADMIN_ALREADY_LOGGED_IN') ||
          e.toString().toLowerCase().contains('active on another device')) {
        AdminAlreadyLoggedInDialog.show(
          context,
          onOk: () {
            Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
          },
        );
      } else {
        final msg = e.toString().replaceFirst('Exception: ', '');
        AppNotification.error(context, msg);
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _resendOtp() async {
    if (_resendCooldown > 0 || _isResending) return;

    setState(() => _isResending = true);

    try {
      final authProvider = context.read<AuthProvider>();
      final res = await authProvider.resendOtp(_currentChallengeId);

      if (!mounted) return;

      if (res['success'] == true) {
        if (res['challenge_id'] != null) {
          _currentChallengeId = res['challenge_id'].toString();
        } else if (res['challengeId'] != null) {
          _currentChallengeId = res['challengeId'].toString();
        }

        _clearOtpFields();

        final String? resendDebugOtp = (res['debug_otp'] ?? res['debugOtp'] ?? res['otp'])?.toString();
        if (resendDebugOtp != null && resendDebugOtp.trim().length == 4) {
          final code = resendDebugOtp.trim();
          for (int i = 0; i < 4; i++) {
            _controllers[i].text = code[i];
          }
        }

        _startExpireTimer();
        _startResendTimer();

        final msg = res['message']?.toString() ?? 'A new 4-digit verification code has been sent.';
        AppNotification.info(context, msg);
      } else {
        final msg = res['message']?.toString() ?? 'Failed to resend OTP.';
        AppNotification.error(context, msg);
      }
    } catch (e) {
      if (!mounted) return;
      AppNotification.error(context, 'Error requesting new OTP.');
    } finally {
      if (mounted) {
        setState(() => _isResending = false);
      }
    }
  }

  void _onOtpInputChanged(int index, String value) {
    final cleanValue = value.replaceAll(RegExp(r'\D'), '');

    if (cleanValue.length > 1) {
      final digits = cleanValue.split('');
      for (int i = 0; i < 4; i++) {
        if (i < digits.length) {
          _controllers[i].text = digits[i];
        }
      }
      _focusNodes[3].requestFocus();
      if (_otpCode.length == 4) {
        _verifyOtp();
      }
    } else if (cleanValue.length == 1) {
      _controllers[index].text = cleanValue;
      if (index < 3) {
        _focusNodes[index + 1].requestFocus();
      } else {
        _focusNodes[index].unfocus();
        if (_otpCode.length == 4) {
          _verifyOtp();
        }
      }
    } else {
      _controllers[index].clear();
      if (index > 0) {
        _focusNodes[index - 1].requestFocus();
      }
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B0F1B),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isLandscape = constraints.maxWidth >= 820;

            if (isLandscape) {
              final brandingFlex = constraints.maxWidth >= 1200 ? 55 : 50;
              final formFlex = 100 - brandingFlex;

              return SizedBox(
                width: constraints.maxWidth,
                height: constraints.maxHeight,
                child: Row(
                  children: [
                    Expanded(
                      flex: brandingFlex,
                      child: _buildLeftBrandingSection(constraints.maxHeight),
                    ),
                    Expanded(
                      flex: formFlex,
                      child: Container(
                        height: constraints.maxHeight,
                        color: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
                        alignment: Alignment.center,
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _buildOtpVerificationSection(),
                              const SizedBox(height: 24),
                              _buildFooter(),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }

            return Container(
              color: Colors.white,
              height: constraints.maxHeight,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // Compact mobile logo header
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const AppLogo(size: 38),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'GOLD & SILVER',
                                style: GoogleFonts.cinzel(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w900,
                                  color: AppTheme.darkNavy,
                                ),
                              ),
                              Text(
                                'JAIN GOLD & PAWN SHOP',
                                style: GoogleFonts.cinzel(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.goldDark,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildOtpVerificationSection(),
                    const SizedBox(height: 24),
                    _buildFooter(),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // ============================================================
  // LEFT BRANDING SECTION (DARK NAVY #0B0F1B)
  // ============================================================
  Widget _buildLeftBrandingSection(double height) {
    return Container(
      width: double.infinity,
      height: height,
      color: const Color(0xFF0B0F1B),
      child: Stack(
        children: [
          // Background Gradient Glow
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment.center,
                  radius: 0.95,
                  colors: [
                    AppTheme.goldPrimary.withValues(alpha: 0.08),
                    const Color(0xFF0B0F1B),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(48),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Existing Circular Purple Om Logo with Gold Border
                Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.goldPrimary.withValues(alpha: 0.35),
                        blurRadius: 36,
                        spreadRadius: 4,
                      ),
                    ],
                  ),
                  child: const AppLogo(size: 120),
                ),
                const SizedBox(height: 32),
                Text(
                  'GOLD & SILVER',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.cinzel(
                    fontSize: 36,
                    fontWeight: FontWeight.w900,
                    color: Colors.white,
                    letterSpacing: 2.2,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'JAIN GOLD & PAWN SHOP',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.cinzel(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: AppTheme.goldPrimary,
                    letterSpacing: 1.6,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Enterprise Financial & Collateral Management System',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    color: const Color(0xFF94A3B8),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 36),

                // 3 Security Indicators
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _buildSecurityBadge(Icons.verified_user_outlined, 'Authorized Access'),
                    const SizedBox(width: 12),
                    _buildSecurityBadge(Icons.lock_outline, 'Encrypted Sessions'),
                    const SizedBox(width: 12),
                    _buildSecurityBadge(Icons.account_balance_outlined, 'Real-Time Ledger'),
                  ],
                ),
              ],
            ),
          ),

          // Decorative Gold Wave Accent at Bottom
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: CustomPaint(
              size: const Size(double.infinity, 24),
              painter: _GoldWavePainter(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSecurityBadge(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppTheme.goldPrimary.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppTheme.goldPrimary),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: Colors.white70,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // RIGHT OTP VERIFICATION SECTION
  // ============================================================
  Widget _buildOtpVerificationSection() {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Top Om Logo
          Center(
            child: Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.goldPrimary.withValues(alpha: 0.25),
                    blurRadius: 16,
                  ),
                ],
              ),
              child: const AppLogo(size: 72),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Verify Staff Login',
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              color: AppTheme.darkNavy,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'A verification OTP has been sent to the Admin\'s registered email address. Please ask the Admin to enter the OTP to authorize this login.',
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              color: const Color(0xFF64748B),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 32),

          // 4 OTP INPUT FIELDS
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(4, (index) => _buildOtpBox(index)),
          ),
          const SizedBox(height: 20),

          // OTP EXPIRATION TIMER
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                _expireSeconds > 0 ? Icons.timer_outlined : Icons.timer_off_outlined,
                size: 16,
                color: _expireSeconds > 60 ? const Color(0xFF64748B) : AppTheme.statusDanger,
              ),
              const SizedBox(width: 6),
              Text(
                _expireSeconds > 0
                    ? 'Your verification code expires in ${_formatDuration(_expireSeconds)}'
                    : 'OTP expired',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: _expireSeconds > 60 ? const Color(0xFF64748B) : AppTheme.statusDanger,
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),

          // VERIFY OTP BUTTON
          SizedBox(
            height: 50,
            child: ElevatedButton.icon(
              onPressed: _isSubmitting || _expireSeconds <= 0 ? null : _verifyOtp,
              icon: _isSubmitting
                  ? const SizedBox.shrink()
                  : const Icon(
                      Icons.security,
                      size: 18,
                      color: AppTheme.goldPrimary,
                    ),
              label: _isSubmitting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: AppTheme.goldPrimary,
                      ),
                    )
                  : Text(
                      'VERIFY OTP',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: Colors.white,
                      ),
                    ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF101729),
                foregroundColor: Colors.white,
                elevation: 4,
                shadowColor: const Color(0xFF101729).withValues(alpha: 0.4),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),

          // RESEND OTP SECTION ("Didn't receive the code? Resend OTP (60s)")
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text(
                'Didn\'t receive the code? ',
                style: TextStyle(fontSize: 12.5, color: Color(0xFF64748B)),
              ),
              InkWell(
                onTap: _resendCooldown > 0 || _isResending ? null : _resendOtp,
                borderRadius: BorderRadius.circular(4),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: _isResending
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFF2563EB),
                          ),
                        )
                      : Text(
                          _resendCooldown > 0 ? 'Resend OTP (${_resendCooldown}s)' : 'Resend OTP',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: _resendCooldown > 0 ? const Color(0xFF94A3B8) : const Color(0xFF2563EB),
                          ),
                        ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // BACK TO LOGIN LINK WITH LEFT ARROW ICON
          Center(
            child: TextButton.icon(
              onPressed: () {
                _clearOtpFields();
                Navigator.of(context).pushReplacementNamed('/login');
              },
              icon: const Icon(
                Icons.arrow_back,
                size: 16,
                color: Color(0xFF64748B),
              ),
              label: const Text(
                'Back to Login',
                style: TextStyle(
                  color: Color(0xFF64748B),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Individual OTP Input Box
  Widget _buildOtpBox(int index) {
    final hasValue = _controllers[index].text.isNotEmpty;

    return SizedBox(
      width: 58,
      height: 62,
      child: KeyboardListener(
        focusNode: FocusNode(),
        onKeyEvent: (event) {
          if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.backspace) {
            if (_controllers[index].text.isEmpty && index > 0) {
              _focusNodes[index - 1].requestFocus();
            }
          }
        },
        child: TextFormField(
          controller: _controllers[index],
          focusNode: _focusNodes[index],
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: const Color(0xFF101729), // Navy-colored entered digits
          ),
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
          ],
          decoration: InputDecoration(
            counterText: '',
            contentPadding: const EdgeInsets.symmetric(vertical: 12),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide(
                color: hasValue ? AppTheme.goldDark : const Color(0xFFCBD5E1),
                width: hasValue ? 2.0 : 1.5,
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(
                color: AppTheme.goldDark,
                width: 2.2,
              ),
            ),
            fillColor: hasValue ? AppTheme.goldLight.withValues(alpha: 0.15) : const Color(0xFFF8FAFC),
            filled: true,
          ),
          onChanged: (val) => _onOtpInputChanged(index, val),
        ),
      ),
    );
  }

  // FOOTER: "Secure Staff Authentication | Gold & Silver ERP"
  Widget _buildFooter() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: const [
        Icon(
          Icons.lock_outline,
          size: 13,
          color: Color(0xFF94A3B8),
        ),
        SizedBox(width: 6),
        Text(
          'Secure Staff Authentication | Gold & Silver ERP',
          style: TextStyle(
            fontSize: 11,
            color: Color(0xFF94A3B8),
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

// Decorative Gold Wave Painter for Left Banner
class _GoldWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppTheme.goldPrimary.withValues(alpha: 0.30)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    final path = Path()
      ..moveTo(0, size.height * 0.7)
      ..quadraticBezierTo(size.width * 0.25, 0, size.width * 0.5, size.height * 0.5)
      ..quadraticBezierTo(size.width * 0.75, size.height, size.width, size.height * 0.3);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

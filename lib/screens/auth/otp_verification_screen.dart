// lib/screens/auth/otp_verification_screen.dart

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_confetti/flutter_confetti.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../widgets/admin_already_logged_in_dialog.dart';
import '../../widgets/app_logo.dart';
import '../../widgets/app_notification.dart';

class OtpVerificationScreen extends StatefulWidget {
  final String challengeId;
  final String? email;
  final String? username;

  const OtpVerificationScreen({
    super.key,
    required this.challengeId,
    this.email,
    this.username,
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
      if (e.toString().contains('ADMIN_ALREADY_LOGGED_IN') ||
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
    final mediaQuery = MediaQuery.of(context);
    final isCompact = mediaQuery.size.height < 720 || mediaQuery.size.width < 600;

    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage('assets/images/mail_otp.png'),
            fit: BoxFit.cover,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(
                horizontal: 16,
                vertical: isCompact ? 10 : 24,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // 1. TOP BRANDING HEADER
                  _buildTopBranding(isCompact),

                  SizedBox(height: isCompact ? 10 : 20),

                  // 2. CENTERED GLASSMORPHISM FORM CARD
                  _buildGlassmorphismCard(isCompact),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // TOP BRANDING HEADER
  // ============================================================

  Widget _buildTopBranding(bool isCompact) {
    final logoSize = isCompact ? 64.0 : 88.0;

    return Column(
      children: [
        // GLOWING OM LOGO BADGE
        Container(
          width: logoSize,
          height: logoSize,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: const Color(0xFFF4C542).withValues(alpha: 0.45),
                blurRadius: isCompact ? 18 : 28,
                spreadRadius: isCompact ? 2 : 4,
              ),
            ],
          ),
          child: AppLogo(size: logoSize),
        ),

        SizedBox(height: isCompact ? 8 : 14),

        // MAIN TITLE: RAJESH GOLD & PAWN SHOP
        RichText(
          textAlign: TextAlign.center,
          text: TextSpan(
            style: GoogleFonts.cinzel(
              fontSize: isCompact ? 19 : 26,
              fontWeight: FontWeight.w900,
              letterSpacing: isCompact ? 1.2 : 1.8,
              color: Colors.white,
            ),
            children: const [
              TextSpan(text: "RAJESH "),
              TextSpan(text: "GOLD ", style: TextStyle(color: Color(0xFFF4C542))),
              TextSpan(text: "& "),
              TextSpan(text: "PAWN SHOP", style: TextStyle(color: Colors.white)),
            ],
          ),
        ),

        SizedBox(height: isCompact ? 4 : 6),

        // GOLD DIVIDER LINE WITH DIAMOND
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(width: isCompact ? 30 : 40, height: 1, color: const Color(0xFFF4C542).withValues(alpha: 0.6)),
            const SizedBox(width: 6),
            const Icon(Icons.diamond_rounded, size: 7, color: Color(0xFFF4C542)),
            const SizedBox(width: 6),
            Container(width: isCompact ? 30 : 40, height: 1, color: const Color(0xFFF4C542).withValues(alpha: 0.6)),
          ],
        ),

        SizedBox(height: isCompact ? 4 : 8),

        // SUBTITLE
        Text(
          'Enterprise Financial & Collateral Management System',
          textAlign: TextAlign.center,
          style: GoogleFonts.plusJakartaSans(
            fontSize: isCompact ? 11 : 12.5,
            fontWeight: FontWeight.w500,
            color: const Color(0xFFCBD5E1),
          ),
        ),
      ],
    );
  }

  // ============================================================
  // GLASSMORPHISM OTP VERIFICATION CARD
  // ============================================================

  Widget _buildGlassmorphismCard(bool isCompact) {
    final boxSize = isCompact ? 48.0 : 58.0;

    return Container(
      constraints: const BoxConstraints(maxWidth: 440),
      decoration: BoxDecoration(
        color: const Color(0xFF003833).withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(isCompact ? 18 : 24),
        border: Border.all(
          color: const Color(0xFFF4C542).withValues(alpha: 0.7),
          width: 1.5,
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x60000000),
            blurRadius: 32,
            offset: Offset(0, 10),
          ),
        ],
      ),
      padding: EdgeInsets.symmetric(
        horizontal: isCompact ? 20 : 28,
        vertical: isCompact ? 16 : 26,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // HEADING: Email Verification
          RichText(
            textAlign: TextAlign.center,
            text: TextSpan(
              style: GoogleFonts.plusJakartaSans(
                fontSize: isCompact ? 18 : 22,
                fontWeight: FontWeight.w900,
                color: Colors.white,
              ),
              children: const [
                TextSpan(text: "Email "),
                TextSpan(
                  text: "Verification",
                  style: TextStyle(color: Color(0xFFF4C542)),
                ),
              ],
            ),
          ),

          const SizedBox(height: 4),

          Text(
            'A 4-digit code has been sent to your email address.',
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: isCompact ? 11 : 12,
              color: const Color(0xFF94A3B8),
            ),
          ),

          SizedBox(height: isCompact ? 16 : 24),

          // 4 OTP INPUT DIGITS
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(4, (index) {
              return SizedBox(
                width: boxSize,
                height: boxSize,
                child: KeyboardListener(
                  focusNode: FocusNode(),
                  onKeyEvent: (event) {
                    if (event is KeyDownEvent &&
                        event.logicalKey == LogicalKeyboardKey.backspace &&
                        _controllers[index].text.isEmpty &&
                        index > 0) {
                      _focusNodes[index - 1].requestFocus();
                    }
                  },
                  child: TextFormField(
                    controller: _controllers[index],
                    focusNode: _focusNodes[index],
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: isCompact ? 18 : 22,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(1),
                    ],
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: const Color(0xFF00221F).withValues(alpha: 0.8),
                      contentPadding: EdgeInsets.zero,
                      isDense: isCompact,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: const Color(0xFFF4C542).withValues(alpha: 0.4)),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: const Color(0xFFF4C542).withValues(alpha: 0.4)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Color(0xFFF4C542), width: 2.0),
                      ),
                    ),
                    onChanged: (val) => _onOtpInputChanged(index, val),
                  ),
                ),
              );
            }),
          ),

          SizedBox(height: isCompact ? 14 : 20),

          // EXPIRE TIMER & RESEND ROW
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.timer_outlined, size: isCompact ? 13 : 14, color: const Color(0xFFF4C542)),
                  const SizedBox(width: 4),
                  Text(
                    'Expires in ${_formatDuration(_expireSeconds)}',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: isCompact ? 10.5 : 11.5,
                      fontWeight: FontWeight.w600,
                      color: _expireSeconds > 60 ? Colors.white70 : const Color(0xFFEF4444),
                    ),
                  ),
                ],
              ),
              TextButton(
                onPressed: (_resendCooldown == 0 && !_isResending) ? _resendOtp : null,
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                child: _isResending
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFF4C542)),
                      )
                    : Text(
                        _resendCooldown > 0 ? 'Resend in ${_resendCooldown}s' : 'Resend OTP',
                        style: TextStyle(
                          fontSize: isCompact ? 10.5 : 11.5,
                          fontWeight: FontWeight.bold,
                          color: _resendCooldown == 0 ? const Color(0xFFF4C542) : Colors.white38,
                        ),
                      ),
              ),
            ],
          ),

          SizedBox(height: isCompact ? 14 : 20),

          // GOLD GRADIENT VERIFY BUTTON
          Container(
            height: isCompact ? 42 : 48,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFACC15), Color(0xFFEAB308), Color(0xFFCA8A04)],
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
              ),
              borderRadius: BorderRadius.circular(28),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x40EAB308),
                  blurRadius: 12,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: ElevatedButton(
              onPressed: _isSubmitting ? null : _verifyOtp,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
              ),
              child: _isSubmitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.black),
                    )
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Spacer(),
                        Text(
                          'VERIFY & SIGN IN',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: isCompact ? 13 : 14,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.2,
                            color: Colors.black,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: EdgeInsets.all(isCompact ? 4 : 5),
                          decoration: const BoxDecoration(
                            color: Colors.black,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.arrow_forward_rounded, size: isCompact ? 12 : 14, color: const Color(0xFFEAB308)),
                        ),
                      ],
                    ),
            ),
          ),

          SizedBox(height: isCompact ? 10 : 16),

          // BACK TO SIGN IN LINK
          Center(
            child: TextButton.icon(
              onPressed: () {
                Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
              },
              icon: Icon(Icons.arrow_back_rounded, size: isCompact ? 13 : 14, color: Colors.white70),
              label: Text(
                'Back to Sign In',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: isCompact ? 11 : 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.white70,
                ),
              ),
            ),
          ),

          SizedBox(height: isCompact ? 8 : 14),

          const Divider(color: Colors.white24, height: 1),

          SizedBox(height: isCompact ? 8 : 14),

          // BOTTOM SECURITY BADGES
          Row(
            children: [
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.shield_outlined, size: isCompact ? 13 : 14, color: const Color(0xFFF4C542)),
                    const SizedBox(width: 3),
                    Text(
                      'Authorized\nAccess',
                      style: GoogleFonts.plusJakartaSans(fontSize: isCompact ? 8.5 : 9, color: Colors.white70, height: 1.1, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              Container(width: 1, height: 18, color: Colors.white24),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.lock_outline_rounded, size: isCompact ? 13 : 14, color: const Color(0xFFF4C542)),
                    const SizedBox(width: 3),
                    Text(
                      'Encrypted\nSessions',
                      style: GoogleFonts.plusJakartaSans(fontSize: isCompact ? 8.5 : 9, color: Colors.white70, height: 1.1, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              Container(width: 1, height: 18, color: Colors.white24),
              Expanded(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.auto_graph_rounded, size: isCompact ? 13 : 14, color: const Color(0xFFF4C542)),
                    const SizedBox(width: 3),
                    Text(
                      'Real-Time\nLedger',
                      style: GoogleFonts.plusJakartaSans(fontSize: isCompact ? 8.5 : 9, color: Colors.white70, height: 1.1, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

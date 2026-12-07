// lib/screens/auth/login_screen.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../services/api_service.dart';
import '../../widgets/admin_already_logged_in_dialog.dart';
import '../../widgets/app_logo.dart';
import '../../widgets/app_notification.dart';
import 'otp_verification_screen.dart';

class LoginScreen extends StatefulWidget {
  final void Function(BuildContext context)? onLoginSuccess;

  const LoginScreen({
    super.key,
    this.onLoginSuccess,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _isLoading = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final authProvider = context.read<AuthProvider>();

      final res = await authProvider.loginRequest(
        _usernameController.text.trim(),
        _passwordController.text,
      );

      if (!mounted) return;

      if (res['success'] == true) {
        final String challengeId = (res['challengeId'] ?? res['challenge_id'] ?? '').toString();

        AppNotification.info(
          context,
          'A 4-digit verification code has been sent to your registered email address.',
        );

        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => OtpVerificationScreen(
              challengeId: challengeId,
              username: _usernameController.text.trim(),
            ),
          ),
        );
        return;
      }

      if (res['code'] == 'ADMIN_ALREADY_LOGGED_IN' ||
          res['message']?.toString().toLowerCase().contains('active on another device') == true) {
        AdminAlreadyLoggedInDialog.show(
          context,
          onOk: () {
            _passwordController.clear();
          },
        );
        return;
      }

      final msg = res['message']?.toString() ?? authProvider.errorMessage ?? 'Invalid username or password';
      if (mounted) {
        AppNotification.error(context, msg);
      }
    } catch (e) {
      if (!mounted) return;
      if (e.toString().contains('ADMIN_ALREADY_LOGGED_IN') ||
          e.toString().toLowerCase().contains('active on another device')) {
        AdminAlreadyLoggedInDialog.show(
          context,
          onOk: () {
            _passwordController.clear();
          },
        );
      } else {
        final msg = e.toString().replaceFirst('Exception: ', '');
        AppNotification.error(context, msg);
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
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
            image: AssetImage('assets/images/login.png'),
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
  // GLASSMORPHISM LOGIN CARD
  // ============================================================

  Widget _buildGlassmorphismCard(bool isCompact) {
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
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // HEADING: Staff Sign In
            RichText(
              textAlign: TextAlign.center,
              text: TextSpan(
                style: GoogleFonts.plusJakartaSans(
                  fontSize: isCompact ? 18 : 22,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                ),
                children: const [
                  TextSpan(text: "Staff "),
                  TextSpan(
                    text: "Sign In",
                    style: TextStyle(color: Color(0xFFF4C542)),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 2),

            Text(
              'Enter your credentials to access ERP',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: isCompact ? 11 : 12,
                color: const Color(0xFF94A3B8),
              ),
            ),

            SizedBox(height: isCompact ? 14 : 22),

            // USERNAME FIELD
            TextFormField(
              controller: _usernameController,
              enabled: !_isLoading,
              style: TextStyle(color: Colors.white, fontSize: isCompact ? 12.5 : 13.5),
              decoration: InputDecoration(
                hintText: 'Username',
                hintStyle: TextStyle(color: const Color(0xFF94A3B8), fontSize: isCompact ? 12 : 13),
                filled: true,
                fillColor: const Color(0xFF00221F).withValues(alpha: 0.8),
                isDense: isCompact,
                prefixIcon: Container(
                  margin: EdgeInsets.all(isCompact ? 4 : 6),
                  padding: EdgeInsets.all(isCompact ? 4 : 6),
                  decoration: const BoxDecoration(
                    color: Color(0xFFF4C542),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.person, size: isCompact ? 14 : 16, color: const Color(0xFF003833)),
                ),
                contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: isCompact ? 10 : 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  borderSide: BorderSide(color: const Color(0xFFF4C542).withValues(alpha: 0.3)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  borderSide: BorderSide(color: const Color(0xFFF4C542).withValues(alpha: 0.3)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  borderSide: const BorderSide(color: Color(0xFFF4C542), width: 1.5),
                ),
              ),
              validator: (val) {
                if (val == null || val.trim().isEmpty) return 'Username is required';
                return null;
              },
            ),

            SizedBox(height: isCompact ? 10 : 14),

            // PASSWORD FIELD
            TextFormField(
              controller: _passwordController,
              enabled: !_isLoading,
              obscureText: _obscurePassword,
              style: TextStyle(color: Colors.white, fontSize: isCompact ? 12.5 : 13.5),
              onFieldSubmitted: (_) => _login(),
              decoration: InputDecoration(
                hintText: 'Password',
                hintStyle: TextStyle(color: const Color(0xFF94A3B8), fontSize: isCompact ? 12 : 13),
                filled: true,
                fillColor: const Color(0xFF00221F).withValues(alpha: 0.8),
                isDense: isCompact,
                prefixIcon: Container(
                  margin: EdgeInsets.all(isCompact ? 4 : 6),
                  padding: EdgeInsets.all(isCompact ? 4 : 6),
                  decoration: const BoxDecoration(
                    color: Color(0xFFF4C542),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.lock, size: isCompact ? 14 : 16, color: const Color(0xFF003833)),
                ),
                suffixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                    color: Colors.white70,
                    size: isCompact ? 16 : 18,
                  ),
                  onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                ),
                contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: isCompact ? 10 : 14),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  borderSide: BorderSide(color: const Color(0xFFF4C542).withValues(alpha: 0.3)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  borderSide: BorderSide(color: const Color(0xFFF4C542).withValues(alpha: 0.3)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  borderSide: const BorderSide(color: Color(0xFFF4C542), width: 1.5),
                ),
              ),
              validator: (val) {
                if (val == null || val.isEmpty) return 'Password is required';
                return null;
              },
            ),

            SizedBox(height: isCompact ? 14 : 20),

            // GOLD GRADIENT LOGIN BUTTON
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
                onPressed: _isLoading ? null : _login,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
                ),
                child: _isLoading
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
                            'LOGIN',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: isCompact ? 13.5 : 15,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.5,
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

            // OR DIVIDER
            Row(
              children: [
                Expanded(child: Container(height: 1, color: Colors.white24)),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 8),
                  child: Text('OR', style: TextStyle(color: Colors.white54, fontSize: 9.5, fontWeight: FontWeight.bold)),
                ),
                Expanded(child: Container(height: 1, color: Colors.white24)),
              ],
            ),

            SizedBox(height: isCompact ? 8 : 12),

            // AUTHORIZED ACCESS FOOTER
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.verified_rounded, size: isCompact ? 13 : 15, color: const Color(0xFFF4C542)),
                const SizedBox(width: 5),
                Text(
                  'Authorized Staff Access Only',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: isCompact ? 10.5 : 11.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),

            SizedBox(height: isCompact ? 10 : 18),

            const Divider(color: Colors.white24, height: 1),

            SizedBox(height: isCompact ? 8 : 14),

            // BOTTOM 3 FEATURE COLUMNS
            Row(
              children: [
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.shield_outlined, size: isCompact ? 13 : 15, color: const Color(0xFFF4C542)),
                      const SizedBox(width: 3),
                      Text(
                        'Authorized\nAccess',
                        style: GoogleFonts.plusJakartaSans(fontSize: isCompact ? 8.5 : 9.5, color: Colors.white70, height: 1.1, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
                Container(width: 1, height: 18, color: Colors.white24),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.lock_outline_rounded, size: isCompact ? 13 : 15, color: const Color(0xFFF4C542)),
                      const SizedBox(width: 3),
                      Text(
                        'Encrypted\nSessions',
                        style: GoogleFonts.plusJakartaSans(fontSize: isCompact ? 8.5 : 9.5, color: Colors.white70, height: 1.1, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
                Container(width: 1, height: 18, color: Colors.white24),
                Expanded(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.auto_graph_rounded, size: isCompact ? 13 : 15, color: const Color(0xFFF4C542)),
                      const SizedBox(width: 3),
                      Text(
                        'Real-Time\nLedger',
                        style: GoogleFonts.plusJakartaSans(fontSize: isCompact ? 8.5 : 9.5, color: Colors.white70, height: 1.1, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

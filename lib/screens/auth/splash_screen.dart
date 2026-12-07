// lib/screens/auth/splash_screen.dart

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../config/theme.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/app_logo.dart';

class SplashScreen extends StatefulWidget {
  final String targetRoute;

  const SplashScreen({
    super.key,
    this.targetRoute = '/login',
  });

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;

  late Animation<double> _logoScale;
  late Animation<double> _logoFade;
  late Animation<Offset> _textSlide;
  late Animation<double> _textFade;
  late Animation<double> _glowPulse;
  late Animation<double> _progressVal;

  Timer? _timer;

  @override
  void initState() {
    super.initState();

    // 3-Second Animation Controller
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );

    // 1. Logo Scale & Fade (Elastic bounce in 0.0 to 0.4)
    _logoScale = Tween<double>(begin: 0.3, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.0, 0.40, curve: Curves.easeOutBack),
      ),
    );

    _logoFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.0, 0.30, curve: Curves.easeIn),
      ),
    );

    // 2. Text Slide & Fade (0.30 to 0.65)
    _textSlide = Tween<Offset>(
      begin: const Offset(0.0, 0.35),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.30, 0.65, curve: Curves.easeOutCubic),
      ),
    );

    _textFade = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: const Interval(0.30, 0.60, curve: Curves.easeIn),
      ),
    );

    // 3. Ambient Glow Pulse
    _glowPulse = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0.2, end: 0.7), weight: 50),
      TweenSequenceItem(tween: Tween(begin: 0.7, end: 0.4), weight: 50),
    ]).animate(
      CurvedAnimation(
        parent: _animController,
        curve: Curves.easeInOut,
      ),
    );

    // 4. Smooth Progress fill across 3 seconds
    _progressVal = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: Curves.easeInOutQuad,
      ),
    );

    _animController.forward();

    // 3-second Timer to navigate to Next Screen
    _timer = Timer(const Duration(seconds: 3), _navigateToNextScreen);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _animController.dispose();
    super.dispose();
  }

  Future<void> _navigateToNextScreen() async {
    if (!mounted) return;

    final authProvider = context.read<AuthProvider>();
    await authProvider.checkAuthStatus();

    if (!mounted) return;

    if (authProvider.isAuthenticated) {
      Navigator.of(context).pushReplacementNamed('/main');
    } else {
      Navigator.of(context).pushReplacementNamed('/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF002925),
      body: GestureDetector(
        onTap: _navigateToNextScreen, // Tap to skip splash if desired
        behavior: HitTestBehavior.opaque,
        child: AnimatedBuilder(
          animation: _animController,
          builder: (context, child) {
            return Stack(
              children: [
                // 1. DEEP DARK TEAL GRADIENT BACKGROUND
                Positioned.fill(
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment.center,
                        radius: 1.1,
                        colors: [
                          Color(0xFF005B55),
                          Color(0xFF003D37),
                          Color(0xFF00221E),
                        ],
                      ),
                    ),
                  ),
                ),

                // 2. SOFT MINT GLOW BEHIND LOGO
                Positioned.fill(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment.center,
                        radius: 0.7,
                        colors: [
                          AppTheme.sidebarActiveMint.withValues(
                            alpha: 0.20 * _glowPulse.value,
                          ),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),

                // 3. CENTER CONTENT (ANIMATED APP LOGO & BRANDING TEXT)
                Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // APP LOGO WITH ELASTIC SCALE & GLOWING MINT BORDER
                        ScaleTransition(
                          scale: _logoScale,
                          child: FadeTransition(
                            opacity: _logoFade,
                            child: Container(
                              width: 140,
                              height: 140,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppTheme.sidebarActiveMint,
                                  width: 4.0,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppTheme.sidebarActiveMint.withValues(
                                      alpha: 0.50 * _glowPulse.value,
                                    ),
                                    blurRadius: 36,
                                    spreadRadius: 8,
                                  ),
                                ],
                              ),
                              child: const Center(
                                child: AppLogo(size: 115),
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 32),

                        // SHOP NAME & BRANDING ANIMATION
                        SlideTransition(
                          position: _textSlide,
                          child: FadeTransition(
                            opacity: _textFade,
                            child: Column(
                              children: [
                                // BRAND NAME WITH GOLD / MINT ACCENT
                                RichText(
                                  textAlign: TextAlign.center,
                                  text: TextSpan(
                                    style: GoogleFonts.cinzel(
                                      fontSize: 38,
                                      fontWeight: FontWeight.w900,
                                      color: Colors.white,
                                      letterSpacing: 2.0,
                                      shadows: [
                                        Shadow(
                                          color: Colors.black.withValues(alpha: 0.40),
                                          blurRadius: 16,
                                        ),
                                      ],
                                    ),
                                    children: const [
                                      TextSpan(text: "RAJESH "),
                                      TextSpan(
                                        text: "GOLD & PAWN",
                                        style: TextStyle(
                                          color: AppTheme.sidebarActiveMint, // #BCEAD5 Soft Mint Teal
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                                const SizedBox(height: 10),

                                // DECORATIVE DIVIDER LINE
                                Container(
                                  width: 160,
                                  height: 3,
                                  decoration: BoxDecoration(
                                    gradient: const LinearGradient(
                                      colors: [
                                        Colors.transparent,
                                        AppTheme.sidebarActiveMint,
                                        Colors.white,
                                        AppTheme.sidebarActiveMint,
                                        Colors.transparent,
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                ),

                                const SizedBox(height: 16),

                                // SUBTITLE
                                Text(
                                  'GOLD & SILVER PAWN LOAN MANAGEMENT SYSTEM',
                                  textAlign: TextAlign.center,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                    letterSpacing: 1.8,
                                  ),
                                ),

                                const SizedBox(height: 6),

                                const Text(
                                  'Enterprise Pawn ERP v2.0',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.white60,
                                    letterSpacing: 1.0,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // 4. BOTTOM PROGRESS BAR & INITIALIZING CAPTION
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 40,
                  child: Column(
                    children: [
                      const Text(
                        'Initializing Secure Pawn ERP...',
                        style: TextStyle(
                          fontSize: 11,
                          color: Colors.white70,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        width: 220,
                        height: 4,
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.30),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            widthFactor: _progressVal.value.clamp(0.0, 1.0),
                            child: Container(
                              decoration: BoxDecoration(
                                color: AppTheme.sidebarActiveMint,
                                borderRadius: BorderRadius.circular(2),
                                boxShadow: [
                                  BoxShadow(
                                    color: AppTheme.sidebarActiveMint.withValues(alpha: 0.80),
                                    blurRadius: 8,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

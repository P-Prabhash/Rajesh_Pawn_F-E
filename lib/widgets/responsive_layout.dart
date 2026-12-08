// lib/widgets/responsive_layout.dart

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_confetti/flutter_confetti.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../config/constants.dart';
import '../config/theme.dart';
import 'app_logo.dart';
import 'app_notification.dart';
import '../providers/auth_provider.dart';
import '../providers/customer_provider.dart';
import '../providers/gold_provider.dart';
import '../providers/loan_provider.dart';
import '../providers/payment_provider.dart';
import '../providers/release_provider.dart';
import '../providers/user_provider.dart';
import '../providers/mobile_title_provider.dart';
import '../services/api_service.dart';
import '../screens/auth/splash_screen.dart';

Future<T?> showResponsiveDialog<T>({
  required BuildContext context,
  required Widget child,
  bool barrierDismissible = true,
}) async {
  final isMobile = MediaQuery.of(context).size.width < 600;
  return await showDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierColor: const Color(0x80000000),
    builder: (_) => Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: isMobile
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: child,
    ),
  );
}

// ============================================================================
// INDIAN STANDARD TIME (IST, UTC+05:30) CLOCK WIDGET
// ============================================================================

class IstClockWidget extends StatefulWidget {
  final Color? timeColor;
  final Color? dateColor;
  final CrossAxisAlignment crossAxisAlignment;
  final bool isCompact;

  const IstClockWidget({
    super.key,
    this.timeColor,
    this.dateColor,
    this.crossAxisAlignment = CrossAxisAlignment.end,
    this.isCompact = false,
  });

  @override
  State<IstClockWidget> createState() => _IstClockWidgetState();
}

class _IstClockWidgetState extends State<IstClockWidget> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Convert current UTC time to IST (UTC+05:30)
    final utc = DateTime.now().toUtc();
    final ist = utc.add(const Duration(hours: 5, minutes: 30));

    final timeStr = DateFormat('hh:mm a', 'en_US').format(ist);
    final dateStr = DateFormat('dd MMM yyyy', 'en_US').format(ist);

    final effectiveTimeColor = widget.timeColor ?? AppTheme.darkNavy;
    final effectiveDateColor = widget.dateColor ?? AppTheme.silverDark;

    if (widget.isCompact) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: widget.crossAxisAlignment,
          children: [
            Text(
              timeStr,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: effectiveTimeColor,
                height: 1.0,
              ),
            ),
            Text(
              dateStr,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 8.5,
                fontWeight: FontWeight.w600,
                color: effectiveDateColor,
                height: 1.0,
              ),
            ),
          ],
        ),
      );
    }

    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: widget.crossAxisAlignment,
        children: [
          Text(
            timeStr,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: effectiveTimeColor,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 1),
          Text(
            dateStr,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
              color: effectiveDateColor,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// RESPONSIVE LAYOUT
// ============================================================================

class ResponsiveLayout extends StatefulWidget {
  final int selectedIndex;
  final ValueChanged<int> onIndexChanged;
  final Widget child;
  final String title;
  final List<Widget>? actions;

  const ResponsiveLayout({
    super.key,
    required this.selectedIndex,
    required this.onIndexChanged,
    required this.child,
    required this.title,
    this.actions,
  });

  @override
  State<ResponsiveLayout> createState() => _ResponsiveLayoutState();
}

class _ResponsiveLayoutState extends State<ResponsiveLayout> {
  bool _isSidebarCollapsed = false;

  // ==========================================================================
  // GLOBAL SEARCH
  // ==========================================================================

  final TextEditingController _globalSearchCtrl = TextEditingController();

  // ==========================================================================
  // NAVIGATION ITEMS
  // ==========================================================================

  final List<Map<String, dynamic>> _navItems = [
    {
      'title': 'Dashboard',
      'icon': Icons.home_outlined,
      'activeIcon': Icons.home,
      'permission': 'DASHBOARD_VIEW',
    },
    {
      'title': 'Customers',
      'icon': Icons.people_alt_outlined,
      'activeIcon': Icons.people_alt,
      'permission': 'CUSTOMER_VIEW',
    },
    {
      'title': 'Pawn Loans',
      'icon': Icons.monetization_on_outlined,
      'activeIcon': Icons.monetization_on,
      'permission': 'LOAN_VIEW',
    },
    {
      'title': 'Payments',
      'icon': Icons.payments_outlined,
      'activeIcon': Icons.payments,
      'permission': 'PAYMENT_VIEW',
    },
    {
      'title': 'Gold Items',
      'icon': Icons.diamond_outlined,
      'activeIcon': Icons.diamond,
      'permission': 'GOLD_VIEW',
    },
    {
      'title': 'Releases',
      'icon': Icons.lock_open_outlined,
      'activeIcon': Icons.lock_open,
      'permission': 'RELEASE_VIEW',
    },
    {
      'title': 'Receipts',
      'icon': Icons.receipt_long_outlined,
      'activeIcon': Icons.receipt_long,
      'permission': 'RECEIPT_VIEW',
    },
    {
      'title': 'Reports',
      'icon': Icons.bar_chart_outlined,
      'activeIcon': Icons.bar_chart,
      'permission': 'REPORT_VIEW',
    },
    {
      'title': 'Settings',
      'icon': Icons.settings_outlined,
      'activeIcon': Icons.settings,
      'permission': 'SETTINGS_VIEW',
    },
    {
      'title': 'User Management',
      'icon': Icons.manage_accounts_outlined,
      'activeIcon': Icons.manage_accounts,
      'permission': null,
    },
  ];

  // ==========================================================================
  // ROLE / NAVIGATION ACCESS
  // ==========================================================================

  Map<String, dynamic>? _loggedInUser(BuildContext context) {
    final authUser = context.read<AuthProvider>().currentUser;

    if (authUser != null) {
      return Map<String, dynamic>.from(authUser);
    }

    final apiUser = ApiService.currentUser;

    if (apiUser != null) {
      return Map<String, dynamic>.from(apiUser);
    }

    return null;
  }

  String _normalizeRole(dynamic value) {
    return value
        .toString()
        .trim()
        .toUpperCase()
        .replaceAll('-', '_')
        .replaceAll(' ', '_');
  }

  String? _getCurrentRole(BuildContext context) {
    final user = _loggedInUser(context);

    if (user == null) {
      return null;
    }

    final candidates = <dynamic>[
      user['role'],
      user['role_code'],
      user['role_name'],
      user['user_role'],
      user['userRole'],
      user['type'],
    ];

    for (final candidate in candidates) {
      if (candidate == null) {
        continue;
      }

      final role = _normalizeRole(candidate);

      if (role.isNotEmpty) {
        return role;
      }
    }

    return null;
  }

  bool _isAdmin(BuildContext context) {
    return _getCurrentRole(context) == 'ADMIN';
  }

  bool _isUserManagementIndex(int index) {
    return index == 9;
  }

  String _normalizePermissionCode(dynamic value) {
    return value
        .toString()
        .trim()
        .toUpperCase()
        .replaceAll('.', '_')
        .replaceAll('-', '_')
        .replaceAll(' ', '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
  }

  Set<String> _currentPermissionCodes(BuildContext context) {
    final user = _loggedInUser(context);

    if (user == null) {
      return <String>{};
    }

    final codes = <String>{};

    final rawCodes = user['permission_codes'];

    if (rawCodes is List) {
      for (final code in rawCodes) {
        final normalized = _normalizePermissionCode(code);

        if (normalized.isNotEmpty) {
          codes.add(normalized);
        }
      }
    }

    final rawPermissions = user['permissions'];

    if (rawPermissions is List) {
      for (final item in rawPermissions) {
        if (item is! Map) {
          continue;
        }

        final assigned = item['assigned'] == true ||
            item['allowed'] == true ||
            item['is_assigned'] == true ||
            item['selected'] == true;

        if (!assigned) {
          continue;
        }

        final code = item['permission_code'] ??
            item['code'] ??
            item['permission_key'];

        final normalized = _normalizePermissionCode(code);

        if (normalized.isNotEmpty) {
          codes.add(normalized);
        }
      }
    }

    return codes;
  }

  bool _hasPermission(
    BuildContext context,
    String? permission,
  ) {
    if (_isAdmin(context)) {
      return true;
    }

    if (permission == null || permission.trim().isEmpty) {
      return false;
    }

    final required = _normalizePermissionCode(permission);

    return _currentPermissionCodes(context).contains(required);
  }

  bool _canOpenNavItem(
    BuildContext context,
    int index,
    Map<String, dynamic> item,
  ) {
    if (_isUserManagementIndex(index)) {
      return _isAdmin(context);
    }

    return _hasPermission(
      context,
      item['permission'],
    );
  }

  void _triggerGlobalSearch(String query) {
    final clean = query.trim();

    try {
      context.read<CustomerProvider>().fetchCustomers(clean.isEmpty ? null : clean);
    } catch (_) {}

    try {
      context.read<LoanProvider>().fetchLoans(search: clean.isEmpty ? null : clean);
    } catch (_) {}

    try {
      context.read<GoldProvider>().fetchGoldItems(search: clean.isEmpty ? null : clean);
    } catch (_) {}

    try {
      context.read<PaymentProvider>().fetchPayments(search: clean.isEmpty ? null : clean);
    } catch (_) {}

    try {
      context.read<ReleaseProvider>().fetchReleases(search: clean.isEmpty ? null : clean);
    } catch (_) {}

    try {
      context.read<UserProvider>().fetchUsers(search: clean.isEmpty ? null : clean);
    } catch (_) {}

    if (widget.selectedIndex == 0 && clean.isNotEmpty) {
      final isLoanQuery = clean.toUpperCase().startsWith('PL-') ||
          clean.toUpperCase().startsWith('LCK-') ||
          clean.toUpperCase().startsWith('EX-') ||
          clean.toUpperCase().startsWith('RCP-');
      widget.onIndexChanged(isLoanQuery ? 2 : 1);
    }
  }

  void _handleNavigation(
    BuildContext context,
    int index,
  ) {
    if (index < 0 || index >= _navItems.length) {
      return;
    }

    final item = _navItems[index];

    if (!_canOpenNavItem(
      context,
      index,
      item,
    )) {
      AppNotification.error(
        context,
        'Access Denied: You do not have permission to view this module. Please contact the administrator.',
      );
      return;
    }

    try {
      context.read<MobileTitleProvider>().setTitle(item['title'].toString());
    } catch (_) {}

    widget.onIndexChanged(index);
  }

  List<MapEntry<int, Map<String, dynamic>>> _visibleNavItems(
    BuildContext context,
  ) {
    return _navItems.asMap().entries.where(
      (entry) {
        return _canOpenNavItem(
          context,
          entry.key,
          entry.value,
        );
      },
    ).toList();
  }

  int _visibleSelectedIndex(
    BuildContext context,
    List<MapEntry<int, Map<String, dynamic>>> items,
  ) {
    final position = items.indexWhere(
      (entry) => entry.key == widget.selectedIndex,
    );

    return position >= 0 ? position : 0;
  }

  // ==========================================================================
  // DISPOSE
  // ==========================================================================

  @override
  void dispose() {
    _globalSearchCtrl.dispose();
    super.dispose();
  }

  // ==========================================================================
  // BUILD
  // ==========================================================================

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;

    final isDesktop = width >= AppConstants.desktopBreakpoint;

    final isLaptop = width >= AppConstants.tabletBreakpoint &&
        width < AppConstants.desktopBreakpoint;

    final isTablet = width >= AppConstants.mobileBreakpoint &&
        width < AppConstants.tabletBreakpoint;

    final isMobile = width < AppConstants.mobileBreakpoint;

    if (isDesktop || isLaptop) {
      return _buildDesktopLayout(context);
    }

    if (isTablet) {
      return _buildTabletLayout(context);
    }

    if (isMobile) {
      return _buildMobileLayout(context);
    }

    return _buildDesktopLayout(context);
  }

  // ==========================================================================
  // DESKTOP / LAPTOP
  // ==========================================================================

  Widget _buildDesktopLayout(BuildContext context) {
    final double sidebarWidth = _isSidebarCollapsed ? 72.0 : 250.0;

    return Scaffold(
      body: Row(
        children: [
          // ====================================================================
          // LEFT SIDEBAR (EXACT #57707A)
          // ====================================================================

          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: sidebarWidth,
            decoration: const BoxDecoration(
              color: AppTheme.sidebarBackground, // #005B55
            ),
            child: Column(
              children: [
                // BRAND HEADER
                Container(
                  height: 80,
                  padding: EdgeInsets.symmetric(
                    horizontal: _isSidebarCollapsed ? 4 : 12,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: Colors.white.withValues(alpha: 0.12),
                        width: 1,
                      ),
                    ),
                  ),
                  child: ClipRect(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const NeverScrollableScrollPhysics(),
                      child: SizedBox(
                        width: _isSidebarCollapsed ? 64 : 220,
                        child: _isSidebarCollapsed
                            ? const Center(
                                child: AppLogo(size: 38),
                              )
                            : Row(
                                children: [
                                  const AppLogo(size: 40),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          'RAJESH GOLD & PAWN',
                                          style: GoogleFonts.cinzel(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w900,
                                            fontSize: 12.5,
                                            letterSpacing: 0.5,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 2),
                                        const Text(
                                          'Pawn Loan System',
                                          style: TextStyle(
                                            color: Color(0xFFDEDCDC),
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ),
                ),

                // NAVIGATION
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(
                      vertical: 12,
                    ),
                    itemCount: _visibleNavItems(context).length,
                    itemBuilder: (context, visibleIndex) {
                      final entry = _visibleNavItems(context)[visibleIndex];
                      final originalIndex = entry.key;
                      final item = entry.value;
                      final isSelected = widget.selectedIndex == originalIndex;

                      return Container(
                        margin: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppTheme.sidebarActiveMint // #BCEAD5 Soft Mint Teal Active Background
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () {
                            _handleNavigation(
                              context,
                              originalIndex,
                            );
                          },
                          child: ClipRect(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              physics: const NeverScrollableScrollPhysics(),
                              child: SizedBox(
                                width: _isSidebarCollapsed ? 56 : 210,
                                child: Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: _isSidebarCollapsed ? 8 : 14,
                                    vertical: 11,
                                  ),
                                  child: _isSidebarCollapsed
                                      ? Center(
                                          child: Icon(
                                            isSelected
                                                ? item['activeIcon']
                                                : item['icon'],
                                            color: isSelected
                                                ? AppTheme.primaryDarkTeal // #005B55
                                                : Colors.white,
                                            size: 21,
                                          ),
                                        )
                                      : Row(
                                          children: [
                                            Icon(
                                              isSelected
                                                  ? item['activeIcon']
                                                  : item['icon'],
                                              color: isSelected
                                                  ? AppTheme.primaryDarkTeal // #005B55
                                                  : Colors.white,
                                              size: 21,
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Text(
                                                item['title'],
                                                style: GoogleFonts.plusJakartaSans(
                                                  color: isSelected
                                                      ? AppTheme.primaryDarkTeal // #005B55
                                                      : Colors.white,
                                                  fontWeight: isSelected
                                                      ? FontWeight.w800
                                                      : FontWeight.w700,
                                                  fontSize: 14,
                                                ),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),

                // LOGOUT
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: const BoxDecoration(
                    border: Border(
                      top: BorderSide(
                        color: Color(0xFF4C646E),
                        width: 1,
                      ),
                    ),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () {
                      _logout(context);
                    },
                    child: ClipRect(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const NeverScrollableScrollPhysics(),
                        child: SizedBox(
                          width: _isSidebarCollapsed ? 52 : 210,
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: _isSidebarCollapsed ? 8 : 12,
                              vertical: 11,
                            ),
                            child: _isSidebarCollapsed
                                ? const Center(
                                    child: Icon(
                                      Icons.logout_rounded,
                                      color: Color(0xFFEF4444),
                                      size: 20,
                                    ),
                                  )
                                : const Row(
                                    children: [
                                      Icon(
                                        Icons.logout_rounded,
                                        color: Color(0xFFEF4444),
                                        size: 20,
                                      ),
                                      SizedBox(width: 12),
                                      Text(
                                        'Logout',
                                        style: TextStyle(
                                          color: Color(0xFFEF4444),
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ====================================================================
          // MAIN WORK AREA
          // ====================================================================

          Expanded(
            child: Column(
              children: [
                // TOPBAR (EXACT #005B55 SEAMLESS MERGE)
                Container(
                  height: 80,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                  ),
                  decoration: const BoxDecoration(
                    color: AppTheme.sidebarBackground, // Seamless merge with sidebar #005B55
                  ),
                  child: Row(
                    children: [
                      // 1. HAMBURGER TOGGLE BUTTON
                      IconButton(
                        tooltip: _isSidebarCollapsed ? 'Expand Sidebar' : 'Collapse Sidebar',
                        icon: const Icon(
                          Icons.menu_rounded,
                          color: Colors.white,
                          size: 24,
                        ),
                        onPressed: () {
                          setState(() {
                            _isSidebarCollapsed = !_isSidebarCollapsed;
                          });
                        },
                      ),

                      const SizedBox(width: 6),

                      // VERTICAL DIVIDER
                      Container(
                        width: 1.2,
                        height: 24,
                        color: Colors.white.withValues(alpha: 0.22),
                      ),

                      const SizedBox(width: 12),

                      // 2. PAGE TITLE
                      Text(
                        widget.title,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),

                      const SizedBox(width: 20),

                      // 3. CENTERED ELLIPSE/STADIUM GLOBAL SEARCH BAR
                      Expanded(
                        child: Center(
                          child: Container(
                            height: 42,
                            constraints: const BoxConstraints(
                              maxWidth: 500,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF4F6F7),
                              borderRadius: BorderRadius.circular(22), // Perfect Ellipse / Pill Shape
                              border: Border.all(
                                color: const Color(0xFFE2E8EB),
                                width: 1.0,
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(22),
                              child: TextField(
                                controller: _globalSearchCtrl,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 13,
                                  color: const Color(0xFF191D23),
                                  fontWeight: FontWeight.w600,
                                ),
                                decoration: InputDecoration(
                                  filled: false,
                                  fillColor: Colors.transparent,
                                  hintText: 'Search customer, loan no, mobile, aadhaar...',
                                  hintStyle: const TextStyle(
                                    color: Color(0xFF7B919C),
                                    fontSize: 12.5,
                                  ),
                                  prefixIcon: const Icon(
                                    Icons.search_rounded,
                                    size: 20,
                                    color: Color(0xFF7B919C),
                                  ),
                                  suffixIcon: _globalSearchCtrl.text.isNotEmpty
                                      ? IconButton(
                                          icon: const Icon(Icons.clear_rounded, size: 18, color: Color(0xFF7B919C)),
                                          onPressed: () {
                                            _globalSearchCtrl.clear();
                                            _triggerGlobalSearch('');
                                            setState(() {});
                                          },
                                        )
                                      : null,
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  contentPadding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                ),
                                onChanged: (value) {
                                  _triggerGlobalSearch(value);
                                  setState(() {});
                                },
                              ),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(width: 20),

                      // 4. RIGHT TRAILING CONTROLS (CLOCK BOX, NOTIFICATION BELL, ADMIN PROFILE BADGE) - PINNED TO FAR TOP RIGHT
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Container(
                            width: 1.2,
                            height: 26,
                            color: Colors.white.withValues(alpha: 0.22),
                          ),
                          const SizedBox(width: 14),
                          _buildClockBoxWidget(),
                          const SizedBox(width: 14),
                          Container(
                            width: 1.2,
                            height: 26,
                            color: Colors.white.withValues(alpha: 0.22),
                          ),
                          const SizedBox(width: 10),
                          _buildNotificationBell(),
                          if (widget.actions != null && widget.actions!.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            ...widget.actions!,
                          ],
                          const SizedBox(width: 10),
                          Container(
                            width: 1.2,
                            height: 26,
                            color: Colors.white.withValues(alpha: 0.22),
                          ),
                          const SizedBox(width: 14),
                          _buildProfileBadge(context),
                        ],
                      ),
                    ],
                  ),
                ),

                // CONTENT (PURE WHITE DASHBOARD BG)
                Expanded(
                  child: Container(
                    color: Colors.white,
                    child: widget.child,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // TOPBAR HELPER WIDGETS
  // ==========================================================================

  Widget _buildClockBoxWidget() {
    final utc = DateTime.now().toUtc();
    final ist = utc.add(const Duration(hours: 5, minutes: 30));

    final timeStr = DateFormat('hh:mm a', 'en_US').format(ist);
    final dateStr = DateFormat('dd MMM yyyy', 'en_US').format(ist);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.25),
          width: 1.0,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.calendar_today_outlined,
            color: Colors.white,
            size: 18,
          ),
          const SizedBox(width: 8),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                timeStr,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                dateStr,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: Colors.white70,
                  height: 1.1,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildNotificationBell() {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          tooltip: 'Notifications',
          icon: const Icon(
            Icons.notifications_outlined,
            color: Colors.white,
            size: 22,
          ),
          onPressed: () {},
        ),
        Positioned(
          top: 6,
          right: 6,
          child: Container(
            padding: const EdgeInsets.all(2),
            decoration: const BoxDecoration(
              color: Color(0xFFEF4444),
              shape: BoxShape.circle,
            ),
            constraints: const BoxConstraints(
              minWidth: 16,
              minHeight: 16,
            ),
            child: const Text(
              '1',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 9,
                fontWeight: FontWeight.w900,
                height: 1.0,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildProfileBadge(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final user = authProvider.currentUser;

    final String role = ((user?['role']?.toString().trim().isNotEmpty == true)
        ? user!['role'].toString().trim()
        : 'ADMIN').toUpperCase();

    final String badgeLetter = role.isNotEmpty ? role[0] : 'A';

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 12,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: AppTheme.sidebarActiveMint, // #BCEAD5 Soft Mint Teal
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 11,
            backgroundColor: AppTheme.primaryDarkTeal, // #005B55 Dark Teal
            child: Text(
              badgeLetter,
              style: const TextStyle(
                color: AppTheme.sidebarActiveMint, // #BCEAD5 Soft Mint Teal
                fontWeight: FontWeight.w900,
                fontSize: 11,
                height: 1.0,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            role,
            style: const TextStyle(
              color: AppTheme.primaryDarkTeal, // #005B55 Dark Teal
              fontSize: 12,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(width: 4),
          const Icon(
            Icons.keyboard_arrow_down_rounded,
            color: AppTheme.primaryDarkTeal,
            size: 18,
          ),
        ],
      ),
    );
  }

  Widget _buildCompactProfileBadge(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final user = authProvider.currentUser;

    final String role = ((user?['role']?.toString().trim().isNotEmpty == true)
        ? user!['role'].toString().trim()
        : 'ADMIN').toUpperCase();

    final String badgeLetter = role.isNotEmpty ? role[0] : 'A';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.sidebarActiveMint, // #BCEAD5 Soft Mint Teal
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 9,
            backgroundColor: AppTheme.primaryDarkTeal, // #005B55 Dark Teal
            child: Text(
              badgeLetter,
              style: const TextStyle(
                color: AppTheme.sidebarActiveMint, // #BCEAD5
                fontWeight: FontWeight.w900,
                fontSize: 9.5,
                height: 1.0,
              ),
            ),
          ),
          const SizedBox(width: 4),
          Text(
            role,
            style: const TextStyle(
              color: AppTheme.primaryDarkTeal, // #005B55
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // TABLET
  // ==========================================================================

  Widget _buildTabletLayout(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.title,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const IstClockWidget(
                    timeColor: AppTheme.goldPrimary,
                    dateColor: Colors.white70,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    isCompact: true,
                  ),
                  const SizedBox(width: 4),
                  _buildCompactProfileBadge(context),
                  if (widget.actions != null && widget.actions!.isNotEmpty) ...[
                    const SizedBox(width: 4),
                    ...widget.actions!,
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
      body: Row(
        children: [
          Builder(
            builder: (navContext) {
              final visibleItems = _visibleNavItems(navContext);

              return NavigationRail(
                backgroundColor: AppTheme.darkNavy,
                selectedIndex: _visibleSelectedIndex(
                  navContext,
                  visibleItems,
                ),
                onDestinationSelected: (visibleIndex) {
                  final originalIndex = visibleItems[visibleIndex].key;

                  _handleNavigation(
                    navContext,
                    originalIndex,
                  );
                },
                labelType: NavigationRailLabelType.all,
                selectedIconTheme: const IconThemeData(
                  color: AppTheme.goldPrimary,
                ),
                unselectedIconTheme: const IconThemeData(
                  color: AppTheme.silverPrimary,
                ),
                selectedLabelTextStyle: const TextStyle(
                  color: AppTheme.goldPrimary,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
                unselectedLabelTextStyle: const TextStyle(
                  color: AppTheme.silverPrimary,
                  fontSize: 10,
                ),
                destinations: visibleItems.map((entry) {
                  final item = entry.value;

                  return NavigationRailDestination(
                    icon: Icon(item['icon']),
                    selectedIcon: Icon(item['activeIcon']),
                    label: Text(item['title']),
                  );
                }).toList(),
              );
            },
          ),
          const VerticalDivider(
            thickness: 1,
            width: 1,
            color: AppTheme.silverBorder,
          ),
          Expanded(
            child: widget.child,
          ),
        ],
      ),
    );
  }

  // ==========================================================================
  // MOBILE
  // ==========================================================================

  Widget _buildMobileLayout(BuildContext context) {
    String dynamicTitle = '';
    try {
      dynamicTitle = context.watch<MobileTitleProvider>().title;
    } catch (_) {}
    final effectiveTitle = dynamicTitle.isNotEmpty ? dynamicTitle : widget.title;

    final bottomNavItems = _navItems.asMap().entries.where(
      (entry) {
        const mobileIndices = <int>[0, 1, 2, 3];

        return mobileIndices.contains(entry.key) &&
            _canOpenNavItem(
              context,
              entry.key,
              entry.value,
            );
      },
    ).toList();

    final bottomCurrentPosition = bottomNavItems.indexWhere(
      (entry) => entry.key == widget.selectedIndex,
    );

    return Scaffold(
      backgroundColor: AppTheme.backgroundLight,
      appBar: AppBar(
        titleSpacing: 4,
        backgroundColor: AppTheme.sidebarBackground,
        elevation: 1,
        title: Text(
          effectiveTitle,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 110),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const IstClockWidget(
                      timeColor: AppTheme.sidebarActiveMint,
                      dateColor: Colors.white70,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      isCompact: true,
                    ),
                    const SizedBox(width: 4),
                    _buildCompactProfileBadge(context),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),

      // MOBILE DRAWER
      drawer: _buildMobileDrawer(context),

      // BODY
      body: widget.child,

      // PERMANENT FLOATING STADIUM BOTTOM NAVIGATION
      bottomNavigationBar: bottomNavItems.length >= 2
          ? _buildFloatingBottomNavBar(context, bottomNavItems, bottomCurrentPosition)
          : null,
    );
  }

  Widget _buildFloatingBottomNavBar(
    BuildContext context,
    List<MapEntry<int, Map<String, dynamic>>> bottomNavItems,
    int bottomCurrentPosition,
  ) {
    final activeIndex = (bottomCurrentPosition >= 0 && bottomCurrentPosition < bottomNavItems.length)
        ? bottomCurrentPosition
        : 0;

    return SafeArea(
      top: false,
      child: Container(
        margin: const EdgeInsets.only(left: 12, right: 12, bottom: 10),
        height: 58,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(30),
          boxShadow: const [
            BoxShadow(
              color: Color(0x22000000),
              blurRadius: 16,
              offset: Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: bottomNavItems.asMap().entries.map((entry) {
            final idx = entry.key;
            final navEntry = entry.value;
            final item = navEntry.value;
            final isSelected = idx == activeIndex;

            // Icon assignment matching reference image
            IconData iconData;
            if (navEntry.key == 0) {
              iconData = Icons.home_rounded;
            } else if (navEntry.key == 1) {
              iconData = Icons.people_alt_rounded;
            } else if (navEntry.key == 2) {
              iconData = Icons.currency_rupee_rounded;
            } else if (navEntry.key == 3) {
              iconData = Icons.credit_card_rounded;
            } else {
              iconData = item['icon'] as IconData;
            }

            return Expanded(
              child: Row(
                children: [
                  if (idx > 0)
                    Container(
                      width: 1,
                      height: 22,
                      color: const Color(0xFFE2E8F0),
                    ),
                  Expanded(
                    child: InkWell(
                      onTap: () {
                        _handleNavigation(context, navEntry.key);
                      },
                      borderRadius: BorderRadius.circular(28),
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 3, vertical: 3),
                        alignment: Alignment.center,
                        decoration: isSelected
                            ? BoxDecoration(
                                color: AppTheme.primaryDarkTeal, // #005B55 Dark Teal
                                borderRadius: BorderRadius.circular(24),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x22005B55),
                                    blurRadius: 6,
                                    offset: Offset(0, 2),
                                  ),
                                ],
                              )
                            : null,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              iconData,
                              size: 19,
                              color: isSelected ? Colors.white : const Color(0xFF475569),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item['title'].toString(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 10,
                                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                                color: isSelected ? Colors.white : const Color(0xFF475569),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  // ==========================================================================
  // MOBILE DRAWER COMPONENTS
  // ==========================================================================

  Widget _buildMobileDrawer(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final visibleItems = _visibleNavItems(context);

    return Drawer(
      backgroundColor: AppTheme.sidebarBackground, // #005B55 Dark Teal
      child: SafeArea(
        top: false,
        bottom: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeaderAndProfileSection(context, topPadding),
            Divider(color: Colors.white.withValues(alpha: 0.15), height: 1),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: visibleItems.length,
                itemBuilder: (context, idx) {
                  final entry = visibleItems[idx];
                  final originalIdx = entry.key;
                  final item = entry.value;
                  final isSelected = widget.selectedIndex == originalIdx;

                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    child: _buildUniformNavButton(
                      context: context,
                      originalIndex: originalIdx,
                      title: item['title'].toString(),
                      icon: isSelected ? item['activeIcon'] : item['icon'],
                      isSelected: isSelected,
                      height: 44.0,
                    ),
                  );
                },
              ),
            ),
            Divider(color: Colors.white.withValues(alpha: 0.15), height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: _buildUniformNavButton(
                context: context,
                originalIndex: -1,
                title: 'Logout',
                icon: Icons.logout_rounded,
                isSelected: false,
                isLogout: true,
                height: 44.0,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeaderAndProfileSection(BuildContext context, double topPadding) {
    final user = context.watch<AuthProvider>().currentUser;
    final String role = ((user?['role']?.toString().trim().isNotEmpty == true)
        ? user!['role'].toString().trim()
        : 'ADMIN').toUpperCase();

    final String fullName = user?['full_name']?.toString() ?? user?['username']?.toString() ?? 'Admin';
    final String badgeLetter = role.isNotEmpty ? role[0] : 'A';

    return Container(
      color: AppTheme.sidebarBackground, // #005B55 Dark Teal
      padding: EdgeInsets.fromLTRB(14, topPadding + 10, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // SHOP BRANDING HEADER
          Row(
            children: [
              const AppLogo(size: 38),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'RAJESH GOLD & PAWN',
                      style: GoogleFonts.cinzel(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 13.5,
                        letterSpacing: 0.6,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Pawn Loan System',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // ADMIN PROFILE / USER SECTION
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.25),
                width: 1,
              ),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 12,
                  backgroundColor: AppTheme.sidebarActiveMint, // #BCEAD5 Soft Mint Teal
                  child: Text(
                    badgeLetter,
                    style: const TextStyle(
                      color: AppTheme.primaryDarkTeal, // #005B55 Dark Teal
                      fontWeight: FontWeight.w900,
                      fontSize: 12,
                      height: 1.0,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        fullName,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        'Role: $role',
                        style: const TextStyle(
                          color: AppTheme.sidebarActiveMint, // #BCEAD5
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUniformNavButton({
    required BuildContext context,
    required int originalIndex,
    required String title,
    required IconData icon,
    required bool isSelected,
    bool isLogout = false,
    required double height,
  }) {
    final textColor = isLogout
        ? const Color(0xFFEF4444)
        : (isSelected ? AppTheme.primaryDarkTeal : Colors.white);

    final iconColor = isLogout
        ? const Color(0xFFEF4444)
        : (isSelected ? AppTheme.primaryDarkTeal : Colors.white);

    final bgColor = isLogout
        ? Colors.white.withValues(alpha: 0.08)
        : (isSelected ? AppTheme.sidebarActiveMint : Colors.transparent);

    final borderColor = isLogout
        ? const Color(0xFFEF4444).withValues(alpha: 0.4)
        : (isSelected ? AppTheme.sidebarActiveMint : Colors.transparent);

    return SizedBox(
      height: height,
      width: double.infinity,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () {
            if (isLogout) {
              _logout(context);
            } else {
              Navigator.pop(context);
              _handleNavigation(context, originalIndex);
            }
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: borderColor,
                width: isSelected ? 1.0 : 0.0,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  icon,
                  color: iconColor,
                  size: 20,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      color: textColor,
                      fontWeight: (isSelected || isLogout) ? FontWeight.w800 : FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================================================
  // LOGOUT
  // ==========================================================================

  void _logout(BuildContext context) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.logout, color: Colors.red.shade700, size: 22),
            ),
            const SizedBox(width: 10),
            const Text(
              'Confirm Logout',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.darkNavy),
            ),
          ],
        ),
        content: const Text(
          'Are you sure you want to log out of Rajesh Gold & Pawn ERP?',
          style: TextStyle(fontSize: 13.5, color: Colors.black87),
        ),
        actions: [
          OutlinedButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Cancel', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
          ElevatedButton(
            onPressed: () {
              Confetti.launch(
                ctx,
                options: const ConfettiOptions(
                  particleCount: 100,
                  spread: 70,
                  y: 0.5,
                ),
              );
              Navigator.of(ctx).pop(true);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            child: const Text('Logout', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirm != true || !context.mounted) return;

    final navigator = Navigator.of(context);

    if (Scaffold.maybeOf(context)?.isDrawerOpen == true) {
      navigator.pop();
      await Future.delayed(const Duration(milliseconds: 150));
    }

    if (!context.mounted) return;

    context.read<AuthProvider>().logout();

    navigator.pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => const SplashScreen(targetRoute: '/login'),
      ),
      (route) => false,
    );
  }
}

// lib/screens/dashboard/dashboard_screen.dart

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../config/constants.dart';
import '../../config/theme.dart';
import '../../models/loan.dart';
import '../../models/payment.dart';
import '../../providers/auth_provider.dart';
import '../../providers/dashboard_provider.dart';
import '../../widgets/app_logo.dart';
import '../../widgets/app_notification.dart';

class DashboardScreen extends StatefulWidget {
  final Function(
    int targetTab, {
    Map<String, dynamic>? initialParams,
  }) onNavigate;

  const DashboardScreen({
    super.key,
    required this.onNavigate,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  static const double mobileBreakpoint = 600;
  static const double tabletBreakpoint = 1200;

  DateTime? _fromDate;
  DateTime? _toDate;
  String _filterType = 'This Month';

  bool isMobile(double width) {
    return width < mobileBreakpoint;
  }

  bool isTablet(double width) {
    return width >= mobileBreakpoint && width < tabletBreakpoint;
  }

  bool isDesktop(double width) {
    return width >= tabletBreakpoint;
  }

  @override
  void initState() {
    super.initState();

    // Default Filter: This Month
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    _fromDate = DateTime(now.year, now.month, 1);
    _toDate = today;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _triggerFetchSummary();
    });
  }

  void _onFilterTypeChanged(String type) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    setState(() {
      _filterType = type;
      switch (type) {
        case 'All':
          _fromDate = null;
          _toDate = null;
          break;
        case 'Today':
          _fromDate = today;
          _toDate = today;
          break;
        case 'Yesterday':
          final y = today.subtract(const Duration(days: 1));
          _fromDate = y;
          _toDate = y;
          break;
        case 'This Week':
          _fromDate = today.subtract(Duration(days: today.weekday - 1));
          _toDate = today;
          break;
        case 'This Month':
          _fromDate = DateTime(now.year, now.month, 1);
          _toDate = today;
          break;
        case 'This Year':
          _fromDate = DateTime(now.year, 1, 1);
          _toDate = today;
          break;
        case 'Custom':
          // Keep current dates
          break;
      }
    });

    _triggerFetchSummary();
  }

  Future<void> _selectFromDate(BuildContext context) async {
    final initial = _fromDate ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      builder: (ctx, child) {
        return Theme(
          data: Theme.of(ctx).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppTheme.darkNavy,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: AppTheme.darkNavy,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _fromDate = picked;
        if (_toDate != null && _toDate!.isBefore(picked)) {
          _toDate = picked;
        }
        _filterType = 'Custom';
      });
      _triggerFetchSummary();
    }
  }

  Future<void> _selectToDate(BuildContext context) async {
    final initial = _toDate ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      builder: (ctx, child) {
        return Theme(
          data: Theme.of(ctx).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppTheme.darkNavy,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: AppTheme.darkNavy,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      if (_fromDate != null && picked.isBefore(_fromDate!)) {
        if (context.mounted) {
          AppNotification.warning(context, 'To Date cannot be earlier than From Date');
        }
        setState(() {
          _fromDate = picked;
          _toDate = picked;
          _filterType = 'Custom';
        });
      } else {
        setState(() {
          _toDate = picked;
          _filterType = 'Custom';
        });
      }
      _triggerFetchSummary();
    }
  }

  void _triggerFetchSummary() {
    final fromStr = _fromDate != null ? DateFormat('yyyy-MM-dd').format(_fromDate!) : null;
    final toStr = _toDate != null ? DateFormat('yyyy-MM-dd').format(_toDate!) : null;
    final periodCode = _filterType.toLowerCase().replaceAll(' ', '_');

    context.read<DashboardProvider>().fetchSummary(
      fromDate: fromStr,
      toDate: toStr,
      period: periodCode,
    );
  }

  @override
  Widget build(BuildContext context) {
    final dashboard = context.watch<DashboardProvider>();
    final summary = dashboard.summary;
    final width = MediaQuery.of(context).size.width;

    final mobile = isMobile(width);
    final tablet = isTablet(width);
    final desktop = isDesktop(width);

    return Scaffold(
      backgroundColor: AppTheme.backgroundLight,
      body: RefreshIndicator(
        color: AppTheme.goldPrimary,
        onRefresh: () async => _triggerFetchSummary(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.all(mobile ? 10 : (tablet ? 14 : 20)),
          child: mobile
              ? _buildMobileDashboard(context, dashboard, summary)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildPremiumHeader(mobile),
                    if (dashboard.isLoading)
                      const Padding(
                        padding: EdgeInsets.only(top: 6),
                        child: ClipRRect(
                          borderRadius: BorderRadius.all(Radius.circular(4)),
                          child: LinearProgressIndicator(
                            color: AppTheme.goldPrimary,
                            backgroundColor: Colors.white24,
                            minHeight: 4,
                          ),
                        ),
                      ),
                    const SizedBox(height: 20),
                    _buildSectionTitle("BUSINESS OVERVIEW"),
                    const SizedBox(height: 10),
                    _buildKpiSection(summary, mobile, tablet, desktop),
                    const SizedBox(height: 22),
                    _buildSectionTitle("QUICK OPERATIONS"),
                    const SizedBox(height: 10),
                    _buildQuickActions(mobile),
                    const SizedBox(height: 22),
                    _buildSectionTitle("RECENT ACTIVITY"),
                    const SizedBox(height: 10),
                    _buildRecentActivity(context, summary, mobile, tablet, desktop),
                    const SizedBox(height: 40),
                  ],
                ),
        ),
      ),
    );
  }

  // ============================================================
  // MOBILE DASHBOARD REDESIGN
  // ============================================================

  Widget _buildMobileDashboard(BuildContext context, DashboardProvider dashboard, dynamic summary) {
    if (dashboard.isLoading && summary.totalCustomers == 0 && summary.totalGivenLoan == 0) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 80),
        child: Center(
          child: CircularProgressIndicator(color: AppTheme.goldPrimary),
        ),
      );
    }

    if (dashboard.errorMessage != null && summary.totalCustomers == 0) {
      return Container(
        padding: const EdgeInsets.all(24),
        margin: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.statusDanger.withValues(alpha: 0.5)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded, color: AppTheme.statusDanger, size: 48),
            const SizedBox(height: 12),
            const Text(
              'Unable to Load Dashboard Data',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: AppTheme.darkNavy,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              dashboard.errorMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: AppTheme.silverDark),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: () => _triggerFetchSummary(),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.goldPrimary,
                foregroundColor: AppTheme.darkNavy,
              ),
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('RETRY', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. MOBILE WELCOME BANNER
        _buildMobileWelcomeBanner(context),
        const SizedBox(height: 14),

        // 2. QUICK SHORTCUTS (4 EQUAL CARDS)
        _buildMobileQuickShortcuts(),
        const SizedBox(height: 16),

        // 3. BUSINESS OVERVIEW WITH FILTER DROPDOWN
        _buildMobileBusinessOverviewHeader(),
        const SizedBox(height: 10),
        _buildMobileKpiGrid(summary),
        const SizedBox(height: 18),

        // 4. QUICK STATS
        _buildSectionTitle("Quick Stats"),
        const SizedBox(height: 10),
        _buildMobileQuickStats(summary),
        const SizedBox(height: 18),

        // 5. RECENT ACTIVITY
        _buildSectionTitle("Recent Activity"),
        const SizedBox(height: 10),
        _buildRecentActivity(context, summary, true, false, false),

        // CLEARANCE FOR FIXED BOTTOM NAV BAR
        const SizedBox(height: 80),
      ],
    );
  }

  // ============================================================
  // MOBILE WELCOME BANNER
  // ============================================================

  Widget _buildMobileWelcomeBanner(BuildContext context) {
    final authUser = context.watch<AuthProvider>().currentUser;
    final String userName = ((authUser?['full_name']?.toString().trim().isNotEmpty == true)
        ? authUser!['full_name'].toString().trim()
        : ((authUser?['username']?.toString().trim().isNotEmpty == true)
            ? authUser!['username'].toString().trim()
            : 'ADMIN')).toUpperCase();

    final istNow = DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));
    final String currentDate = DateFormat('dd MMM yyyy, EEEE').format(istNow);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFF0C101B),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppTheme.goldPrimary.withValues(alpha: 0.5),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Row(
                  children: [
                    const Text(
                      'Welcome, ',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Flexible(
                      child: Text(
                        userName,
                        style: const TextStyle(
                          color: AppTheme.goldPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.5,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(radius: 3, backgroundColor: Colors.white),
                    SizedBox(width: 4),
                    Text(
                      'Database Connected',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 9.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(
                Icons.calendar_today_outlined,
                size: 13,
                color: Color(0xFF94A3B8),
              ),
              const SizedBox(width: 6),
              Text(
                currentDate,
                style: const TextStyle(
                  color: Color(0xFFCBD5E1),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ============================================================
  // MOBILE QUICK SHORTCUTS (4 EQUAL CARDS)
  // ============================================================

  Widget _buildMobileQuickShortcuts() {
    final shortcuts = [
      _MobileShortcut(
        label: 'New\nCustomer',
        icon: Icons.person_add_alt_1_rounded,
        color: const Color(0xFF7C3AED),
        onTap: () => widget.onNavigate(1, initialParams: {'action': 'new_customer'}),
      ),
      _MobileShortcut(
        label: 'New\nLoan',
        icon: Icons.view_agenda_rounded,
        color: AppTheme.goldDark,
        onTap: () => widget.onNavigate(2, initialParams: {'action': 'new_loan'}),
      ),
      _MobileShortcut(
        label: 'Receive\nPayment',
        icon: Icons.payments_rounded,
        color: const Color(0xFF059669),
        onTap: () => widget.onNavigate(3, initialParams: {'action': 'new_payment'}),
      ),
      _MobileShortcut(
        label: 'Print\nReceipt',
        icon: Icons.print_rounded,
        color: const Color(0xFF0284C7),
        onTap: () => widget.onNavigate(6),
      ),
    ];

    return Row(
      children: shortcuts.map((sc) {
        return Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 3),
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              elevation: 1,
              shadowColor: Colors.black12,
              child: InkWell(
                onTap: sc.onTap,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppTheme.silverBorder),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: sc.color.withValues(alpha: 0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(sc.icon, color: sc.color, size: 20),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        sc.label,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.darkNavy,
                          height: 1.15,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  // ============================================================
  // BUSINESS OVERVIEW HEADER WITH FILTER DROPDOWN
  // ============================================================

  Widget _buildMobileBusinessOverviewHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            Container(
              width: 5,
              height: 20,
              decoration: BoxDecoration(
                color: AppTheme.goldPrimary,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              'Business Overview',
              style: TextStyle(
                color: AppTheme.darkNavy,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.silverBorder),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _filterType,
              isDense: true,
              icon: const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: AppTheme.darkNavy),
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: AppTheme.darkNavy,
              ),
              items: const [
                DropdownMenuItem(value: 'All', child: Text('All')),
                DropdownMenuItem(value: 'Today', child: Text('Today')),
                DropdownMenuItem(value: 'Yesterday', child: Text('Yesterday')),
                DropdownMenuItem(value: 'This Week', child: Text('This Week')),
                DropdownMenuItem(value: 'This Month', child: Text('This Month')),
                DropdownMenuItem(value: 'This Year', child: Text('This Year')),
                DropdownMenuItem(value: 'Custom', child: Text('Custom')),
              ],
              onChanged: (val) {
                if (val != null) {
                  _onFilterTypeChanged(val);
                }
              },
            ),
          ),
        ),
      ],
    );
  }

  // ============================================================
  // MOBILE KPI GRID (2-COLUMN RESPONSIVE GRID)
  // ============================================================

  Widget _buildMobileKpiGrid(dynamic summary) {
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 1.25,
      children: [
        _DashboardCard(
          title: "CUSTOMERS",
          value: summary.totalCustomers.toString(),
          subtitle: "Registered",
          icon: Icons.people_alt_rounded,
          iconColor: const Color(0xFF2563EB),
          borderColor: const Color(0xFF93C5FD),
          subtitleColor: const Color(0xFF3B82F6),
          onTap: () => widget.onNavigate(1),
        ),
        _DashboardCard(
          title: "GOLD ITEMS",
          value: summary.totalGoldItems.toString(),
          subtitle: AppConstants.formatWeight(summary.totalGoldWeight),
          icon: Icons.diamond_outlined,
          iconColor: const Color(0xFFD97706),
          borderColor: const Color(0xFFFBBF24),
          backgroundColor: const Color(0xFFFFFDF5),
          subtitleColor: const Color(0xFFD97706),
          hasFullBorder: true,
          onTap: () => widget.onNavigate(4),
        ),
        _DashboardCard(
          title: "TOTAL LOAN",
          value: AppConstants.formatCurrency(summary.totalGivenLoan),
          subtitle: "Principal",
          icon: Icons.account_balance_wallet_outlined,
          iconColor: const Color(0xFF059669),
          borderColor: const Color(0xFFA7F3D0),
          subtitleColor: const Color(0xFF059669),
          onTap: () => widget.onNavigate(2),
        ),
        _DashboardCard(
          title: "OUTSTANDING",
          value: AppConstants.formatCurrency(summary.totalOutstanding),
          subtitle: "Active Balance",
          icon: Icons.warning_amber_rounded,
          iconColor: const Color(0xFFDC2626),
          borderColor: const Color(0xFFFECACA),
          subtitleColor: const Color(0xFFDC2626),
          onTap: () => widget.onNavigate(2),
        ),
        _DashboardCard(
          title: "COLLECTION",
          value: AppConstants.formatCurrency(summary.totalCollection),
          subtitle: "Received",
          icon: Icons.payments_outlined,
          iconColor: const Color(0xFF7C3AED),
          borderColor: const Color(0xFFDDD6FE),
          subtitleColor: const Color(0xFF7C3AED),
          onTap: () => widget.onNavigate(3),
        ),
        _DashboardCard(
          title: "PARTIAL",
          value: AppConstants.formatCurrency(summary.totalPartial),
          subtitle: "${summary.totalPartialCount} Payments",
          icon: Icons.pie_chart_outline_rounded,
          iconColor: const Color(0xFF0891B2),
          borderColor: const Color(0xFFA5F3FC),
          subtitleColor: const Color(0xFF0891B2),
          onTap: () => widget.onNavigate(3),
        ),
      ],
    );
  }

  // ============================================================
  // MOBILE QUICK STATISTICS
  // ============================================================

  Widget _buildMobileQuickStats(dynamic summary) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.silverBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          _quickStatItem(
            label: 'Today Loans',
            value: summary.todayGivenLoanCount.toString().padLeft(2, '0'),
            icon: Icons.trending_up_rounded,
            iconColor: const Color(0xFF10B981),
          ),
          Container(width: 1, height: 38, color: AppTheme.silverBorder),
          _quickStatItem(
            label: 'Today Collection',
            value: AppConstants.formatCurrency(summary.totalCollection),
            icon: Icons.arrow_downward_rounded,
            iconColor: const Color(0xFF2563EB),
          ),
          Container(width: 1, height: 38, color: AppTheme.silverBorder),
          _quickStatItem(
            label: 'Releases',
            value: summary.totalReleases.toString().padLeft(2, '0'),
            icon: Icons.layers_outlined,
            iconColor: const Color(0xFF7C3AED),
          ),
          Container(width: 1, height: 38, color: AppTheme.silverBorder),
          _quickStatItem(
            label: 'Closed',
            value: summary.totalClosedLoans.toString().padLeft(2, '0'),
            icon: Icons.check_circle_rounded,
            iconColor: const Color(0xFFEF4444),
          ),
        ],
      ),
    );
  }

  Widget _quickStatItem({
    required String label,
    required String value,
    required IconData icon,
    required Color iconColor,
  }) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: iconColor),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                color: AppTheme.darkNavy,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 9.5,
              color: AppTheme.silverDark,
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  // ============================================================
  // PREMIUM HEADER (DESKTOP & TABLET)
  // ============================================================

  Widget _buildPremiumHeader(bool mobile) {
    if (mobile) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFF0C101B),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppTheme.goldPrimary,
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.25),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const AppLogo(size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "JAIN JEWELERS",
                        style: GoogleFonts.cinzel(
                          color: AppTheme.goldPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        "Gold & Silver Pawn Loan Management System",
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Divider(color: Colors.white24, height: 1),
            const SizedBox(height: 12),
            _buildDateFilterControls(isMobile: true),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      decoration: BoxDecoration(
        color: const Color(0xFF0C101B),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppTheme.goldPrimary,
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 12,
            offset: const Offset(0, 6),
          )
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // LEFT BRANDING SECTION
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const AppLogo(size: 50),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        "JAIN JEWELERS",
                        style: GoogleFonts.cinzel(
                          color: AppTheme.goldPrimary,
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 3),
                      const Text(
                        "Gold & Silver Pawn Loan Management System",
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // VERTICAL GOLD SEPARATOR
          Container(
            width: 1.2,
            height: 48,
            margin: const EdgeInsets.symmetric(horizontal: 20),
            color: AppTheme.goldPrimary,
          ),

          // RIGHT DATE FILTERS SECTION
          _buildDateFilterControls(isMobile: false),
        ],
      ),
    );
  }

  // ============================================================
  // DATE FILTER CONTROLS
  // ============================================================

  Widget _buildDateFilterControls({required bool isMobile}) {
    final fromDateText = _fromDate != null
        ? DateFormat('dd MMM yyyy').format(_fromDate!)
        : 'All';

    final toDateText = _toDate != null
        ? DateFormat('dd MMM yyyy').format(_toDate!)
        : 'All';

    Widget buildFromControl() {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'From Date',
            style: TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 5),
          InkWell(
            onTap: () => _selectFromDate(context),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 15,
                    color: AppTheme.darkNavy,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    fromDateText,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.darkNavy,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    Widget buildToControl() {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'To Date',
            style: TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 5),
          InkWell(
            onTap: () => _selectToDate(context),
            borderRadius: BorderRadius.circular(10),
            child: Container(
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 15,
                    color: AppTheme.darkNavy,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    toDateText,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.darkNavy,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    Widget buildTypeControl() {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Type',
            style: TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 5),
          Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF0C101B),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: Colors.white,
                width: 1.2,
              ),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _filterType,
                isDense: true,
                dropdownColor: const Color(0xFF0C101B),
                icon: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 18,
                  color: Colors.white,
                ),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
                items: const [
                  DropdownMenuItem(value: 'All', child: Text('All', style: TextStyle(color: Colors.white))),
                  DropdownMenuItem(value: 'Today', child: Text('Today', style: TextStyle(color: Colors.white))),
                  DropdownMenuItem(value: 'Yesterday', child: Text('Yesterday', style: TextStyle(color: Colors.white))),
                  DropdownMenuItem(value: 'This Week', child: Text('This Week', style: TextStyle(color: Colors.white))),
                  DropdownMenuItem(value: 'This Month', child: Text('This Month', style: TextStyle(color: Colors.white))),
                  DropdownMenuItem(value: 'This Year', child: Text('This Year', style: TextStyle(color: Colors.white))),
                  DropdownMenuItem(value: 'Custom', child: Text('Custom', style: TextStyle(color: Colors.white))),
                ],
                onChanged: (val) {
                  if (val != null) {
                    _onFilterTypeChanged(val);
                  }
                },
              ),
            ),
          ),
        ],
      );
    }

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: buildFromControl()),
              const SizedBox(width: 10),
              Expanded(child: buildToControl()),
            ],
          ),
          const SizedBox(height: 10),
          buildTypeControl(),
        ],
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        buildFromControl(),
        const SizedBox(width: 14),
        buildToControl(),
        const SizedBox(width: 14),
        buildTypeControl(),
      ],
    );
  }

  // ============================================================
  // SECTION TITLE
  // ============================================================

  Widget _buildSectionTitle(String title) {
    return Row(
      children: [
        Container(
          width: 5,
          height: 20,
          decoration: BoxDecoration(
            color: AppTheme.goldPrimary,
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            color: AppTheme.darkNavy,
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.5,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // KPI SECTION (DESKTOP & TABLET)
  // ============================================================

  Widget _buildKpiSection(
    dynamic summary,
    bool mobile,
    bool tablet,
    bool desktop,
  ) {
    int columns;
    if (mobile) {
      columns = 2;
    } else if (tablet) {
      columns = 3;
    } else {
      columns = 5;
    }

    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: columns,
      crossAxisSpacing: mobile ? 10 : 14,
      mainAxisSpacing: mobile ? 10 : 14,
      childAspectRatio: mobile ? 1.15 : 1.32,
      children: [
        _DashboardCard(
          title: "CUSTOMERS",
          value: summary.totalCustomers.toString(),
          subtitle: "Registered",
          icon: Icons.people_alt_rounded,
          iconColor: const Color(0xFF2563EB),
          borderColor: const Color(0xFF93C5FD),
          subtitleColor: const Color(0xFF3B82F6),
          onTap: () => widget.onNavigate(1),
        ),
        _DashboardCard(
          title: "GOLD ITEMS",
          value: summary.totalGoldItems.toString(),
          subtitle: AppConstants.formatWeight(summary.totalGoldWeight),
          icon: Icons.diamond_outlined,
          iconColor: const Color(0xFFD97706),
          borderColor: const Color(0xFFFBBF24),
          backgroundColor: const Color(0xFFFFFDF5),
          subtitleColor: const Color(0xFFD97706),
          hasFullBorder: true,
          onTap: () => widget.onNavigate(4),
        ),
        _DashboardCard(
          title: "TOTAL LOAN",
          value: AppConstants.formatCurrency(summary.totalGivenLoan),
          subtitle: "Principal",
          icon: Icons.account_balance_wallet_outlined,
          iconColor: const Color(0xFF059669),
          borderColor: const Color(0xFFA7F3D0),
          subtitleColor: const Color(0xFF059669),
          onTap: () => widget.onNavigate(2),
        ),
        _DashboardCard(
          title: "OUTSTANDING",
          value: AppConstants.formatCurrency(summary.totalOutstanding),
          subtitle: "Active Balance",
          icon: Icons.warning_amber_rounded,
          iconColor: const Color(0xFFDC2626),
          borderColor: const Color(0xFFFECACA),
          subtitleColor: const Color(0xFFDC2626),
          onTap: () => widget.onNavigate(2),
        ),
        _DashboardCard(
          title: "COLLECTION",
          value: AppConstants.formatCurrency(summary.totalCollection),
          subtitle: "Received",
          icon: Icons.payments_outlined,
          iconColor: const Color(0xFF7C3AED),
          borderColor: const Color(0xFFDDD6FE),
          subtitleColor: const Color(0xFF7C3AED),
          onTap: () => widget.onNavigate(3),
        ),
        _DashboardCard(
          title: "PARTIAL",
          value: AppConstants.formatCurrency(summary.totalPartial),
          subtitle: "${summary.totalPartialCount} Payments",
          icon: Icons.pie_chart_outline_rounded,
          iconColor: const Color(0xFF0891B2),
          borderColor: const Color(0xFFA5F3FC),
          subtitleColor: const Color(0xFF0891B2),
          onTap: () => widget.onNavigate(3),
        ),
        _DashboardCard(
          title: "TODAY LOANS",
          value: summary.todayGivenLoanCount.toString(),
          subtitle: "Created Today",
          icon: Icons.calendar_today_rounded,
          iconColor: const Color(0xFF10B981),
          borderColor: const Color(0xFFA7F3D0),
          subtitleColor: const Color(0xFF10B981),
          onTap: () => widget.onNavigate(2),
        ),
        _DashboardCard(
          title: "CLOSED",
          value: summary.totalClosedLoans.toString(),
          subtitle: "Settled",
          icon: Icons.check_circle_rounded,
          iconColor: const Color(0xFFEF4444),
          borderColor: const Color(0xFFFECACA),
          subtitleColor: const Color(0xFFEF4444),
          onTap: () => widget.onNavigate(2),
        ),
        _DashboardCard(
          title: "RELEASE",
          value: summary.totalReleases.toString(),
          subtitle: "Gold Released",
          icon: Icons.lock_open_rounded,
          iconColor: const Color(0xFF8B5CF6),
          borderColor: const Color(0xFFDDD6FE),
          subtitleColor: const Color(0xFF8B5CF6),
          onTap: () => widget.onNavigate(5),
        ),
      ],
    );
  }

  // ============================================================
  // QUICK ACTIONS (DESKTOP & TABLET)
  // ============================================================

  Widget _buildQuickActions(bool mobile) {
    final actions = [
      _QuickAction(
        "New Customer",
        Icons.person_add,
        true,
        () => widget.onNavigate(1, initialParams: {"action": "new_customer"}),
      ),
      _QuickAction(
        "Existing Customer",
        Icons.person_search,
        false,
        () => widget.onNavigate(1),
      ),
      _QuickAction(
        "New Pawn Loan",
        Icons.add_circle,
        true,
        () => widget.onNavigate(2, initialParams: {"action": "new_loan"}),
      ),
      _QuickAction(
        "Additional Loan",
        Icons.add_card,
        false,
        () => widget.onNavigate(2, initialParams: {"action": "additional_loan"}),
      ),
      _QuickAction(
        "Payment",
        Icons.payments,
        true,
        () => widget.onNavigate(3, initialParams: {"action": "new_payment"}),
      ),
      _QuickAction(
        "Partial Payment",
        Icons.pie_chart,
        false,
        () => widget.onNavigate(3, initialParams: {"action": "new_payment"}),
      ),
      _QuickAction(
        "Close Loan",
        Icons.lock,
        false,
        () => widget.onNavigate(2, initialParams: {"action": "close_loan"}),
      ),
      _QuickAction(
        "Receipts",
        Icons.receipt_long,
        false,
        () => widget.onNavigate(6),
      ),
    ];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.silverBorder),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          int columns;
          if (constraints.maxWidth < 450) {
            columns = 2;
          } else if (constraints.maxWidth < 800) {
            columns = 3;
          } else {
            columns = 5;
          }

          return Wrap(
            spacing: 10,
            runSpacing: 10,
            children: actions.map((action) {
              final width = math.max(
                80.0,
                (constraints.maxWidth - ((columns - 1) * 10)) / columns,
              );

              return SizedBox(
                width: width,
                child: _QuickActionButton(action: action),
              );
            }).toList(),
          );
        },
      ),
    );
  }

  // ============================================================
  // RECENT ACTIVITY
  // ============================================================

  Widget _buildRecentActivity(
    BuildContext context,
    dynamic summary,
    bool mobile,
    bool tablet,
    bool desktop,
  ) {
    if (desktop) {
      return Row(
        children: [
          Expanded(
            child: _activityCard(
              "RECENT LOANS",
              Icons.account_balance,
              _loanActivity(summary.recentLoans),
            ),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: _activityCard(
              "RECENT PAYMENTS",
              Icons.payments,
              _paymentActivity(summary.recentPayments),
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        _activityCard(
          "RECENT LOANS",
          Icons.account_balance,
          _loanActivity(summary.recentLoans),
        ),
        const SizedBox(height: 12),
        _activityCard(
          "RECENT PAYMENTS",
          Icons.payments,
          _paymentActivity(summary.recentPayments),
        ),
      ],
    );
  }

  // ============================================================
  // ACTIVITY CARD
  // ============================================================

  Widget _activityCard(
    String title,
    IconData icon,
    Widget child,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.silverBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppTheme.goldDark, size: 20),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13.5,
                  color: AppTheme.darkNavy,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Divider(height: 1),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }

  // ============================================================
  // LOAN ACTIVITY
  // ============================================================

  Widget _loanActivity(List<Loan> loans) {
    if (loans.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Text("No recent loans", style: TextStyle(color: Colors.black54, fontSize: 12)),
      );
    }

    return Column(
      children: loans.map((loan) {
        return _activityRow(
          loan.loanNo,
          AppConstants.formatCurrency(loan.principalAmount),
          loan.status,
        );
      }).toList(),
    );
  }

  // ============================================================
  // PAYMENT ACTIVITY
  // ============================================================

  Widget _paymentActivity(List<Payment> payments) {
    if (payments.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Text("No recent payments", style: TextStyle(color: Colors.black54, fontSize: 12)),
      );
    }

    return Column(
      children: payments.map((payment) {
        return _activityRow(
          payment.receiptNo,
          AppConstants.formatCurrency(payment.amount),
          "Paid",
        );
      }).toList(),
    );
  }

  // ============================================================
  // ACTIVITY ROW
  // ============================================================

  Widget _activityRow(
    String title,
    String amount,
    String status,
  ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.silverBorder.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12.5,
                    color: AppTheme.darkNavy,
                  ),
                ),
                Text(
                  status,
                  style: const TextStyle(
                    fontSize: 10.5,
                    color: Colors.black54,
                  ),
                ),
              ],
            ),
          ),
          Text(
            amount,
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 12.5,
              color: Color(0xFFB8860B),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// MOBILE SHORTCUT MODEL
// ============================================================

class _MobileShortcut {
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _MobileShortcut({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
  });
}

// ============================================================
// QUICK ACTION MODEL
// ============================================================

class _QuickAction {
  final String label;
  final IconData icon;
  final bool primary;
  final VoidCallback onTap;

  const _QuickAction(
    this.label,
    this.icon,
    this.primary,
    this.onTap,
  );
}

class _QuickActionButton extends StatefulWidget {
  final _QuickAction action;

  const _QuickActionButton({required this.action});

  @override
  State<_QuickActionButton> createState() => _QuickActionButtonState();
}

class _QuickActionButtonState extends State<_QuickActionButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        height: 70,
        transform: Matrix4.translationValues(0, _isHovered ? -2 : 0, 0),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: _isHovered ? AppTheme.goldPrimary : AppTheme.silverBorder,
            width: _isHovered ? 1.5 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: _isHovered
                  ? AppTheme.goldPrimary.withValues(alpha: 0.18)
                  : Colors.black.withValues(alpha: 0.03),
              blurRadius: _isHovered ? 12 : 6,
              offset: Offset(0, _isHovered ? 4 : 2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: widget.action.onTap,
            borderRadius: BorderRadius.circular(14),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  widget.action.icon,
                  size: 22,
                  color: _isHovered ? AppTheme.goldDark : AppTheme.darkNavy,
                ),
                const SizedBox(height: 6),
                Text(
                  widget.action.label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: _isHovered ? AppTheme.goldDark : AppTheme.darkNavy,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// DASHBOARD CARD
// ============================================================

class _DashboardCard extends StatefulWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color iconColor;
  final Color borderColor;
  final Color subtitleColor;
  final Color? backgroundColor;
  final bool hasFullBorder;
  final VoidCallback? onTap;

  const _DashboardCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.iconColor,
    required this.borderColor,
    required this.subtitleColor,
    this.backgroundColor,
    this.hasFullBorder = false,
    this.onTap,
  });

  @override
  State<_DashboardCard> createState() => _DashboardCardState();
}

class _DashboardCardState extends State<_DashboardCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final cardBg = widget.backgroundColor ?? Colors.white;
    final isGoldCard = widget.hasFullBorder;

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isGoldCard
                ? const Color(0xFFFBBF24)
                : (_isHovered ? widget.iconColor : const Color(0xFFE2E8F0)),
            width: isGoldCard ? 1.5 : (_isHovered ? 1.5 : 1.0),
          ),
          boxShadow: [
            BoxShadow(
              color: widget.iconColor.withValues(alpha: _isHovered ? 0.18 : 0.04),
              blurRadius: _isHovered ? 12 : 6,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: Stack(
            children: [
              // Left Vertical Accent Stripe (For non-gold cards)
              if (!isGoldCard)
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  child: Container(
                    width: 4.5,
                    decoration: BoxDecoration(
                      color: widget.iconColor,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(15),
                        bottomLeft: Radius.circular(15),
                      ),
                    ),
                  ),
                ),

              // Main Card Content
              Positioned.fill(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: widget.onTap,
                    borderRadius: BorderRadius.circular(15),
                    child: Padding(
                      padding: EdgeInsets.only(
                        left: !isGoldCard ? 16 : 14,
                        right: 14,
                        top: 12,
                        bottom: 12,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // Top Row: Icon Badge + VIEW Tag
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: widget.iconColor.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Icon(
                                  widget.icon,
                                  size: 18,
                                  color: widget.iconColor,
                                ),
                              ),
                              if (widget.onTap != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF1F5F9),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: const Color(0xFFE2E8F0),
                                    ),
                                  ),
                                  child: const Text(
                                    'VIEW',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 0.6,
                                      color: AppTheme.darkNavy,
                                    ),
                                  ),
                                ),
                            ],
                          ),

                          const SizedBox(height: 10),

                          // Middle Big Value
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              widget.value.isNotEmpty ? widget.value : '0',
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w900,
                                color: AppTheme.darkNavy,
                                letterSpacing: -0.3,
                              ),
                            ),
                          ),

                          const SizedBox(height: 8),

                          // Bottom Title & Subtitle
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                widget.title,
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.darkNavy,
                                  letterSpacing: 0.4,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 1),
                              Text(
                                widget.subtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 10,
                                  color: widget.subtitleColor,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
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
      ),
    );
  }
}

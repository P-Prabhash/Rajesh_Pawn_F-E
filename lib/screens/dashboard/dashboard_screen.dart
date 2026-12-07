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
import '../../providers/mobile_title_provider.dart';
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
  String _selectedType = 'This Month';

  static const List<String> _typeDropdownOptions = [
    'All',
    'Loan Created',
    'Additional Loan',
    'Interest Payment',
    'Principal Payment',
    'Full Payment',
    'Loan Released',
    'Loan Closed',
    'Today',
    'Yesterday',
    'This Week',
    'Last Week',
    'This Month',
    'Last Month',
    'This Year',
    'Custom',
  ];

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
    final provider = context.read<DashboardProvider>();

    _selectedType = provider.filterType.isNotEmpty ? provider.filterType : 'This Month';
    _fromDate = provider.fromDate;
    _toDate = provider.toDate;

    if (_fromDate == null || _toDate == null) {
      _calculateDatesForPreset(_selectedType);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      try {
        context.read<MobileTitleProvider>().setTitle('Dashboard');
      } catch (_) {}
      _fetchFilteredDashboard();
    });
  }

  void _calculateDatesForPreset(String val) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    if (val == 'Today') {
      _fromDate = today;
      _toDate = today;
    } else if (val == 'Yesterday') {
      final yest = today.subtract(const Duration(days: 1));
      _fromDate = yest;
      _toDate = yest;
    } else if (val == 'This Week') {
      final monday = today.subtract(Duration(days: today.weekday - 1));
      _fromDate = monday;
      _toDate = today;
    } else if (val == 'Last Week') {
      final lastMonday = today.subtract(Duration(days: today.weekday + 6));
      final lastSunday = lastMonday.add(const Duration(days: 6));
      _fromDate = lastMonday;
      _toDate = lastSunday;
    } else if (val == 'This Month') {
      _fromDate = DateTime(today.year, today.month, 1);
      _toDate = today;
    } else if (val == 'Last Month') {
      _fromDate = DateTime(today.year, today.month - 1, 1);
      _toDate = DateTime(today.year, today.month, 0);
    } else if (val == 'This Year') {
      _fromDate = DateTime(today.year, 1, 1);
      _toDate = today;
    } else if (val == 'All') {
      _fromDate = null;
      _toDate = null;
    }
  }

  void _applyFilter() {
    _fetchFilteredDashboard();
  }

  void _clearFilter() {
    setState(() {
      _selectedType = 'All';
      _fromDate = null;
      _toDate = null;
    });
    _fetchFilteredDashboard();
  }

  void _fetchFilteredDashboard() {
    final startStr = _fromDate != null ? DateFormat('yyyy-MM-dd').format(_fromDate!) : null;
    final endStr = _toDate != null ? DateFormat('yyyy-MM-dd').format(_toDate!) : null;

    final provider = context.read<DashboardProvider>();
    provider.setFilterState(type: _selectedType, from: _fromDate, to: _toDate);

    provider.fetchSummary(
      startDate: startStr,
      endDate: endStr,
      type: _selectedType.toLowerCase().replaceAll(' ', '_'),
    );
  }

  void _onTypeChanged(String val) {
    setState(() {
      _selectedType = val;
      if (val != 'Custom') {
        _calculateDatesForPreset(val);
      }
    });

    _fetchFilteredDashboard();
  }

  Future<void> _selectFromDate(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _fromDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      builder: (ctx, child) {
        return Theme(
          data: ThemeData.light().copyWith(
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

    if (!mounted) return;
    if (picked != null) {
      if (_toDate != null && picked.isAfter(_toDate!)) {
        AppNotification.validation(
          context,
          'From Date cannot be later than To Date.',
        );
        return;
      }
      setState(() {
        _fromDate = picked;
        _selectedType = 'Custom';
      });
      _fetchFilteredDashboard();
    }
  }

  Future<void> _selectToDate(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _toDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      builder: (ctx, child) {
        return Theme(
          data: ThemeData.light().copyWith(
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

    if (!mounted) return;
    if (picked != null) {
      if (_fromDate != null && picked.isBefore(_fromDate!)) {
        AppNotification.validation(
          context,
          'To Date cannot be earlier than From Date.',
        );
        return;
      }
      setState(() {
        _toDate = picked;
        _selectedType = 'Custom';
      });
      _fetchFilteredDashboard();
    }
  }

  Widget _buildBannerDateControl({
    required String label,
    required DateTime? date,
    required VoidCallback onTap,
  }) {
    final dateStr = date != null ? DateFormat('dd MMM yyyy').format(date) : 'Select Date';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white70,
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 3),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.white30),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  dateStr,
                  style: GoogleFonts.plusJakartaSans(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  Icons.calendar_today_outlined,
                  size: 14,
                  color: AppTheme.accentGold,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBannerTypeDropdown() {
    final currentVal = _typeDropdownOptions.contains(_selectedType) ? _selectedType : 'All';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Type',
          style: TextStyle(
            color: Colors.white70,
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 3),
        Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.white30),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: currentVal,
              isDense: true,
              dropdownColor: AppTheme.primaryDarkTeal,
              icon: const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: AppTheme.accentGold,
              ),
              style: GoogleFonts.plusJakartaSans(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
              ),
              items: _typeDropdownOptions.map((opt) {
                return DropdownMenuItem<String>(
                  value: opt,
                  child: Text(opt, style: const TextStyle(color: Colors.white)),
                );
              }).toList(),
              onChanged: (val) {
                if (val != null) {
                  _onTypeChanged(val);
                }
              },
            ),
          ),
        ),
      ],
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
        onRefresh: () async => _fetchFilteredDashboard(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.all(mobile ? 10 : (tablet ? 14 : 20)),
          child: mobile
              ? _buildMobileDashboard(context, dashboard, summary)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildPremiumHeader(mobile),
                    const SizedBox(height: 20),
                    _buildSectionTitle("BUSINESS OVERVIEW"),
                    const SizedBox(height: 10),
                    if (dashboard.isLoading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 40),
                        child: Center(
                          child: CircularProgressIndicator(color: AppTheme.goldPrimary),
                        ),
                      )
                    else if (dashboard.errorMessage != null && summary.totalCustomers == 0)
                      _buildErrorWidget(dashboard)
                    else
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

  Widget _buildErrorWidget(DashboardProvider dashboard) {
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
            onPressed: () => _fetchFilteredDashboard(),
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
      return _buildErrorWidget(dashboard);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. DASHBOARD BRANDING & FILTER BANNER
        _buildSingleMergedBanner(true),
        const SizedBox(height: 14),

        // 2. QUICK SHORTCUTS (4 EQUAL CARDS)
        _buildMobileQuickShortcuts(),
        const SizedBox(height: 16),

        // 3. BUSINESS OVERVIEW WITH FILTER DROPDOWN
        _buildMobileBusinessOverviewHeader(),
        const SizedBox(height: 10),
        if (dashboard.isLoading)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 30),
            child: Center(
              child: CircularProgressIndicator(color: AppTheme.goldPrimary),
            ),
          )
        else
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
        gradient: const LinearGradient(
          colors: [
            Color(0xFF1E0A2A),
            Color(0xFF0C101B),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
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

  Widget _buildMobileDateControl({
    required String label,
    required DateTime? date,
    required VoidCallback onTap,
  }) {
    final dateStr = date != null ? DateFormat('dd MMM yyyy').format(date) : 'Select Date';

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTheme.silverBorder),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 8.5,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.silverDark,
                  ),
                ),
                Text(
                  dateStr,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.darkNavy,
                  ),
                ),
              ],
            ),
            const Icon(
              Icons.calendar_today_outlined,
              size: 15,
              color: AppTheme.goldDark,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileBusinessOverviewHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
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
                  value: _selectedType,
                  isDense: true,
                  icon: const Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 18,
                    color: AppTheme.darkNavy,
                  ),
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.darkNavy,
                  ),
                  items: const [
                    DropdownMenuItem(value: 'Today', child: Text('Today')),
                    DropdownMenuItem(value: 'Yesterday', child: Text('Yesterday')),
                    DropdownMenuItem(value: 'This Week', child: Text('This Week')),
                    DropdownMenuItem(value: 'Last Week', child: Text('Last Week')),
                    DropdownMenuItem(value: 'This Month', child: Text('This Month')),
                    DropdownMenuItem(value: 'Last Month', child: Text('Last Month')),
                    DropdownMenuItem(value: 'This Year', child: Text('This Year')),
                    DropdownMenuItem(value: 'Custom', child: Text('Custom')),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      _onTypeChanged(val);
                    }
                  },
                ),
              ),
            ),
          ],
        ),
        if (_selectedType == 'Custom') ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _buildMobileDateControl(
                  label: 'From Date',
                  date: _fromDate,
                  onTap: () => _selectFromDate(context),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildMobileDateControl(
                  label: 'To Date',
                  date: _toDate,
                  onTap: () => _selectToDate(context),
                ),
              ),
            ],
          ),
        ],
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
      childAspectRatio: 1.08,
      children: [
        _DashboardCard(
          title: "Customers",
          value: summary.totalCustomers.toString(),
          subtitle: "Registered",
          icon: Icons.people_alt_rounded,
          cardBgColor: AppTheme.kpiCustomerBlue,
          accentColor: const Color(0xFF2563EB),
          onTap: () => widget.onNavigate(1),
        ),
        _DashboardCard(
          title: "Gold Items",
          value: summary.totalGoldItems.toString(),
          subtitle: AppConstants.formatWeight(summary.totalGoldWeight),
          icon: Icons.diamond_outlined,
          cardBgColor: AppTheme.kpiGoldCream,
          accentColor: const Color(0xFFD97706),
          onTap: () => widget.onNavigate(4),
        ),
        _DashboardCard(
          title: "Total Loan",
          value: AppConstants.formatCurrency(summary.totalGivenLoan),
          subtitle: "Principal",
          icon: Icons.account_balance_wallet_outlined,
          cardBgColor: AppTheme.kpiLoanMint,
          accentColor: const Color(0xFF059669),
          onTap: () => widget.onNavigate(2),
        ),
        _DashboardCard(
          title: "Outstanding",
          value: AppConstants.formatCurrency(summary.totalOutstanding),
          subtitle: "Active Balance",
          icon: Icons.warning_amber_rounded,
          cardBgColor: AppTheme.kpiOutstandingPink,
          accentColor: const Color(0xFFDC2626),
          onTap: () => widget.onNavigate(2),
        ),
        _DashboardCard(
          title: "Collection",
          value: AppConstants.formatCurrency(summary.totalCollection),
          subtitle: "Received",
          icon: Icons.payments_outlined,
          cardBgColor: AppTheme.kpiCollectionLavender,
          accentColor: const Color(0xFF4F46E5),
          onTap: () => widget.onNavigate(3),
        ),
        _DashboardCard(
          title: "Partial",
          value: AppConstants.formatCurrency(summary.totalPartial),
          subtitle: "${summary.totalPartialCount} Payments",
          icon: Icons.pie_chart_outline_rounded,
          cardBgColor: AppTheme.kpiPartialCyan,
          accentColor: const Color(0xFF0891B2),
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
  // SINGLE MERGED BRANDING & DATE FILTER BANNER
  // ============================================================

  Widget _buildPremiumHeader(bool mobile) {
    return _buildSingleMergedBanner(mobile);
  }

  Widget _buildSingleMergedBanner(bool mobile) {
    return Container(
      width: double.infinity,
      height: mobile ? null : 88,
      padding: EdgeInsets.symmetric(
        horizontal: mobile ? 12 : 18,
        vertical: mobile ? 12 : 10,
      ),
      decoration: BoxDecoration(
        color: AppTheme.primaryDarkTeal, // #005B55
        gradient: const LinearGradient(
          colors: [Color(0xFF00443F), Color(0xFF005B55), Color(0xFF087F75)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppTheme.accentGold.withValues(alpha: 0.5),
          width: 1.2,
        ),
      ),
      child: Stack(
        children: [
          // Gold Curved Wave / Separator
          Positioned(
            right: mobile ? -30 : 250,
            top: -30,
            bottom: -30,
            child: Container(
              width: 100,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppTheme.accentGold.withValues(alpha: 0.18),
                  width: 20,
                ),
              ),
            ),
          ),

          // Main Single Merged Content Layout
          mobile
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppTheme.accentGold.withValues(alpha: 0.18),
                            shape: BoxShape.circle,
                            border: Border.all(color: AppTheme.accentGold, width: 1.5),
                          ),
                          child: const AppLogo(size: 32),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              RichText(
                                text: TextSpan(
                                  style: GoogleFonts.cinzel(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.8,
                                    color: Colors.white,
                                  ),
                                  children: const [
                                    TextSpan(text: "RAJESH "),
                                    TextSpan(
                                      text: "GOLD & PAWN",
                                      style: TextStyle(color: AppTheme.accentGold), // #F4C542
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                "Gold & Silver Pawn Loan Management System",
                                style: GoogleFonts.plusJakartaSans(
                                  color: Colors.white.withValues(alpha: 0.85),
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _buildBannerDateControl(
                            label: 'From',
                            date: _fromDate,
                            onTap: () => _selectFromDate(context),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildBannerDateControl(
                            label: 'To',
                            date: _toDate,
                            onTap: () => _selectToDate(context),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildBannerTypeDropdown(),
                        ),
                      ],
                    ),
                  ],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // LEFT SECTION: GOLD BANGLES / JEWELLERY MOTIF
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppTheme.accentGold.withValues(alpha: 0.18),
                        shape: BoxShape.circle,
                        border: Border.all(color: AppTheme.accentGold, width: 1.5),
                      ),
                      child: const AppLogo(size: 34),
                    ),

                    const SizedBox(width: 12),

                    // CENTER SECTION: COMPANY BRANDING TEXT
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          RichText(
                            text: TextSpan(
                              style: GoogleFonts.cinzel(
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.8,
                                color: Colors.white,
                              ),
                              children: const [
                                TextSpan(text: "RAJESH "),
                                TextSpan(
                                  text: "GOLD & PAWN",
                                  style: TextStyle(color: AppTheme.accentGold), // #F4C542
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            "Gold & Silver Pawn Loan Management System",
                            style: GoogleFonts.plusJakartaSans(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(width: 16),

                    // VERTICAL DIVIDER LINE
                    Container(
                      width: 1.2,
                      height: 32,
                      color: Colors.white.withValues(alpha: 0.22),
                    ),

                    const SizedBox(width: 16),

                    // RIGHT SECTION: FROM DATE, TO DATE, TYPE DROPDOWN
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          _buildBannerDateControl(
                            label: 'From',
                            date: _fromDate,
                            onTap: () => _selectFromDate(context),
                          ),
                          const SizedBox(width: 8),
                          _buildBannerDateControl(
                            label: 'To',
                            date: _toDate,
                            onTap: () => _selectToDate(context),
                          ),
                          const SizedBox(width: 10),
                          _buildBannerTypeDropdown(),
                        ],
                      ),
                    ),
                  ],
                ),
        ],
      ),
    );
  }

  // ============================================================
  // SECTION TITLE
  // ============================================================

  Widget _buildSectionTitle(String title) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(
            color: AppTheme.accentGold, // #F4C542 Gold Indicator
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: GoogleFonts.plusJakartaSans(
            color: AppTheme.mainText,
            fontSize: 15,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.5,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // KPI SECTION (EXACT 9 PASTEL CARDS WITH WATERMARK)
  // ============================================================

  Widget _buildKpiSection(
    dynamic summary,
    bool mobile,
    bool tablet,
    bool desktop,
  ) {
    final int row1Columns = mobile ? 2 : (tablet ? 3 : 5);
    final int row2Columns = mobile ? 2 : (tablet ? 2 : 4);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ROW 1: 5 CARDS
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: row1Columns,
          crossAxisSpacing: mobile ? 8 : 12,
          mainAxisSpacing: mobile ? 8 : 12,
          childAspectRatio: mobile ? 1.25 : 1.5,
          children: [
            _DashboardCard(
              title: "CUSTOMERS",
              value: summary.totalCustomers.toString(),
              subtitle: "Registered",
              icon: Icons.people_alt_rounded,
              cardBgColor: AppTheme.kpiCustomerBlue, // #EAF2FF
              accentColor: const Color(0xFF2563EB),
              onTap: () => widget.onNavigate(1),
            ),
            _DashboardCard(
              title: "GOLD ITEMS",
              value: summary.totalGoldItems.toString(),
              subtitle: AppConstants.formatWeight(summary.totalGoldWeight),
              icon: Icons.diamond_rounded,
              cardBgColor: AppTheme.kpiGoldCream, // #FFF6DA
              accentColor: const Color(0xFFD97706),
              onTap: () => widget.onNavigate(4),
            ),
            _DashboardCard(
              title: "TOTAL LOAN",
              value: AppConstants.formatCurrency(summary.totalGivenLoan),
              subtitle: "Principal",
              icon: Icons.account_balance_wallet_rounded,
              cardBgColor: AppTheme.kpiLoanMint, // #E4FAEF
              accentColor: const Color(0xFF059669),
              onTap: () => widget.onNavigate(2),
            ),
            _DashboardCard(
              title: "OUTSTANDING",
              value: AppConstants.formatCurrency(summary.totalOutstanding),
              subtitle: "Active Balance",
              icon: Icons.warning_amber_rounded,
              cardBgColor: AppTheme.kpiOutstandingPink, // #FCE9EF
              accentColor: const Color(0xFFDC2626),
              onTap: () => widget.onNavigate(2),
            ),
            _DashboardCard(
              title: "COLLECTION",
              value: AppConstants.formatCurrency(summary.totalCollection),
              subtitle: "Received",
              icon: Icons.payments_rounded,
              cardBgColor: AppTheme.kpiCollectionLavender, // #F3ECFF
              accentColor: const Color(0xFF4F46E5),
              onTap: () => widget.onNavigate(3),
            ),
          ],
        ),

        const SizedBox(height: 12),

        // ROW 2: 4 CARDS
        GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: row2Columns,
          crossAxisSpacing: mobile ? 8 : 12,
          mainAxisSpacing: mobile ? 8 : 12,
          childAspectRatio: mobile ? 1.25 : 1.8,
          children: [
            _DashboardCard(
              title: "PARTIAL",
              value: AppConstants.formatCurrency(summary.totalPartial),
              subtitle: "${summary.totalPartialCount} Payments",
              icon: Icons.pie_chart_outline_rounded,
              cardBgColor: AppTheme.kpiPartialCyan, // #E5F8FC
              accentColor: const Color(0xFF0891B2),
              onTap: () => widget.onNavigate(3),
            ),
            _DashboardCard(
              title: "TODAY LOANS",
              value: summary.todayGivenLoanCount.toString(),
              subtitle: "Created Today",
              icon: Icons.calendar_today_rounded,
              cardBgColor: AppTheme.kpiTodayGreen, // #EDFAE8
              accentColor: const Color(0xFF16A34A),
              onTap: () => widget.onNavigate(2),
            ),
            _DashboardCard(
              title: "CLOSED",
              value: summary.totalClosedLoans.toString(),
              subtitle: "Settled",
              icon: Icons.check_circle_outline_rounded,
              cardBgColor: AppTheme.kpiClosedRose, // #FCEAEA
              accentColor: const Color(0xFFE11D48),
              onTap: () => widget.onNavigate(2),
            ),
            _DashboardCard(
              title: "RELEASE",
              value: summary.totalReleases.toString(),
              subtitle: "Gold Released",
              icon: Icons.lock_open_rounded,
              cardBgColor: AppTheme.kpiReleasePurple, // #F1EBFF
              accentColor: const Color(0xFF7C3AED),
              onTap: () => widget.onNavigate(5),
            ),
          ],
        ),
      ],
    );
  }

  // ============================================================
  // QUICK ACTIONS (8 PASTEL CARDS)
  // ============================================================

  Widget _buildQuickActions(bool mobile) {
    final actions = [
      _QuickActionData(
        label: "New Customer",
        icon: Icons.person_add_rounded,
        bgColor: AppTheme.kpiLoanMint,
        borderColor: const Color(0xFFA7F3D0),
        iconColor: const Color(0xFF005B55),
        onTap: () => widget.onNavigate(1, initialParams: {"action": "new_customer"}),
      ),
      _QuickActionData(
        label: "Existing Customer",
        icon: Icons.person_search_rounded,
        bgColor: AppTheme.kpiCustomerBlue,
        borderColor: const Color(0xFFBFDBFE),
        iconColor: const Color(0xFF2563EB),
        onTap: () => widget.onNavigate(1),
      ),
      _QuickActionData(
        label: "New Pawn Loan",
        icon: Icons.add_circle_outline_rounded,
        bgColor: AppTheme.kpiTodayGreen,
        borderColor: const Color(0xFFBBF7D0),
        iconColor: const Color(0xFF16A34A),
        onTap: () => widget.onNavigate(2, initialParams: {"action": "new_loan"}),
      ),
      _QuickActionData(
        label: "Additional Loan",
        icon: Icons.layers_rounded,
        bgColor: AppTheme.kpiGoldCream,
        borderColor: const Color(0xFFFDE68A),
        iconColor: const Color(0xFFD97706),
        onTap: () => widget.onNavigate(2, initialParams: {"action": "additional_loan"}),
      ),
      _QuickActionData(
        label: "Payment",
        icon: Icons.payments_outlined,
        bgColor: AppTheme.kpiCollectionLavender,
        borderColor: const Color(0xFFDDD6FE),
        iconColor: const Color(0xFF4F46E5),
        onTap: () => widget.onNavigate(3, initialParams: {"action": "new_payment"}),
      ),
      _QuickActionData(
        label: "Partial Payment",
        icon: Icons.pie_chart_rounded,
        bgColor: AppTheme.kpiPartialCyan,
        borderColor: const Color(0xFFA5F3FC),
        iconColor: const Color(0xFF0891B2),
        onTap: () => widget.onNavigate(3, initialParams: {"action": "new_payment"}),
      ),
      _QuickActionData(
        label: "Close Loan",
        icon: Icons.lock_outline_rounded,
        bgColor: AppTheme.kpiClosedRose,
        borderColor: const Color(0xFFFECDD3),
        iconColor: const Color(0xFFE11D48),
        onTap: () => widget.onNavigate(2, initialParams: {"action": "close_loan"}),
      ),
      _QuickActionData(
        label: "Receipts",
        icon: Icons.receipt_long_rounded,
        bgColor: AppTheme.kpiCustomerBlue,
        borderColor: const Color(0xFFBFDBFE),
        iconColor: const Color(0xFF2563EB),
        onTap: () => widget.onNavigate(6),
      ),
    ];

    if (mobile) {
      return GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 2,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: 2.2,
        children: actions.map((a) => _QuickActionButton(action: a)).toList(),
      );
    }

    return Column(
      children: [
        Row(
          children: actions.take(5).map((a) {
            return Expanded(
              child: Padding(
                padding: const EdgeInsets.only(right: 10),
                child: _QuickActionButton(action: a),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            ...actions.skip(5).take(3).map((a) {
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: _QuickActionButton(action: a),
                ),
              );
            }).toList(),
            const Spacer(flex: 2),
          ],
        ),
      ],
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

class _QuickActionData {
  final String label;
  final IconData icon;
  final Color bgColor;
  final Color borderColor;
  final Color iconColor;
  final VoidCallback onTap;

  const _QuickActionData({
    required this.label,
    required this.icon,
    required this.bgColor,
    required this.borderColor,
    required this.iconColor,
    required this.onTap,
  });
}

class _QuickActionButton extends StatefulWidget {
  final _QuickActionData action;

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
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        height: 68,
        transform: Matrix4.translationValues(0, _isHovered ? -2 : 0, 0),
        decoration: BoxDecoration(
          color: widget.action.bgColor, // Soft Pastel Action Background
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: _isHovered ? widget.action.iconColor : widget.action.borderColor,
            width: _isHovered ? 1.5 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: _isHovered
                  ? widget.action.iconColor.withValues(alpha: 0.18)
                  : Colors.black.withValues(alpha: 0.03),
              blurRadius: _isHovered ? 10 : 4,
              offset: Offset(0, _isHovered ? 3 : 1),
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
                  size: 24,
                  color: widget.action.iconColor,
                ),
                const SizedBox(height: 4),
                Text(
                  widget.action.label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.mainText,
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
// EXACT KPI DASHBOARD CARD (WITH WATERMARK ICON)
// ============================================================

class _DashboardCard extends StatefulWidget {
  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color cardBgColor;
  final Color accentColor;
  final VoidCallback? onTap;

  const _DashboardCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.cardBgColor,
    required this.accentColor,
    this.onTap,
  });

  @override
  State<_DashboardCard> createState() => _DashboardCardState();
}

class _DashboardCardState extends State<_DashboardCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        height: 115,
        decoration: BoxDecoration(
          color: widget.cardBgColor, // Soft Pastel Background
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: _isHovered ? widget.accentColor : AppTheme.borderLight,
            width: _isHovered ? 1.5 : 1.0,
          ),
          // FLAT SHADOWLESS DESIGN
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: Stack(
            children: [
              // LEFT ACCENT BAR
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                child: Container(
                  width: 4.5,
                  color: widget.accentColor,
                ),
              ),

              // CARD CONTENT
              Positioned.fill(
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: widget.onTap,
                    borderRadius: BorderRadius.circular(15),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // TOP ROW: MAIN ICON + VALUE + VIEW TAG
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Row(
                                  children: [
                                    Icon(
                                      widget.icon,
                                      size: 30, // Increased Main Icon Size
                                      color: widget.accentColor,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        alignment: Alignment.centerLeft,
                                        child: Text(
                                          widget.value.isNotEmpty ? widget.value : '0',
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 21, // Increased Value Font Size
                                            fontWeight: FontWeight.w900,
                                            color: AppTheme.mainText,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (widget.onTap != null) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: widget.accentColor.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'VIEW',
                                    style: TextStyle(
                                      fontSize: 9.5, // Increased VIEW tag font size
                                      fontWeight: FontWeight.w800,
                                      color: widget.accentColor,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),

                          // BOTTOM ROW: TITLE & SUBTITLE
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.title,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 12.5, // Increased Title Font Size
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.6,
                                  color: AppTheme.mainText,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                widget.subtitle,
                                style: const TextStyle(
                                  fontSize: 11.5, // Increased Subtitle Font Size
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.secondaryText,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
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

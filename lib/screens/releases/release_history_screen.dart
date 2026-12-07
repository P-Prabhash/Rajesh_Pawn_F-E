// lib/screens/releases/release_history_screen.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../config/constants.dart';
import '../../config/theme.dart';
import '../../models/release.dart';
import '../../providers/release_provider.dart';
import '../../services/api_service.dart';
import '../../widgets/a4_receipt_viewer.dart';
import '../../widgets/app_notification.dart';
import '../../widgets/gold_badge.dart';
import 'partial_release_screen.dart';

class ReleaseHistoryScreen extends StatefulWidget {
  final Function(int tab, {Map<String, dynamic>? initialParams})? onNavigate;
  final Map<String, dynamic>? initialParams;

  const ReleaseHistoryScreen({
    super.key,
    this.onNavigate,
    this.initialParams,
  });

  @override
  State<ReleaseHistoryScreen> createState() => _ReleaseHistoryScreenState();
}

class _ReleaseHistoryScreenState extends State<ReleaseHistoryScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  bool _showReleaseForm = false;
  String _selectedTypeFilter = 'ALL';
  Map<String, dynamic>? _viewingReceiptData;

  @override
  void initState() {
    super.initState();

    if (widget.initialParams?['action'] == 'partial_release') {
      _showReleaseForm = true;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<ReleaseProvider>().fetchReleases();
      }
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openPartialReleaseModal() {
    setState(() {
      _showReleaseForm = true;
    });
  }

  Future<void> _printReceipt(PartialRelease release) async {
    try {
      final receipt = await ApiService.getReceipt(
        receiptNo: release.releaseNo,
      );

      if (!mounted) return;

      setState(() {
        _viewingReceiptData = receipt.rawData;
      });
    } catch (e) {
      if (!mounted) return;
      AppNotification.error(context, 'Receipt error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_viewingReceiptData != null) {
      return A4ReceiptViewer(
        receiptData: _viewingReceiptData!,
        onClose: () {
          setState(() {
            _viewingReceiptData = null;
          });
        },
      );
    }

    if (_showReleaseForm) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: PartialReleaseScreen(
          preselectedLoanId: widget.initialParams?['loan_id'],
          onBack: () {
            setState(() => _showReleaseForm = false);
            context.read<ReleaseProvider>().fetchReleases();
          },
        ),
      );
    }

    final provider = context.watch<ReleaseProvider>();
    final rawReleases = provider.releases;

    // Filter releases
    final releases = rawReleases.where((r) {
      if (_searchCtrl.text.isNotEmpty) {
        final query = _searchCtrl.text.toLowerCase();
        final matchNo = r.releaseNo.toLowerCase().contains(query);
        final matchLoan = (r.loanNo ?? '').toLowerCase().contains(query);
        final matchCustomer = (r.customerName ?? '').toLowerCase().contains(query);
        if (!matchNo && !matchLoan && !matchCustomer) return false;
      }
      if (_selectedTypeFilter != 'ALL') {
        return r.releaseType.toUpperCase() == _selectedTypeFilter;
      }
      return true;
    }).toList();

    final width = MediaQuery.of(context).size.width;
    final isMobile = width < 600;
    final isTablet = width >= 600 && width < 1100;
    final isDesktop = width >= 1100;

    // Metrics calculations
    final int totalCount = rawReleases.length;
    final double totalReleasedWeight = rawReleases.fold<double>(0.0, (sum, r) => sum + r.totalWeightReleased);
    final double totalPaymentAttached = rawReleases.fold<double>(0.0, (sum, r) => sum + (r.paymentAmount ?? 0.0));
    final int fullReleasesCount = rawReleases.where((r) => r.releaseType.toUpperCase().contains('FULL')).length;

    return Scaffold(
      backgroundColor: AppTheme.backgroundLight,
      body: SingleChildScrollView(
        padding: EdgeInsets.all(isMobile ? 12 : 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. TOP METRIC KPI CARDS
            _buildKpiSection(
              totalCount: totalCount,
              totalReleasedWeight: totalReleasedWeight,
              totalPaymentAttached: totalPaymentAttached,
              fullReleasesCount: fullReleasesCount,
              isMobile: isMobile,
              isTablet: isTablet,
            ),

            const SizedBox(height: 18),

            // 2. SEARCH & ACTION BAR
            Container(
              padding: EdgeInsets.all(isMobile ? 12 : 16),
              decoration: AppTheme.cardDecoration(hasShadow: true),
              child: Column(
                children: [
                  Row(
                    children: [
                      // SEARCH
                      Expanded(
                        child: TextField(
                          controller: _searchCtrl,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 13.5,
                            color: AppTheme.darkNavy,
                            fontWeight: FontWeight.w600,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Search Release No, Loan No, Customer Name...',
                            hintStyle: const TextStyle(color: AppTheme.silverDark, fontSize: 13),
                            prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.goldDark, size: 20),
                            suffixIcon: _searchCtrl.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear_rounded, size: 18, color: AppTheme.silverDark),
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      setState(() {});
                                    },
                                  )
                                : null,
                            contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                            filled: true,
                            fillColor: AppTheme.silverLight,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: AppTheme.silverBorder, width: 0.8),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: AppTheme.goldPrimary, width: 1.5),
                            ),
                          ),
                          onChanged: (val) {
                            setState(() {});
                          },
                        ),
                      ),

                      const SizedBox(width: 12),

                      // NEW RELEASE BUTTON
                      Container(
                        decoration: BoxDecoration(
                          gradient: AppTheme.goldGradient,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x33D4AF37),
                              blurRadius: 10,
                              offset: Offset(0, 4),
                            ),
                          ],
                        ),
                        child: ElevatedButton.icon(
                          onPressed: _openPartialReleaseModal,
                          icon: const Icon(Icons.lock_open_rounded, size: 19, color: AppTheme.darkNavy),
                          label: Text(
                            isMobile ? 'Release' : 'New Partial Release',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.darkNavy,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            padding: EdgeInsets.symmetric(
                              horizontal: isMobile ? 14 : 20,
                              vertical: 14,
                            ),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // FILTER CHIPS ROW
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Wrap(
                        spacing: 8,
                        children: [
                          _buildFilterChip('ALL', 'All Releases (${rawReleases.length})'),
                          _buildFilterChip('PARTIAL_RELEASE', 'Partial Releases'),
                          _buildFilterChip('FULL_RELEASE', 'Full Releases'),
                        ],
                      ),
                      if (!isMobile)
                        Text(
                          'Showing ${releases.length} Release Records',
                          style: const TextStyle(
                            color: AppTheme.silverDark,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // 3. MAIN DATA TABLE / CARDS
            if (provider.isLoading)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(60),
                decoration: AppTheme.cardDecoration(),
                child: const Center(
                  child: CircularProgressIndicator(color: AppTheme.goldPrimary),
                ),
              )
            else if (releases.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(50),
                decoration: AppTheme.cardDecoration(),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppTheme.goldLight.withValues(alpha: 0.5),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.lock_open_rounded,
                          size: 48,
                          color: AppTheme.goldDark,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No Release Records Found',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.darkNavy,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'No gold release transactions match your filter criteria or search query.',
                        style: TextStyle(color: AppTheme.silverDark, fontSize: 13),
                      ),
                      const SizedBox(height: 18),
                      ElevatedButton.icon(
                        onPressed: _openPartialReleaseModal,
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('New Partial Release', style: TextStyle(fontWeight: FontWeight.bold)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.goldPrimary,
                          foregroundColor: AppTheme.darkNavy,
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else if (isDesktop)
              _buildDesktopTable(releases)
            else
              _buildMobileCardsList(releases),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // KPI METRIC CARDS ROW
  // ============================================================

  Widget _buildKpiSection({
    required int totalCount,
    required double totalReleasedWeight,
    required double totalPaymentAttached,
    required int fullReleasesCount,
    required bool isMobile,
    required bool isTablet,
  }) {
    final int crossAxisCount = isMobile ? 2 : (isTablet ? 2 : 4);

    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: crossAxisCount,
      crossAxisSpacing: isMobile ? 10 : 14,
      mainAxisSpacing: isMobile ? 10 : 14,
      childAspectRatio: isMobile ? 1.6 : (isTablet ? 2.2 : 2.7),
      children: [
        _buildMetricCard(
          title: 'TOTAL RELEASES',
          value: totalCount.toString(),
          subtitle: 'Gold Release Transactions',
          icon: Icons.lock_open_rounded,
          accentColor: const Color(0xFF2563EB),
          bgColor: const Color(0xFFEFF6FF),
        ),
        _buildMetricCard(
          title: 'WEIGHT RELEASED',
          value: AppConstants.formatWeight(totalReleasedWeight),
          subtitle: 'Returned Collateral',
          icon: Icons.diamond_outlined,
          accentColor: AppTheme.secondaryTeal,
          bgColor: const Color(0xFFE4FAEF),
        ),
        _buildMetricCard(
          title: 'PAYMENT ATTACHED',
          value: AppConstants.formatCurrency(totalPaymentAttached),
          subtitle: 'Settlement Collections',
          icon: Icons.payments_rounded,
          accentColor: const Color(0xFF059669),
          bgColor: const Color(0xFFECFDF5),
        ),
        _buildMetricCard(
          title: 'FULL SETTLEMENTS',
          value: fullReleasesCount.toString(),
          subtitle: 'Complete Loan Releases',
          icon: Icons.check_circle_outline_rounded,
          accentColor: const Color(0xFF4F46E5),
          bgColor: const Color(0xFFEEF2FF),
        ),
      ],
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color accentColor,
    required Color bgColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: AppTheme.cardDecoration(hasShadow: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.8,
                  color: AppTheme.silverDark,
                ),
              ),
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: accentColor),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: AppTheme.darkNavy,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              color: AppTheme.silverDark,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String value, String label) {
    final isSelected = _selectedTypeFilter == value;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) {
        setState(() {
          _selectedTypeFilter = value;
        });
      },
      selectedColor: AppTheme.darkNavy,
      backgroundColor: AppTheme.silverLight,
      labelStyle: TextStyle(
        fontSize: 11.5,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
        color: isSelected ? Colors.white : AppTheme.darkNavy,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(
          color: isSelected ? AppTheme.darkNavy : AppTheme.silverBorder,
          width: 0.8,
        ),
      ),
      showCheckmark: false,
    );
  }

  // ============================================================
  // DESKTOP DATA TABLE
  // ============================================================

  Widget _buildDesktopTable(List<PartialRelease> releases) {
    return Container(
      width: double.infinity,
      decoration: AppTheme.cardDecoration(hasShadow: true),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Scrollbar(
              thumbVisibility: true,
              child: SingleChildScrollView(
                primary: true,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: constraints.maxWidth),
                    child: DataTable(
                      headingRowColor: WidgetStateProperty.all(AppTheme.sidebarBackground), // #57707A Teal
                      dataRowMinHeight: 62,
                      dataRowMaxHeight: 68,
                      columnSpacing: 24,
                      horizontalMargin: 18,
                      columns: [
                        _buildTableHeader('Release No'),
                        _buildTableHeader('Loan No'),
                        _buildTableHeader('Customer Owner'),
                        _buildTableHeader('Release Date & Time'),
                        _buildTableHeader('Released Weight (g)'),
                        _buildTableHeader('Payment Attached'),
                        _buildTableHeader('Release Type'),
                        _buildTableHeader('Actions'),
                      ],
                      rows: releases.map((r) {
                        return DataRow(
                          cells: [
                            // RELEASE NO
                            DataCell(
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: AppTheme.silverLight,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: AppTheme.silverBorder),
                                ),
                                child: Text(
                                  r.releaseNo,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.darkNavy,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),

                            // LOAN NO
                            DataCell(
                              Text(
                                r.loanNo ?? '-',
                                style: GoogleFonts.plusJakartaSans(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: AppTheme.darkNavy,
                                ),
                              ),
                            ),

                            // CUSTOMER
                            DataCell(
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    r.customerName ?? 'Customer',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: AppTheme.darkNavy,
                                    ),
                                  ),
                                  if ((r.customerCode ?? '').isNotEmpty)
                                    Text(
                                      r.customerCode!,
                                      style: const TextStyle(fontSize: 10.5, color: AppTheme.silverDark),
                                    ),
                                ],
                              ),
                            ),

                            // RELEASE DATE
                            DataCell(
                              Text(
                                '${r.releaseDate} ${r.releaseTime}'.trim(),
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.darkNavy),
                              ),
                            ),

                            // WEIGHT RELEASED
                            DataCell(
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEF3C7),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: AppTheme.goldPrimary.withValues(alpha: 0.4)),
                                ),
                                child: Text(
                                  AppConstants.formatWeight(r.totalWeightReleased),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                    color: AppTheme.goldDark,
                                  ),
                                ),
                              ),
                            ),

                            // PAYMENT ATTACHED
                            DataCell(
                              Text(
                                AppConstants.formatCurrency(r.paymentAmount ?? 0.0),
                                style: GoogleFonts.plusJakartaSans(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                  color: (r.paymentAmount ?? 0.0) > 0 ? const Color(0xFF059669) : AppTheme.silverDark,
                                ),
                              ),
                            ),

                            // RELEASE TYPE
                            DataCell(
                              GoldBadge(status: r.releaseType),
                            ),

                            // ACTIONS
                            DataCell(
                              IconButton(
                                tooltip: 'Print Release Receipt',
                                icon: const Icon(Icons.print_outlined, size: 18, color: AppTheme.goldDark),
                                onPressed: () => _printReceipt(r),
                              ),
                            ),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  DataColumn _buildTableHeader(String label) {
    return DataColumn(
      label: Text(
        label,
        style: GoogleFonts.plusJakartaSans(
          fontWeight: FontWeight.bold,
          fontSize: 12.5,
          color: Colors.white,
        ),
      ),
    );
  }

  // ============================================================
  // MOBILE CARDS LIST
  // ============================================================

  Widget _buildMobileCardsList(List<PartialRelease> releases) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: releases.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final r = releases[index];

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: AppTheme.cardDecoration(hasShadow: true),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppTheme.silverLight,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: AppTheme.silverBorder),
                    ),
                    child: Text(
                      r.releaseNo,
                      style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.bold,
                        fontSize: 11.5,
                        color: AppTheme.darkNavy,
                      ),
                    ),
                  ),
                  GoldBadge(status: r.releaseType),
                ],
              ),
              const Divider(height: 18, color: AppTheme.silverBorder),
              Text(
                r.customerName ?? 'Customer',
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: AppTheme.darkNavy,
                ),
              ),
              Text(
                'Loan: ${r.loanNo ?? "-"} • ${r.releaseDate} ${r.releaseTime}'.trim(),
                style: const TextStyle(fontSize: 11.5, color: AppTheme.silverDark),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Weight Released', style: TextStyle(fontSize: 10.5, color: AppTheme.silverDark)),
                      Text(
                        AppConstants.formatWeight(r.totalWeightReleased),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w900,
                          color: AppTheme.goldDark,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.print_outlined, color: AppTheme.goldDark),
                    onPressed: () => _printReceipt(r),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

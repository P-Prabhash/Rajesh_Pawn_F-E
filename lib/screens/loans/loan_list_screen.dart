// lib/screens/loans/loan_list_screen.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../config/constants.dart';
import '../../config/theme.dart';
import '../../models/loan.dart';
import '../../providers/loan_provider.dart';
import '../../services/api_service.dart';
import '../../widgets/a4_receipt_viewer.dart';
import '../../widgets/app_notification.dart';
import '../../widgets/gold_badge.dart';

import 'close_loan_screen.dart';
import 'create_additional_loan_screen.dart';
import 'create_existing_loan_screen.dart';
import 'create_new_loan_screen.dart';
import 'loan_details_screen.dart';

import '../payments/payment_screen.dart';
import '../releases/partial_release_screen.dart';

class LoanListScreen extends StatefulWidget {
  final Function(
    int tab, {
    Map<String, dynamic>? initialParams,
  })? onNavigate;
  final Map<String, dynamic>? initialParams;

  const LoanListScreen({
    super.key,
    this.onNavigate,
    this.initialParams,
  });

  @override
  State<LoanListScreen> createState() => _LoanListScreenState();
}

class _LoanListScreenState extends State<LoanListScreen> {
  final TextEditingController _searchCtrl = TextEditingController();

  String _selectedStatusFilter = 'ALL';
  String _selectedTypeFilter = 'ALL';
  String? _activeSubView;
  int? _activeCloseLoanId;
  int? _viewingLoanId;
  Map<String, dynamic>? _viewingReceiptData;

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    if (widget.initialParams != null) {
      final action = widget.initialParams!['action'];
      if (action == 'new_loan' || action == 'existing_loan' || action == 'additional_loan') {
        _activeSubView = action;
        _viewingLoanId = null;
      } else if (action == 'close_loan' && widget.initialParams!.containsKey('loan_id')) {
        _activeSubView = 'close_loan';
        _activeCloseLoanId = widget.initialParams!['loan_id'];
        _viewingLoanId = null;
      } else if (action == 'view_loan' && widget.initialParams!.containsKey('loan_id')) {
        _viewingLoanId = widget.initialParams!['loan_id'];
        _activeSubView = null;
      } else if (widget.initialParams!.containsKey('viewingLoanId')) {
        _viewingLoanId = widget.initialParams!['viewingLoanId'];
        _activeSubView = null;
      } else if (widget.initialParams!.containsKey('loanId')) {
        _viewingLoanId = widget.initialParams!['loanId'];
        _activeSubView = null;
      }
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<LoanProvider>().fetchLoans();
      }
    });
  }

  @override
  void didUpdateWidget(covariant LoanListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialParams != oldWidget.initialParams && widget.initialParams != null) {
      final action = widget.initialParams!['action'];
      if (action == 'new_loan' || action == 'existing_loan' || action == 'additional_loan') {
        setState(() {
          _activeSubView = action;
          _viewingLoanId = null;
        });
      } else if (action == 'close_loan' && widget.initialParams!.containsKey('loan_id')) {
        setState(() {
          _activeSubView = 'close_loan';
          _activeCloseLoanId = widget.initialParams!['loan_id'];
          _viewingLoanId = null;
        });
      } else if (action == 'view_loan' && widget.initialParams!.containsKey('loan_id')) {
        setState(() {
          _viewingLoanId = widget.initialParams!['loan_id'];
          _activeSubView = null;
        });
      } else if (widget.initialParams!.containsKey('viewingLoanId')) {
        setState(() {
          _viewingLoanId = widget.initialParams!['viewingLoanId'];
          _activeSubView = null;
        });
      } else if (widget.initialParams!.containsKey('loanId')) {
        setState(() {
          _viewingLoanId = widget.initialParams!['loanId'];
          _activeSubView = null;
        });
      }
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  // ============================================================
  // LOAN TYPE HELPER
  // ============================================================

  Widget _buildLoanTypeSymbol(String loanType, {double size = 28}) {
    final type = loanType.toUpperCase().trim();
    final bool isNewLoan = type == 'NEW_LOAN' || type == 'NEW' || type == '*';
    final bool isExistingLoan = type == 'EXISTING_LOAN' || type == 'EXISTING' || type == '#';

    final String symbol = isNewLoan
        ? '*'
        : isExistingLoan
            ? '#'
            : '+';

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: isNewLoan
            ? const Color(0xFFEFF6FF)
            : isExistingLoan
                ? const Color(0xFFF3E8FF)
                : AppTheme.silverLight,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: isNewLoan
              ? const Color(0xFF93C5FD)
              : isExistingLoan
                  ? const Color(0xFFC084FC)
                  : AppTheme.silverBorder,
        ),
      ),
      child: Center(
        child: Text(
          symbol,
          style: TextStyle(
            fontSize: isNewLoan || isExistingLoan ? 16 : 12,
            fontWeight: FontWeight.w900,
            color: isNewLoan
                ? const Color(0xFF1D4ED8)
                : isExistingLoan
                    ? const Color(0xFF7E22CE)
                    : AppTheme.darkNavy,
          ),
        ),
      ),
    );
  }

  // ============================================================
  // FILTER FETCH
  // ============================================================

  void _fetchWithFilters({
    String? search,
    String? status,
    String? loanType,
  }) {
    final provider = context.read<LoanProvider>();

    provider.fetchLoans(
      status: status ?? (_selectedStatusFilter == 'ALL' ? null : _selectedStatusFilter),
      loanType: loanType ?? (_selectedTypeFilter == 'ALL' ? null : _selectedTypeFilter),
      search: search ?? _searchCtrl.text.trim(),
    );
  }

  // ============================================================
  // ACTIONS
  // ============================================================

  void _openNewLoanModal() {
    setState(() {
      _activeSubView = 'new_loan';
    });
  }

  void _openExistingLoanModal() {
    setState(() {
      _activeSubView = 'existing_loan';
    });
  }

  void _openAdditionalLoanModal() {
    setState(() {
      _activeSubView = 'additional_loan';
    });
  }

  Future<void> _printReceipt(Loan loan) async {
    try {
      final receipt = await ApiService.getReceipt(
        loanId: loan.id,
        type: loan.status == 'CLOSED' ? 'CLOSURE' : 'LOAN',
      );

      if (!mounted) return;

      setState(() {
        _viewingReceiptData = receipt.rawData;
      });
    } catch (e) {
      if (!mounted) return;

      AppNotification.error(context, 'Receipt not found: $e');
    }
  }

  void _viewDetails(Loan loan) {
    setState(() {
      _viewingLoanId = loan.id;
    });
  }

  Future<void> _openPayment(Loan loan) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) {
        return Dialog(
          insetPadding: const EdgeInsets.all(12),
          child: PaymentScreen(preselectedLoanId: loan.id),
        );
      },
    );

    if (result == true && mounted) {
      context.read<LoanProvider>().fetchLoans();
    }
  }

  Future<void> _openPartialRelease(Loan loan) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) {
        return Dialog(
          insetPadding: const EdgeInsets.all(12),
          child: PartialReleaseScreen(preselectedLoanId: loan.id),
        );
      },
    );

    if (result == true && mounted) {
      context.read<LoanProvider>().fetchLoans();
    }
  }

  void _closeLoan(Loan loan) {
    setState(() {
      _activeSubView = 'close_loan';
      _activeCloseLoanId = loan.id;
    });
  }

  // ============================================================
  // BUILD
  // ============================================================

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
    if (_activeSubView == 'existing_loan') {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: CreateExistingLoanScreen(
          onBack: () {
            setState(() => _activeSubView = null);
            context.read<LoanProvider>().fetchLoans();
          },
        ),
      );
    }
    if (_activeSubView == 'new_loan') {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: CreateNewLoanScreen(
          onBack: () {
            setState(() => _activeSubView = null);
            context.read<LoanProvider>().fetchLoans();
          },
        ),
      );
    }
    if (_activeSubView == 'additional_loan') {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: CreateAdditionalLoanScreen(
          onBack: () {
            setState(() => _activeSubView = null);
            context.read<LoanProvider>().fetchLoans();
          },
        ),
      );
    }
    if (_activeSubView == 'close_loan' && _activeCloseLoanId != null) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: CloseLoanScreen(
          loanId: _activeCloseLoanId!,
          onBack: () {
            setState(() {
              _activeSubView = null;
              _activeCloseLoanId = null;
            });
            context.read<LoanProvider>().fetchLoans();
          },
        ),
      );
    }
    if (_viewingLoanId != null) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: LoanDetailsScreen(
          loanId: _viewingLoanId!,
          onNavigate: widget.onNavigate,
          onBack: () {
            setState(() {
              _viewingLoanId = null;
            });
            context.read<LoanProvider>().fetchLoans();
          },
        ),
      );
    }

    final provider = context.watch<LoanProvider>();
    final loans = provider.loans;

    final width = MediaQuery.of(context).size.width;
    final isMobile = width < 600;
    final isTablet = width >= 600 && width < 1200;
    final isDesktop = width >= 1200;

    // Metrics calculations
    final int totalLoans = loans.length;
    final int activeCount = loans.where((l) => l.isActive).length;
    final double totalPrincipal = loans.fold<double>(0.0, (sum, l) => sum + l.principalAmount);
    final double totalOutstanding = loans.fold<double>(0.0, (sum, l) => sum + (l.isActive ? l.remainingBalance : 0.0));
    final double totalPledgedWeight = loans.fold<double>(0.0, (sum, l) => sum + l.remainingPledgedWeight);
    final int totalPledgedItems = loans.fold<int>(0, (sum, l) => sum + l.totalItemsCount);

    return Scaffold(
      backgroundColor: AppTheme.backgroundLight,
      body: SingleChildScrollView(
        padding: EdgeInsets.all(isMobile ? 12 : 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. TOP METRIC KPI CARDS
            _buildKpiSection(
              totalLoans: totalLoans,
              activeCount: activeCount,
              totalPrincipal: totalPrincipal,
              totalOutstanding: totalOutstanding,
              totalPledgedWeight: totalPledgedWeight,
              totalPledgedItems: totalPledgedItems,
              isMobile: isMobile,
              isTablet: isTablet,
            ),

            const SizedBox(height: 18),

            // 2. SEARCH & CONTROLS BAR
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
                            hintText: 'Search Loan No, Customer Name, Mobile, Manual No...',
                            hintStyle: const TextStyle(color: AppTheme.silverDark, fontSize: 13),
                            prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.goldDark, size: 20),
                            suffixIcon: _searchCtrl.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear_rounded, size: 18, color: AppTheme.silverDark),
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      _fetchWithFilters();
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
                            _fetchWithFilters(search: val.trim());
                            setState(() {});
                          },
                        ),
                      ),

                      if (!isMobile) const SizedBox(width: 12),

                      // QUICK ACTION BUTTONS (DESKTOP)
                      if (!isMobile) ...[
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
                            onPressed: _openNewLoanModal,
                            icon: const Icon(Icons.add_circle_outline_rounded, size: 18, color: AppTheme.darkNavy),
                            label: Text(
                              'New Loan',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.darkNavy,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: _openExistingLoanModal,
                          icon: const Icon(Icons.history_edu_outlined, size: 18),
                          label: const Text('Existing Loan'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: _openAdditionalLoanModal,
                          icon: const Icon(Icons.add_card_outlined, size: 18),
                          label: const Text('Additional Loan'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ],
                    ],
                  ),

                  // MOBILE QUICK ACTION BUTTONS
                  if (isMobile) ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: _openNewLoanModal,
                            icon: const Icon(Icons.add, size: 16),
                            label: const Text('New Loan'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.goldPrimary,
                              foregroundColor: AppTheme.darkNavy,
                              padding: const EdgeInsets.symmetric(vertical: 10),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _openExistingLoanModal,
                            icon: const Icon(Icons.history, size: 16),
                            label: const Text('Existing'),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _openAdditionalLoanModal,
                            icon: const Icon(Icons.add_card, size: 16),
                            label: const Text('Additional'),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],

                  const SizedBox(height: 12),

                  // FILTER CHIPS ROW
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          child: Row(
                            children: [
                              _buildFilterChip('ALL', 'All Loans (${loans.length})', isStatus: true),
                              const SizedBox(width: 8),
                              _buildFilterChip('ACTIVE', 'Active', isStatus: true),
                              const SizedBox(width: 8),
                              _buildFilterChip('PARTIALLY_PAID', 'Partially Paid', isStatus: true),
                              const SizedBox(width: 8),
                              _buildFilterChip('CLOSED', 'Closed', isStatus: true),
                            ],
                          ),
                        ),
                      ),
                      if (!isMobile)
                        Text(
                          'Showing ${loans.length} Pawn Loans',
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

            // 3. TABLE OR CARDS
            if (provider.isLoading)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(60),
                decoration: AppTheme.cardDecoration(),
                child: const Center(
                  child: CircularProgressIndicator(color: AppTheme.goldPrimary),
                ),
              )
            else if (loans.isEmpty)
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
                          Icons.monetization_on_outlined,
                          size: 48,
                          color: AppTheme.goldDark,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No Pawn Loans Found',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.darkNavy,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'No pawn loans match your selected filters or search query.',
                        style: TextStyle(color: AppTheme.silverDark, fontSize: 13),
                      ),
                      const SizedBox(height: 18),
                      ElevatedButton.icon(
                        onPressed: _openNewLoanModal,
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Create New Pawn Loan', style: TextStyle(fontWeight: FontWeight.bold)),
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
              _buildDesktopTable(loans)
            else
              _buildMobileCards(loans),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // KPI METRIC CARDS ROW
  // ============================================================

  Widget _buildKpiSection({
    required int totalLoans,
    required int activeCount,
    required double totalPrincipal,
    required double totalOutstanding,
    required double totalPledgedWeight,
    required int totalPledgedItems,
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
          title: 'TOTAL PAWN LOANS',
          value: totalLoans.toString(),
          subtitle: '$activeCount Active Contracts',
          icon: Icons.monetization_on_outlined,
          accentColor: const Color(0xFF4F46E5),
          bgColor: const Color(0xFFEEF2FF),
        ),
        _buildMetricCard(
          title: 'PRINCIPAL DISBURSED',
          value: AppConstants.formatCurrency(totalPrincipal),
          subtitle: 'Capital Loaned Out',
          icon: Icons.account_balance_wallet_outlined,
          accentColor: const Color(0xFF059669),
          bgColor: const Color(0xFFECFDF5),
        ),
        _buildMetricCard(
          title: 'OUTSTANDING DUES',
          value: AppConstants.formatCurrency(totalOutstanding),
          subtitle: 'Active Unpaid Dues',
          icon: Icons.warning_amber_rounded,
          accentColor: const Color(0xFFE11D48),
          bgColor: const Color(0xFFFFF1F2),
        ),
        _buildMetricCard(
          title: 'PLEDGED COLLATERAL',
          value: AppConstants.formatWeight(totalPledgedWeight),
          subtitle: '$totalPledgedItems Vault Items',
          icon: Icons.diamond_outlined,
          accentColor: AppTheme.secondaryTeal,
          bgColor: const Color(0xFFE4FAEF),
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: AppTheme.cardDecoration(hasShadow: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                    color: AppTheme.silverDark,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(icon, size: 15, color: accentColor),
              ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 17,
                fontWeight: FontWeight.w900,
                color: AppTheme.darkNavy,
              ),
            ),
          ),
          const SizedBox(height: 1),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10,
              color: AppTheme.silverDark,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // FILTER CHIP
  // ============================================================

  Widget _buildFilterChip(String value, String label, {required bool isStatus}) {
    final currentVal = isStatus ? _selectedStatusFilter : _selectedTypeFilter;
    final isSelected = currentVal == value;

    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) {
        setState(() {
          if (isStatus) {
            _selectedStatusFilter = value;
          } else {
            _selectedTypeFilter = value;
          }
        });
        _fetchWithFilters();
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

  Widget _buildDesktopTable(List<Loan> loans) {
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
                      dataRowMinHeight: 64,
                      dataRowMaxHeight: 72,
                      columnSpacing: 22,
                      horizontalMargin: 18,
                      columns: [
                        _buildTableHeader('Loan Code'),
                        _buildTableHeader('Customer Name'),
                        _buildTableHeader('Opened Date'),
                        _buildTableHeader('Principal Amount'),
                        _buildTableHeader('Pledged Collateral'),
                        _buildTableHeader('Outstanding Balance'),
                        _buildTableHeader('Status'),
                        _buildTableHeader('Actions'),
                      ],
                      rows: loans.map((loan) {
                        return DataRow(
                          cells: [
                            // LOAN CODE & SYMBOL
                            DataCell(
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _buildLoanTypeSymbol(loan.loanType, size: 28),
                                  const SizedBox(width: 8),
                                  Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        loan.loanNo,
                                        style: GoogleFonts.plusJakartaSans(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13,
                                          color: AppTheme.darkNavy,
                                        ),
                                      ),
                                      if ((loan.manualLoanNo ?? '').isNotEmpty)
                                        Text(
                                          'Manual: ${loan.manualLoanNo}',
                                          style: const TextStyle(fontSize: 10, color: AppTheme.silverDark),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),

                            // CUSTOMER DETAILS
                            DataCell(
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    loan.customerName ?? 'Customer',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: AppTheme.darkNavy,
                                    ),
                                  ),
                                  Text(
                                    '${loan.customerCode ?? ''} • ${loan.customerMobile ?? ''}',
                                    style: const TextStyle(fontSize: 10.5, color: AppTheme.silverDark),
                                  ),
                                ],
                              ),
                            ),

                            // OPENED DATE
                            DataCell(
                              Text(
                                loan.displayCreationDate,
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.darkNavy),
                              ),
                            ),

                            // PRINCIPAL AMOUNT
                            DataCell(
                              Text(
                                AppConstants.formatCurrency(loan.principalAmount),
                                style: GoogleFonts.plusJakartaSans(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                  color: AppTheme.darkNavy,
                                ),
                              ),
                            ),

                            // COLLATERAL
                            DataCell(
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEF3C7),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: AppTheme.goldPrimary.withValues(alpha: 0.4)),
                                ),
                                child: Text(
                                  '${loan.totalItemsCount} items (${AppConstants.formatWeight(loan.remainingPledgedWeight)})',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                    color: AppTheme.goldDark,
                                  ),
                                ),
                              ),
                            ),

                            // OUTSTANDING BALANCE
                            DataCell(
                              Text(
                                AppConstants.formatCurrency(loan.remainingBalance),
                                style: GoogleFonts.plusJakartaSans(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13.5,
                                  color: loan.remainingBalance > 0 ? const Color(0xFFE11D48) : const Color(0xFF059669),
                                ),
                              ),
                            ),

                            // STATUS BADGE
                            DataCell(
                              GoldBadge(status: loan.status),
                            ),

                            // ACTIONS
                            DataCell(
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ElevatedButton(
                                    onPressed: () => _viewDetails(loan),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppTheme.darkNavy,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      minimumSize: const Size(0, 32),
                                      textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                                    ),
                                    child: const Text('View'),
                                  ),
                                  if (loan.isActive) ...[
                                    const SizedBox(width: 5),
                                    ElevatedButton(
                                      onPressed: () => _openPayment(loan),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF059669),
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        minimumSize: const Size(0, 32),
                                        textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                                      ),
                                      child: const Text('Pay'),
                                    ),
                                    const SizedBox(width: 5),
                                    ElevatedButton(
                                      onPressed: () => _openPartialRelease(loan),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF2563EB),
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                        minimumSize: const Size(0, 32),
                                        textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                                      ),
                                      child: const Text('Release'),
                                    ),
                                  ],
                                  const SizedBox(width: 4),
                                  IconButton(
                                    tooltip: 'Print Receipt',
                                    icon: const Icon(Icons.print_outlined, size: 18, color: AppTheme.goldDark),
                                    onPressed: () => _printReceipt(loan),
                                  ),
                                ],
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

  Widget _buildMobileCards(List<Loan> loans) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: loans.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final loan = loans[index];

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: AppTheme.cardDecoration(hasShadow: true),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      _buildLoanTypeSymbol(loan.loanType, size: 26),
                      const SizedBox(width: 8),
                      Text(
                        loan.loanNo,
                        style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.bold,
                          fontSize: 14.5,
                          color: AppTheme.darkNavy,
                        ),
                      ),
                    ],
                  ),
                  GoldBadge(status: loan.status),
                ],
              ),
              const Divider(height: 18, color: AppTheme.silverBorder),
              Text(
                loan.customerName ?? 'Customer',
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: AppTheme.darkNavy,
                ),
              ),
              Text(
                '${loan.customerCode ?? ''} • ${loan.customerMobile ?? ''}',
                style: const TextStyle(fontSize: 11.5, color: AppTheme.silverDark),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Principal Loan', style: TextStyle(fontSize: 10.5, color: AppTheme.silverDark)),
                      Text(
                        AppConstants.formatCurrency(loan.principalAmount),
                        style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text('Outstanding Dues', style: TextStyle(fontSize: 10.5, color: AppTheme.silverDark)),
                      Text(
                        AppConstants.formatCurrency(loan.remainingBalance),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: loan.remainingBalance > 0 ? const Color(0xFFE11D48) : const Color(0xFF059669),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => _viewDetails(loan),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.darkNavy,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                      ),
                      child: const Text('View Details', style: TextStyle(fontSize: 11.5)),
                    ),
                  ),
                  if (loan.isActive) ...[
                    const SizedBox(width: 6),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => _openPayment(loan),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF059669),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                        ),
                        child: const Text('Pay', style: TextStyle(fontSize: 11.5)),
                      ),
                    ),
                  ],
                  const SizedBox(width: 6),
                  IconButton(
                    icon: const Icon(Icons.print_outlined, color: AppTheme.goldDark),
                    onPressed: () => _printReceipt(loan),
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

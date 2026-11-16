import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../config/constants.dart';
import '../../config/theme.dart';
import '../../models/customer.dart';
import '../../models/loan.dart';
import '../../models/payment.dart';
import '../../models/release.dart';
import '../../models/transaction.dart';
import '../../providers/loan_provider.dart';
import '../../providers/mobile_title_provider.dart';
import '../../services/api_service.dart';
import '../../widgets/a4_receipt_viewer.dart';
import '../../widgets/app_notification.dart';
import '../../widgets/common_page_header.dart';
import '../../widgets/gold_badge.dart';
import '../../widgets/swipe_back_detector.dart';
import '../payments/payment_screen.dart';
import '../releases/partial_release_screen.dart';
import 'close_loan_screen.dart';
import 'create_additional_loan_screen.dart';

class LoanDetailsScreen extends StatefulWidget {
  final int loanId;
  final Function(int tab, {Map<String, dynamic>? initialParams})? onNavigate;
  final VoidCallback? onBack;

  const LoanDetailsScreen({
    super.key,
    required this.loanId,
    this.onNavigate,
    this.onBack,
  });

  @override
  State<LoanDetailsScreen> createState() => _LoanDetailsScreenState();
}

class _LoanDetailsScreenState extends State<LoanDetailsScreen> {
  String? _activeActionView;
  Map<String, dynamic>? _activeReceiptData;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<MobileTitleProvider>().setTitle('Loan Details');
      }
      context.read<LoanProvider>().fetchLoanDetails(widget.loanId);
    });
  }

  void _handleBack() {
    if (widget.onBack != null) {
      widget.onBack!();
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  void _openPaymentModal() {
    setState(() {
      _activeActionView = 'payment';
    });
  }

  void _openPartialReleaseModal() {
    setState(() {
      _activeActionView = 'release';
    });
  }

  void _openCloseLoanModal() {
    setState(() {
      _activeActionView = 'close';
    });
  }

  void _openAdditionalLoanModal() {
    setState(() {
      _activeActionView = 'additional';
    });
  }

  void _printLoanReceipt() async {
    try {
      final provider = context.read<LoanProvider>();
      final loan = provider.selectedLoan;
      final customer = provider.loanCustomer;
      final collateral = provider.loanCollateral;

      final receipt = await ApiService.getReceipt(loanId: widget.loanId, type: 'LOAN');
      final Map<String, dynamic> receiptMap = Map<String, dynamic>.from(receipt.rawData);

      if (customer != null) {
        final Map<String, dynamic> existingCust = receiptMap['customer'] is Map ? Map<String, dynamic>.from(receiptMap['customer']) : {};
        receiptMap['customer'] = {
          ...existingCust,
          'id': customer.id,
          'customer_code': customer.customerCode.isNotEmpty ? customer.customerCode : (existingCust['customer_code'] ?? ''),
          'name': customer.name.isNotEmpty ? customer.name : (existingCust['name'] ?? ''),
          'mobile': customer.mobile.isNotEmpty ? customer.mobile : (existingCust['mobile'] ?? ''),
          'address': customer.address.isNotEmpty ? customer.address : (existingCust['address'] ?? ''),
          'photo_url': (customer.photoUrl != null && customer.photoUrl!.isNotEmpty) ? customer.photoUrl! : (existingCust['photo_url'] ?? ''),
        };
      }

      if (loan != null) {
        final Map<String, dynamic> existingLoan = receiptMap['loan'] is Map ? Map<String, dynamic>.from(receiptMap['loan']) : {};
        receiptMap['loan_no'] = loan.loanNo.isNotEmpty ? loan.loanNo : (receiptMap['loan_no'] ?? existingLoan['loan_no']);
        receiptMap['status'] = loan.status.isNotEmpty ? loan.status : (receiptMap['status'] ?? existingLoan['status']);
        receiptMap['loan'] = {
          ...existingLoan,
          'id': loan.id,
          'loan_no': loan.loanNo,
          'loan_type': loan.loanType,
          'opened_date': loan.displayCreationDate,
          'status': loan.status,
          'principal_amount': loan.principalAmount,
          'monthly_interest_rate': loan.monthlyInterestRate,
          'total_interest': loan.totalInterest,
          'total_due': loan.totalDue,
          'total_paid': loan.totalPaid,
          'remaining_balance': loan.remainingBalance,
        };
      }

      if (collateral.isNotEmpty) {
        final List existingCol = receiptMap['collateral'] is List ? receiptMap['collateral'] : [];
        if (existingCol.isEmpty) {
          receiptMap['collateral'] = collateral.map((g) => {
            'id': g.goldItemId,
            'item_name': g.itemName,
            'weight': g.pledgedWeight > 0 ? g.pledgedWeight : g.totalWeight,
            'purity': g.purity,
            'quantity': 1,
            'photo_url': g.photoUrl ?? '',
            'status': g.collateralStatus,
          }).toList();
        }
      }

      if (mounted) {
        setState(() {
          _activeReceiptData = receiptMap;
        });
      }
    } catch (e) {
      if (!mounted) return;
      AppNotification.error(context, 'Failed to load receipt: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LoanProvider>();
    final loan = provider.selectedLoan;
    final customer =    provider.loanCustomer;
    final collateral = provider.loanCollateral;
    final weights = provider.collateralWeights;
    final payments = provider.loanPayments;
    final releases = provider.loanReleases;
    final transactions = provider.loanTransactions;

    if (_activeReceiptData != null) {
      return A4ReceiptViewer(
        receiptData: _activeReceiptData!,
        onClose: () {
          setState(() {
            _activeReceiptData = null;
          });
        },
      );
    }

    if (_activeActionView == 'payment') {
      return PaymentScreen(
        preselectedLoanId: widget.loanId,
        initialLoan: loan,
        onNavigate: widget.onNavigate,
        onBack: () => setState(() => _activeActionView = null),
        onSuccess: () {
          provider.fetchLoanDetails(widget.loanId);
          setState(() => _activeActionView = null);
        },
      );
    }

    if (_activeActionView == 'release') {
      return PartialReleaseScreen(
        preselectedLoanId: widget.loanId,
        onNavigate: widget.onNavigate,
        onBack: () => setState(() => _activeActionView = null),
        onSuccess: () {
          provider.fetchLoanDetails(widget.loanId);
          setState(() => _activeActionView = null);
        },
      );
    }

    if (_activeActionView == 'close') {
      return CloseLoanScreen(
        loanId: widget.loanId,
        onNavigate: widget.onNavigate,
        onBack: () => setState(() => _activeActionView = null),
        onSuccess: () {
          provider.fetchLoanDetails(widget.loanId);
          setState(() => _activeActionView = null);
        },
      );
    }

    if (_activeActionView == 'additional' && loan != null) {
      return CreateAdditionalLoanScreen(
        preselectedCustomerId: loan.customerId,
        onNavigate: widget.onNavigate,
        onBack: () => setState(() => _activeActionView = null),
        onSuccess: () {
          provider.fetchLoanDetails(widget.loanId);
          setState(() => _activeActionView = null);
        },
      );
    }

    final width = MediaQuery.of(context).size.width;
    final isDesktop = width >= AppConstants.desktopBreakpoint;
    final isTablet = width >= AppConstants.mobileBreakpoint && !isDesktop;
    final isMobile = width < AppConstants.mobileBreakpoint;

    if (loan == null || (provider.isLoadingDetails && provider.selectedLoan == null)) {
      if (provider.errorMessage != null && !provider.isLoadingDetails) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 48, color: AppTheme.statusDanger),
                const SizedBox(height: 12),
                Text(
                  provider.errorMessage!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppTheme.darkNavy, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => provider.fetchLoanDetails(widget.loanId),
                  icon: const Icon(Icons.refresh, size: 18),
                  label: const Text('Retry'),
                ),
              ],
            ),
          ),
        );
      }

      return const Center(child: CircularProgressIndicator(color: AppTheme.goldPrimary));
    }

    final double totalPledgedWeight = double.tryParse(weights['total_pledged_weight']?.toString() ?? '0') ?? 0.0;
    final double remainingPledgedWeight = double.tryParse(weights['remaining_pledged_weight']?.toString() ?? '0') ?? 0.0;
    final double progress = loan.totalDue > 0 ? (loan.totalPaid / loan.totalDue).clamp(0.0, 1.0) : 0.0;

    if (isMobile && _activeActionView == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.read<MobileTitleProvider>().setTitle('Loan Details');
        }
      });
    }

    return SwipeBackDetector(
      enabled: isMobile,
      onSwipeBack: _handleBack,
      child: Container(
        color: AppTheme.backgroundLight,
        width: double.infinity,
        height: double.infinity,
        child: Column(
          children: [
            if (!isMobile)
              CommonPageHeader(
                title: 'Pawn Loan Details: ${loan.loanNo}',
                icon: Icons.shield,
                onBack: _handleBack,
                actions: [
                  IconButton(
                    tooltip: 'Print A4 Loan Receipt',
                    icon: const Icon(Icons.print, color: AppTheme.goldPrimary),
                    onPressed: _printLoanReceipt,
                  ),
                  IconButton(
                    icon: const Icon(Icons.refresh, color: Colors.white70),
                    onPressed: () => provider.fetchLoanDetails(widget.loanId),
                  ),
                ],
              ),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(isMobile ? 10 : 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
            // Top Action Bar
            _buildTopActionBar(loan, isMobile),
            const SizedBox(height: 18),

            // 3-PANEL RESPONSIVE CARDS (Customer | Financial | Collateral)
            if (isDesktop) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: _buildCustomerCard(customer)),
                  const SizedBox(width: 16),
                  Expanded(flex: 4, child: _buildFinancialSummaryCard(loan, progress)),
                  const SizedBox(width: 16),
                  Expanded(flex: 3, child: _buildCollateralSummaryCard(collateral, totalPledgedWeight, remainingPledgedWeight)),
                ],
              ),
            ] else if (isTablet) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: _buildCustomerCard(customer)),
                  const SizedBox(width: 16),
                  Expanded(child: _buildFinancialSummaryCard(loan, progress)),
                ],
              ),
              const SizedBox(height: 16),
              _buildCollateralSummaryCard(collateral, totalPledgedWeight, remainingPledgedWeight),
            ] else ...[
              _buildCustomerCard(customer),
              const SizedBox(height: 14),
              _buildFinancialSummaryCard(loan, progress),
              const SizedBox(height: 14),
              _buildCollateralSummaryCard(collateral, totalPledgedWeight, remainingPledgedWeight),
            ],
            const SizedBox(height: 24),

            // COLLATERAL DETAILED GRID
            _buildCollateralTableSection(collateral),
            const SizedBox(height: 24),

            // PAYMENT & RELEASE & TRANSACTION LEDGER TABS
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.silverBorder, width: 0.8),
              ),
              child: DefaultTabController(
                length: 3,
                child: Column(
                  children: [
                    TabBar(
                      labelColor: AppTheme.darkNavy,
                      indicatorColor: AppTheme.goldPrimary,
                      indicatorWeight: 3,
                      labelStyle: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold, fontSize: 13),
                      tabs: [
                        Tab(text: 'Payment History (${payments.length})'),
                        Tab(text: 'Release Records (${releases.length})'),
                        Tab(text: 'Loan Transaction Ledger (${transactions.length})'),
                      ],
                    ),
                    const Divider(height: 1, color: AppTheme.silverBorder),
                    SizedBox(
                      height: 380,
                      child: TabBarView(
                        children: [
                          _buildPaymentHistoryTable(payments),
                          _buildReleaseHistoryTable(releases),
                          _buildLedgerTable(transactions),
                        ],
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
  ],
),
),
);
}

  // Panel 1: Customer Card
  Widget _buildTopActionBar(Loan loan, bool isMobile) {
    if (isMobile) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppTheme.silverBorder, width: 0.8),
        ),
        child: Column(
          children: [
            if (loan.isActive) ...[
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _openPaymentModal,
                      icon: const Icon(Icons.payments, size: 16),
                      label: const Text('Make Payment', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.goldPrimary,
                        foregroundColor: AppTheme.darkNavy,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        elevation: 1,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _openPartialReleaseModal,
                      icon: const Icon(Icons.lock_open, size: 16),
                      label: const Text('Partial Release', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.darkNavy,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        elevation: 1,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _openCloseLoanModal,
                  icon: const Icon(Icons.lock_clock, size: 16),
                  label: const Text('Close / Settle Loan', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF065F46),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    elevation: 1,
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _openAdditionalLoanModal,
                    icon: const Icon(Icons.add_card, size: 16),
                    label: const Text('Additional Loan', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _printLoanReceipt,
                    icon: const Icon(Icons.receipt_long, size: 16),
                    label: const Text('Print Receipt', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold)),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.silverBorder, width: 0.8),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (loan.isActive) ...[
            ElevatedButton.icon(
              onPressed: _openPaymentModal,
              icon: const Icon(Icons.payments, size: 16),
              label: const Text('Make Payment'),
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.goldPrimary, foregroundColor: AppTheme.darkNavy),
            ),
            ElevatedButton.icon(
              onPressed: _openPartialReleaseModal,
              icon: const Icon(Icons.lock_open, size: 16),
              label: const Text('Partial Release'),
              style: ElevatedButton.styleFrom(backgroundColor: AppTheme.darkNavy, foregroundColor: Colors.white),
            ),
            ElevatedButton.icon(
              onPressed: _openCloseLoanModal,
              icon: const Icon(Icons.lock_clock, size: 16),
              label: const Text('Close / Settle Loan'),
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF065F46), foregroundColor: Colors.white),
            ),
          ],
          OutlinedButton.icon(
            onPressed: _openAdditionalLoanModal,
            icon: const Icon(Icons.add_card, size: 16),
            label: const Text('Additional Loan'),
          ),
          OutlinedButton.icon(
            onPressed: _printLoanReceipt,
            icon: const Icon(Icons.receipt_long, size: 16),
            label: const Text('Print Receipt'),
          ),
        ],
      ),
    );
  }

  Widget _buildCustomerCard(Customer? customer) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.silverBorder, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.person, color: AppTheme.goldDark, size: 18),
              const SizedBox(width: 6),
              Text('BORROWER DETAILS', style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800, fontSize: 12, color: AppTheme.darkNavy)),
            ],
          ),
          const Divider(height: 16),
          if (customer != null) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildCustomerPhoto(customer.photoUrl),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(customer.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      Text('ID: ${customer.customerCode}', style: const TextStyle(fontSize: 12, color: AppTheme.silverDark)),
                      const SizedBox(height: 4),
                      Text('Phone: ${customer.mobile}', style: const TextStyle(fontSize: 12)),
                      Text('Address: ${customer.address}', style: const TextStyle(fontSize: 12, color: AppTheme.silverDark)),
                      if (customer.aadhaarNumber != null && customer.aadhaarNumber!.isNotEmpty)
                        Text('Aadhaar: ${customer.aadhaarNumber}', style: const TextStyle(fontSize: 11)),
                    ],
                  ),
                ),
              ],
            ),
          ] else ...[
            const Text('No borrower details available', style: TextStyle(color: AppTheme.silverDark, fontSize: 12)),
          ],
        ],
      ),
    );
  }

  Widget _buildCustomerPhoto(String? photoUrl) {
    final fullUrl = ApiService.resolvePhotoUrl(photoUrl);

    if (fullUrl != null && fullUrl.isNotEmpty) {
      return Container(
        width: 56,
        height: 56,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppTheme.goldPrimary, width: 1.5),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.network(
            fullUrl,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => _defaultCustomerAvatar(),
          ),
        ),
      );
    }

    return _defaultCustomerAvatar();
  }

  Widget _defaultCustomerAvatar() {
    return Container(
      width: 56,
      height: 56,
      decoration: BoxDecoration(
        color: AppTheme.goldLight,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.goldPrimary, width: 1.5),
      ),
      child: const Icon(Icons.person, color: AppTheme.goldDark, size: 30),
    );
  }

  // Panel 2: Financial Card
  Widget _buildFinancialSummaryCard(Loan loan, double progress) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.goldPrimary, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  const Icon(Icons.account_balance_wallet, color: AppTheme.goldDark, size: 18),
                  const SizedBox(width: 6),
                  Text('FINANCIAL SUMMARY', style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800, fontSize: 12, color: AppTheme.darkNavy)),
                ],
              ),
              GoldBadge(status: loan.status),
            ],
          ),
          const Divider(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Loan Created Date:', style: TextStyle(fontSize: 12, color: AppTheme.silverDark)),
              Text(loan.displayCreationDate, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.darkNavy)),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Principal Loan Amount:', style: TextStyle(fontSize: 12, color: AppTheme.silverDark)),
              Text(AppConstants.formatCurrency(loan.principalAmount), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Interest (${loan.monthlyInterestRate}% / mo):', style: const TextStyle(fontSize: 12, color: AppTheme.silverDark)),
              Text(AppConstants.formatCurrency(loan.totalInterest + loan.manualFinalInterest), style: const TextStyle(fontSize: 13)),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Total Amount Due:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              Text(AppConstants.formatCurrency(loan.totalDue), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Total Paid:', style: TextStyle(fontSize: 12, color: Color(0xFF065F46), fontWeight: FontWeight.bold)),
              Text(AppConstants.formatCurrency(loan.totalPaid), style: const TextStyle(fontSize: 13, color: Color(0xFF065F46), fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: progress,
            backgroundColor: AppTheme.silverLight,
            color: progress >= 1.0 ? const Color(0xFF065F46) : AppTheme.goldDark,
            minHeight: 6,
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('REMAINING BALANCE:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppTheme.darkNavy)),
              Text(
                AppConstants.formatCurrency(loan.remainingBalance),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppTheme.goldDark),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // Panel 3: Collateral Summary Card
  Widget _buildCollateralSummaryCard(List<LoanCollateralItem> collateral, double totalWeight, double remWeight) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.silverBorder, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.diamond, color: AppTheme.goldDark, size: 18),
              const SizedBox(width: 6),
              Text('COLLATERAL STATUS', style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800, fontSize: 12, color: AppTheme.darkNavy)),
            ],
          ),
          const Divider(height: 16),
          Text('Total Items: ${collateral.length}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
          const SizedBox(height: 4),
          Text('Original Pledged Weight: ${AppConstants.formatWeight(totalWeight)}', style: const TextStyle(fontSize: 12)),
          const SizedBox(height: 4),
          Text('Remaining Pledged Weight: ${AppConstants.formatWeight(remWeight)}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppTheme.goldDark)),
        ],
      ),
    );
  }

  // Collateral Details Table
  Widget _buildCollateralTableSection(List<LoanCollateralItem> collateral) {
    final isMobile = MediaQuery.of(context).size.width < AppConstants.mobileBreakpoint;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isMobile ? 12 : 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.silverBorder, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'PLEDGED GOLD COLLATERAL ITEMS',
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w800,
                  fontSize: isMobile ? 12 : 13,
                  color: AppTheme.darkNavy,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppTheme.goldPrimary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${collateral.length} ${collateral.length == 1 ? 'Item' : 'Items'}',
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                    color: AppTheme.goldDark,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 16),
          if (collateral.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'No collateral items attached to this loan',
                style: TextStyle(color: AppTheme.silverDark, fontSize: 12),
              ),
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                return Table(
                  columnWidths: isMobile
                      ? const {
                          0: FixedColumnWidth(44), // Photo
                          1: FlexColumnWidth(2.8), // Item Name (gets more width)
                          2: FlexColumnWidth(1.2), // Purity
                          3: FlexColumnWidth(1.8), // Pledged Weight
                          4: FlexColumnWidth(1.5), // Status
                        }
                      : const {
                          0: FixedColumnWidth(60), // Photo
                          1: FlexColumnWidth(3.5), // Item Name (gets largest share)
                          2: FlexColumnWidth(1.4), // Purity
                          3: FlexColumnWidth(2.0), // Pledged Weight
                          4: FlexColumnWidth(1.8), // Status
                        },
                  border: TableBorder.all(color: AppTheme.silverBorder, width: 0.5),
                  defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                  children: [
                    TableRow(
                      decoration: const BoxDecoration(color: AppTheme.silverLight),
                      children: [
                        _buildTableHeaderCell('Photo', isMobile, alignment: Alignment.center),
                        _buildTableHeaderCell('Item Name', isMobile),
                        _buildTableHeaderCell('Purity', isMobile),
                        _buildTableHeaderCell('Pledged Weight', isMobile),
                        _buildTableHeaderCell('Status', isMobile),
                      ],
                    ),
                    ...collateral.map((c) => TableRow(
                      children: [
                        Padding(
                          padding: EdgeInsets.symmetric(vertical: isMobile ? 4 : 6, horizontal: 2),
                          child: Center(child: _buildItemThumbnail(c.photoUrl, isMobile: isMobile)),
                        ),
                        Padding(
                          padding: EdgeInsets.all(isMobile ? 6 : 10),
                          child: Text(
                            c.itemName,
                            style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.bold,
                              fontSize: isMobile ? 11 : 13,
                              color: AppTheme.darkNavy,
                            ),
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.all(isMobile ? 6 : 10),
                          child: Text(
                            c.purity,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: isMobile ? 11 : 12,
                              color: AppTheme.darkNavy,
                            ),
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.all(isMobile ? 6 : 10),
                          child: Text(
                            AppConstants.formatWeight(c.pledgedWeight),
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: isMobile ? 11 : 12,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.darkNavy,
                            ),
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.all(isMobile ? 6 : 10),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: GoldBadge(status: c.collateralStatus, fontSize: isMobile ? 8.5 : 10),
                          ),
                        ),
                      ],
                    )),
                  ],
                );
              },
            ),
        ],
      ),
    );
  }

  Widget _buildTableHeaderCell(String title, bool isMobile, {Alignment alignment = Alignment.centerLeft}) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 6 : 10,
        vertical: isMobile ? 8 : 10,
      ),
      child: Align(
        alignment: alignment,
        child: Text(
          title,
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.bold,
            fontSize: isMobile ? 11 : 12,
            color: AppTheme.darkNavy,
          ),
        ),
      ),
    );
  }

  Widget _buildItemThumbnail(String? photoUrl, {bool isMobile = false}) {
    final fullUrl = ApiService.resolvePhotoUrl(photoUrl);
    final double size = isMobile ? 36.0 : 44.0;

    if (fullUrl != null && fullUrl.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: Image.network(
          fullUrl,
          width: size,
          height: size,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => _defaultGoldIcon(size: size),
        ),
      );
    }
    return _defaultGoldIcon(size: size);
  }

  Widget _defaultGoldIcon({double size = 44.0}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppTheme.goldLight,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppTheme.goldPrimary.withValues(alpha: 0.5), width: 1),
      ),
      child: Icon(
        Icons.diamond,
        color: AppTheme.goldDark,
        size: size * 0.5,
      ),
    );
  }

  Widget _buildPaymentHistoryTable(List<Payment> payments) {
    if (payments.isEmpty) {
      return const Center(child: Text('No payments recorded for this loan', style: TextStyle(color: AppTheme.silverDark)));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: payments.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final p = payments[index];
        return Material(
          color: Colors.transparent,
          child: ListTile(
            dense: true,
            leading: const CircleAvatar(backgroundColor: Color(0xFFECFDF5), child: Icon(Icons.check, size: 16, color: Color(0xFF065F46))),
            title: Text('${p.receiptNo} • ${AppConstants.formatCurrency(p.amount)}', style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('${AppConstants.formatDate(p.paymentDate)} ${AppConstants.formatTime(p.paymentTime)} • Mode: ${p.paymentMode}'),
            trailing: Text('Remaining: ${AppConstants.formatCurrency(p.remainingBalance)}', style: const TextStyle(fontSize: 11, color: AppTheme.silverDark)),
          ),
        );
      },
    );
  }

  Widget _buildReleaseHistoryTable(List<PartialRelease> releases) {
    if (releases.isEmpty) {
      return const Center(child: Text('No releases recorded for this loan', style: TextStyle(color: AppTheme.silverDark)));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: releases.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final r = releases[index];
        return Material(
          color: Colors.transparent,
          child: ListTile(
            dense: true,
            leading: const CircleAvatar(backgroundColor: AppTheme.silverLight, child: Icon(Icons.lock_open, size: 16, color: AppTheme.goldDark)),
            title: Text('${r.releaseNo} • Released: ${AppConstants.formatWeight(r.totalWeightReleased)}', style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('${AppConstants.formatDate(r.releaseDate)} ${AppConstants.formatTime(r.releaseTime)} ${r.remarks != null ? "• ${r.remarks}" : ""}'),
          ),
        );
      },
    );
  }

  Widget _buildLedgerTable(List<LoanTransaction> transactions) {
    if (transactions.isEmpty) {
      return const Center(child: Text('No transactions recorded', style: TextStyle(color: AppTheme.silverDark)));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: transactions.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, index) {
        final tx = transactions[index];
        return Material(
          color: Colors.transparent,
          child: ListTile(
            dense: true,
            onTap: () => _showTransactionDetailsDialog(context, tx),
            leading: const CircleAvatar(backgroundColor: AppTheme.silverLight, child: Icon(Icons.swap_horiz, size: 16, color: AppTheme.darkNavy)),
            title: Text(tx.humanReadableType, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('${tx.transactionCode} • ${AppConstants.formatDate(tx.date)} ${AppConstants.formatTime(tx.time)}'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  tx.amount > 0 ? AppConstants.formatCurrency(tx.amount) : (tx.weight > 0 ? AppConstants.formatWeight(tx.weight) : '-'),
                  style: const TextStyle(fontWeight: FontWeight.bold, color: AppTheme.darkNavy),
                ),
                const SizedBox(width: 6),
                const Icon(Icons.chevron_right, size: 18, color: AppTheme.silverDark),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showTransactionDetailsDialog(BuildContext context, LoanTransaction tx) {
    showDialog(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.receipt_long_outlined, color: AppTheme.goldDark),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tx.humanReadableType,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppTheme.darkNavy),
                    ),
                    Text(
                      tx.transactionCode,
                      style: const TextStyle(fontSize: 11, color: AppTheme.silverDark),
                    ),
                  ],
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Divider(),
                _txDetailRow('Transaction Code', tx.transactionCode),
                _txDetailRow('Transaction Type', tx.humanReadableType),
                _txDetailRow('Date & Time', '${AppConstants.formatDate(tx.date)} at ${AppConstants.formatTime(tx.time)}'),
                if (tx.amount > 0)
                  _txDetailRow('Amount', AppConstants.formatCurrency(tx.amount), isHighlight: true),
                if (tx.weight > 0)
                  _txDetailRow('Collateral Weight Impact', AppConstants.formatWeight(tx.weight)),
                if (tx.referenceId != null && tx.referenceId!.isNotEmpty)
                  _txDetailRow('Reference / Loan No', tx.referenceId!),
                if (tx.createdBy != null && tx.createdBy!.isNotEmpty)
                  _txDetailRow('Recorded By', tx.createdBy!),
                if (tx.remarks != null && tx.remarks!.isNotEmpty)
                  _txDetailRow('Remarks / Notes', _sanitizeRemark(tx.remarks!)),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: const Text('CLOSE', style: TextStyle(fontWeight: FontWeight.bold)),
            ),
          ],
        );
      },
    );
  }

  String _sanitizeRemark(String? remark) {
    if (remark == null || remark.trim().isEmpty) return '-';
    return remark
        .replaceAll('₹', 'Rs ')
        .replaceAll('Rs. ', 'Rs ')
        .replaceAll('Rs.', 'Rs ')
        .replaceAll('\uFFFD', 'Rs ');
  }

  Widget _txDetailRow(String label, String value, {bool isHighlight = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: AppTheme.silverDark, fontWeight: FontWeight.w600)),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: isHighlight ? FontWeight.w800 : FontWeight.w700,
                color: isHighlight ? AppTheme.goldDark : AppTheme.darkNavy,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

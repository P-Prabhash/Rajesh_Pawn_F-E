// lib/screens/payments/payment_history_screen.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../config/constants.dart';
import '../../config/theme.dart';
import '../../models/payment.dart';
import '../../providers/payment_provider.dart';
import '../../services/api_service.dart';
import '../../widgets/a4_receipt_viewer.dart';
import '../../widgets/app_notification.dart';
import '../../widgets/gold_badge.dart';
import 'payment_screen.dart';

class PaymentHistoryScreen extends StatefulWidget {
  final Function(int tab, {Map<String, dynamic>? initialParams})? onNavigate;
  final Map<String, dynamic>? initialParams;

  const PaymentHistoryScreen({
    super.key,
    this.onNavigate,
    this.initialParams,
  });

  @override
  State<PaymentHistoryScreen> createState() => _PaymentHistoryScreenState();
}

class _PaymentHistoryScreenState extends State<PaymentHistoryScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  bool _showPaymentForm = false;
  String _selectedModeFilter = 'ALL';
  Map<String, dynamic>? _viewingReceiptData;

  @override
  void initState() {
    super.initState();

    if (widget.initialParams?['action'] == 'new_payment') {
      _showPaymentForm = true;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<PaymentProvider>().fetchPayments();
      }
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openNewPaymentModal() {
    setState(() {
      _showPaymentForm = true;
    });
  }

  Future<void> _printReceipt(Payment payment) async {
    try {
      final receipt = await ApiService.getReceipt(
        loanId: payment.loanId,
        receiptNo: payment.receiptNo,
        type: 'PAYMENT',
      );

      if (!mounted) return;

      setState(() {
        _viewingReceiptData = receipt.rawData;
      });
    } catch (e) {
      if (!mounted) return;
      AppNotification.error(context, 'Unable to load receipt: $e');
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

    if (_showPaymentForm) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: PaymentScreen(
          preselectedLoanId: widget.initialParams?['loan_id'],
          onBack: () {
            setState(() => _showPaymentForm = false);
            context.read<PaymentProvider>().fetchPayments();
          },
        ),
      );
    }

    final provider = context.watch<PaymentProvider>();
    final rawPayments = provider.payments;

    // Filter by mode
    final payments = rawPayments.where((p) {
      if (_selectedModeFilter != 'ALL') {
        return p.paymentMode.toUpperCase() == _selectedModeFilter;
      }
      return true;
    }).toList();

    final width = MediaQuery.of(context).size.width;
    final isMobile = width < 600;
    final isTablet = width >= 600 && width < 1100;
    final isDesktop = width >= 1100;

    // Metrics calculations
    final int totalCount = rawPayments.length;
    final double totalAmount = rawPayments.fold<double>(0.0, (sum, p) => sum + p.amountPaid);
    final double totalPrincipal = rawPayments.fold<double>(0.0, (sum, p) => sum + p.principalPaid);
    final double totalInterest = rawPayments.fold<double>(0.0, (sum, p) => sum + p.interestPaid);

    return Scaffold(
      backgroundColor: AppTheme.backgroundLight,
      body: SingleChildScrollView(
        padding: EdgeInsets.all(isMobile ? 12 : 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. TOP METRICS KPI CARDS
            _buildKpiSection(
              totalCount: totalCount,
              totalAmount: totalAmount,
              totalPrincipal: totalPrincipal,
              totalInterest: totalInterest,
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
                            hintText: 'Search Receipt No, Loan No, Customer Name...',
                            hintStyle: const TextStyle(color: AppTheme.silverDark, fontSize: 13),
                            prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.goldDark, size: 20),
                            suffixIcon: _searchCtrl.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear_rounded, size: 18, color: AppTheme.silverDark),
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      provider.fetchPayments(search: '');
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
                            provider.fetchPayments(search: val.trim());
                            setState(() {});
                          },
                        ),
                      ),

                      const SizedBox(width: 12),

                      // RECORD PAYMENT BUTTON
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
                          onPressed: _openNewPaymentModal,
                          icon: const Icon(Icons.payments_rounded, size: 19, color: AppTheme.darkNavy),
                          label: Text(
                            isMobile ? 'Pay' : 'Record Payment',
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
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          child: Row(
                            children: [
                              _buildFilterChip('ALL', 'All Modes (${rawPayments.length})'),
                              const SizedBox(width: 8),
                              _buildFilterChip('CASH', 'Cash'),
                              const SizedBox(width: 8),
                              _buildFilterChip('UPI', 'UPI / Online'),
                              const SizedBox(width: 8),
                              _buildFilterChip('BANK_TRANSFER', 'Bank Transfer'),
                            ],
                          ),
                        ),
                      ),
                      if (!isMobile)
                        Text(
                          'Showing ${payments.length} Payments',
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

            // 3. PAYMENT DATA TABLE / CARDS
            if (provider.isLoading)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(60),
                decoration: AppTheme.cardDecoration(),
                child: const Center(
                  child: CircularProgressIndicator(color: AppTheme.goldPrimary),
                ),
              )
            else if (payments.isEmpty)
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
                          Icons.payments_outlined,
                          size: 48,
                          color: AppTheme.goldDark,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No Payment Records Found',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.darkNavy,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'No loan payment records match your filter criteria or search query.',
                        style: TextStyle(color: AppTheme.silverDark, fontSize: 13),
                      ),
                      const SizedBox(height: 18),
                      ElevatedButton.icon(
                        onPressed: _openNewPaymentModal,
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Record New Payment', style: TextStyle(fontWeight: FontWeight.bold)),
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
              _buildDesktopTable(payments)
            else
              _buildMobileCardsList(payments),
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
    required double totalAmount,
    required double totalPrincipal,
    required double totalInterest,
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
          title: 'TOTAL PAYMENTS',
          value: totalCount.toString(),
          subtitle: 'Recorded Receipts',
          icon: Icons.receipt_long_rounded,
          accentColor: const Color(0xFF2563EB),
          bgColor: const Color(0xFFEFF6FF),
        ),
        _buildMetricCard(
          title: 'TOTAL COLLECTED',
          value: AppConstants.formatCurrency(totalAmount),
          subtitle: 'Received Collections',
          icon: Icons.payments_rounded,
          accentColor: const Color(0xFF059669),
          bgColor: const Color(0xFFECFDF5),
        ),
        _buildMetricCard(
          title: 'PRINCIPAL RECOVERY',
          value: AppConstants.formatCurrency(totalPrincipal),
          subtitle: 'Principal Recovered',
          icon: Icons.account_balance_wallet_outlined,
          accentColor: const Color(0xFF4F46E5),
          bgColor: const Color(0xFFEEF2FF),
        ),
        _buildMetricCard(
          title: 'INTEREST REVENUE',
          value: AppConstants.formatCurrency(totalInterest),
          subtitle: 'Interest Earned',
          icon: Icons.trending_up_rounded,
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

  Widget _buildFilterChip(String value, String label) {
    final isSelected = _selectedModeFilter == value;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) {
        setState(() {
          _selectedModeFilter = value;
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

  Widget _buildDesktopTable(List<Payment> payments) {
    return Container(
      width: double.infinity,
      decoration: AppTheme.cardDecoration(hasShadow: true),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SizedBox(
              width: constraints.maxWidth,
              child: DataTable(
                headingRowColor: WidgetStateProperty.all(AppTheme.sidebarBackground),
                dataRowMinHeight: 56,
                dataRowMaxHeight: 64,
                columnSpacing: 12,
                horizontalMargin: 12,
                columns: [
                  _buildTableHeader('Receipt No'),
                  _buildTableHeader('Loan No'),
                  _buildTableHeader('Customer Name'),
                  _buildTableHeader('Amount Paid'),
                  _buildTableHeader('Principal / Interest'),
                  _buildTableHeader('Payment Mode'),
                  _buildTableHeader('Date & Time'),
                  _buildTableHeader('Actions'),
                ],
                rows: payments.map((p) {
                  return DataRow(
                    cells: [
                      // RECEIPT NO
                      DataCell(
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppTheme.silverLight,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppTheme.silverBorder),
                          ),
                          child: Text(
                            p.receiptNo,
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
                                p.displayLoanNo,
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
                                    p.customerName ?? 'Customer',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: AppTheme.darkNavy,
                                    ),
                                  ),
                                  if ((p.customerCode ?? '').isNotEmpty)
                                    Text(
                                      p.customerCode!,
                                      style: const TextStyle(fontSize: 10.5, color: AppTheme.silverDark),
                                    ),
                                ],
                              ),
                            ),

                            // AMOUNT PAID
                            DataCell(
                              Text(
                                AppConstants.formatCurrency(p.amountPaid),
                                style: GoogleFonts.plusJakartaSans(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13.5,
                                  color: const Color(0xFF059669),
                                ),
                              ),
                            ),

                            // PRINCIPAL / INTEREST BREAKDOWN
                            DataCell(
                              Text(
                                '${AppConstants.formatCurrency(p.principalPaid)} / ${AppConstants.formatCurrency(p.interestPaid)}',
                                style: const TextStyle(fontSize: 11.5, color: AppTheme.silverDark),
                              ),
                            ),

                            // PAYMENT MODE
                            DataCell(
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEFF6FF),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: const Color(0xFF93C5FD)),
                                ),
                                child: Text(
                                  p.paymentMode.toUpperCase(),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                    color: Color(0xFF1D4ED8),
                                  ),
                                ),
                              ),
                            ),

                            // DATE & TIME
                            DataCell(
                              Text(
                                p.displayPaymentDate,
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppTheme.darkNavy),
                              ),
                            ),

                            // ACTIONS
                            DataCell(
                              IconButton(
                                tooltip: 'Print Payment Receipt',
                                icon: const Icon(Icons.print_outlined, size: 18, color: AppTheme.goldDark),
                                onPressed: () => _printReceipt(p),
                              ),
                            ),
                          ],
                        );
                      }).toList(),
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

  Widget _buildMobileCardsList(List<Payment> payments) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: payments.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final p = payments[index];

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
                      p.receiptNo,
                      style: GoogleFonts.plusJakartaSans(
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                        color: AppTheme.darkNavy,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFF93C5FD)),
                    ),
                    child: Text(
                      p.paymentMode.toUpperCase(),
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1D4ED8),
                      ),
                    ),
                  ),
                ],
              ),
              const Divider(height: 18, color: AppTheme.silverBorder),
              Text(
                p.customerName ?? 'Customer',
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                  color: AppTheme.darkNavy,
                ),
              ),
              Text(
                'Loan: ${p.displayLoanNo} • ${p.displayPaymentDate}',
                style: const TextStyle(fontSize: 11.5, color: AppTheme.silverDark),
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Amount Paid', style: TextStyle(fontSize: 10.5, color: AppTheme.silverDark)),
                      Text(
                        AppConstants.formatCurrency(p.amountPaid),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: const Color(0xFF059669),
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.print_outlined, color: AppTheme.goldDark),
                    onPressed: () => _printReceipt(p),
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

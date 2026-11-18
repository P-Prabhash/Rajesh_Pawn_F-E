import 'dart:math';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../config/constants.dart';
import '../../config/theme.dart';
import '../../providers/loan_provider.dart';
import '../../providers/mobile_title_provider.dart';
import '../../widgets/a4_receipt_viewer.dart';
import '../../widgets/app_notification.dart';
import '../../widgets/success_dialog.dart';
import '../../widgets/swipe_back_detector.dart';

class CloseLoanScreen extends StatefulWidget {
  final int loanId;
  final VoidCallback? onBack;
  final VoidCallback? onSuccess;
  final Function(int targetTab, {Map<String, dynamic>? initialParams})? onNavigate;

  const CloseLoanScreen({
    super.key,
    required this.loanId,
    this.onBack,
    this.onSuccess,
    this.onNavigate,
  });

  @override
  State<CloseLoanScreen> createState() => _CloseLoanScreenState();
}

class _CloseLoanScreenState extends State<CloseLoanScreen> {
  final _formKey = GlobalKey<FormState>();
  Map<String, dynamic>? _activeReceiptData;
  final _manualFinalInterestCtrl = TextEditingController(text: '0.00');
  final _paymentAmountCtrl = TextEditingController();
  final _remarksCtrl = TextEditingController();
  String _paymentMode = 'CASH';

  double _currentOutstanding = 0.0;
  double _finalSettlementAmount = 0.0;
  double _remainingAfterPayment = 0.0;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<MobileTitleProvider>().setTitle('Close Loan');
      }
      _loadLoanDetails();
    });
  }

  @override
  void dispose() {
    _manualFinalInterestCtrl.dispose();
    _paymentAmountCtrl.dispose();
    _remarksCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadLoanDetails() async {
    final provider = context.read<LoanProvider>();
    await provider.fetchLoanDetails(widget.loanId);
    final loan = provider.selectedLoan;
    if (loan != null && mounted) {
      setState(() {
        _currentOutstanding = loan.remainingBalance;
        _recalculate();
        if (_paymentAmountCtrl.text.isEmpty) {
          _paymentAmountCtrl.text = _finalSettlementAmount.toStringAsFixed(2);
          _recalculate();
        }
      });
    }
  }

  void _recalculate() {
    final manualInt = double.tryParse(_manualFinalInterestCtrl.text.trim()) ?? 0.0;
    _finalSettlementAmount = max(0.0, _currentOutstanding + manualInt);

    final pay = double.tryParse(_paymentAmountCtrl.text.trim()) ?? 0.0;
    _remainingAfterPayment = max(0.0, _finalSettlementAmount - pay);
  }

  void _setFullPayment() {
    setState(() {
      _paymentAmountCtrl.text = _finalSettlementAmount.toStringAsFixed(2);
      _recalculate();
    });
  }

  void _handleCancel() {
    if (widget.onBack != null) {
      widget.onBack!();
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _handleSubmit() async {
    _recalculate();

    if (!_formKey.currentState!.validate()) return;

    final pay = double.tryParse(_paymentAmountCtrl.text.trim()) ?? 0.0;
    final manualInt = double.tryParse(_manualFinalInterestCtrl.text.trim()) ?? 0.0;

    if (pay <= 0 && _finalSettlementAmount > 0) {
      AppNotification.validation(context, 'Please enter a valid payment amount.');
      return;
    }

    if (pay > _finalSettlementAmount + 0.01) {
      AppNotification.validation(
        context,
        'Payment amount cannot exceed Final Settlement Amount (${AppConstants.formatCurrency(_finalSettlementAmount)})',
      );
      return;
    }

    setState(() => _isSubmitting = true);

    final provider = context.read<LoanProvider>();
    final res = await provider.closeOrSettleLoan({
      'loan_id': widget.loanId,
      'manual_final_interest': manualInt,
      'payment_amount': pay,
      'payment_mode': _paymentMode,
      'remarks': _remarksCtrl.text.trim(),
    });

    setState(() => _isSubmitting = false);

    if (res != null && res['success'] == true && mounted) {
      final receipt = res['data']?['receipt'] ?? res['receipt'];
      final double backendRemaining = double.tryParse(
            res['data']?['remaining_balance']?.toString() ??
            res['remaining_balance']?.toString() ??
            _remainingAfterPayment.toString(),
          ) ?? _remainingAfterPayment;
      final String backendStatus = res['data']?['loan_status']?.toString() ??
          (backendRemaining <= 0.001 ? 'CLOSED' : 'ACTIVE');
      final bool isClosed = backendStatus == 'CLOSED' || backendRemaining <= 0.001;

      SuccessDialog.show(
        context: context,
        title: isClosed ? 'Loan Closed Successfully' : 'Settlement Payment Recorded',
        message: isClosed
            ? 'Loan closure and collateral release have been completed successfully. Remaining balance: ${AppConstants.formatCurrency(backendRemaining)}.'
            : 'Settlement payment of ${AppConstants.formatCurrency(pay)} recorded successfully. Remaining balance: ${AppConstants.formatCurrency(backendRemaining)}.',
        onOk: () {
          if (widget.onSuccess != null) {
            widget.onSuccess!();
          } else if (widget.onBack != null) {
            widget.onBack!();
          }
        },
        printLabel: 'Print Receipt',
        onPrint: () {
          final receiptData = receipt is Map<String, dynamic>
              ? receipt
              : (receipt is Map ? Map<String, dynamic>.from(receipt) : null);

          if (receiptData != null) {
            if (widget.onNavigate != null) {
              widget.onNavigate!(6, initialParams: {'receiptData': receiptData});
            } else {
              setState(() {
                _activeReceiptData = receiptData;
              });
            }
          } else if (widget.onSuccess != null) {
            widget.onSuccess!();
          }
        },
      );
    } else if (provider.errorMessage != null && mounted) {
      AppNotification.error(context, provider.errorMessage!);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_activeReceiptData != null) {
      return A4ReceiptViewer(
        receiptData: _activeReceiptData!,
        onClose: () {
          if (widget.onSuccess != null) {
            widget.onSuccess!();
          } else if (widget.onBack != null) {
            widget.onBack!();
          } else {
            setState(() {
              _activeReceiptData = null;
            });
          }
        },
      );
    }

    final provider = context.watch<LoanProvider>();
    final loan = provider.selectedLoan;
    final customer = provider.loanCustomer;

    if (loan == null || (provider.isLoadingDetails && provider.selectedLoan == null)) {
      if (provider.errorMessage != null && !provider.isLoadingDetails) {
        return Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 40, color: AppTheme.statusDanger),
              const SizedBox(height: 12),
              Text(
                provider.errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppTheme.darkNavy, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _loadLoanDetails,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Retry'),
              ),
            ],
          ),
        );
      }

      return Container(
        padding: const EdgeInsets.all(32),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const SizedBox(
          height: 180,
          child: Center(
            child: CircularProgressIndicator(color: AppTheme.goldPrimary),
          ),
        ),
      );
    }

    final isMobile = MediaQuery.of(context).size.width < 600;
    final pay = double.tryParse(_paymentAmountCtrl.text.trim()) ?? 0.0;
    final isFullSettlement = pay >= _finalSettlementAmount - 0.001 && _finalSettlementAmount > 0;
    final isPrincipalCleared = pay >= _currentOutstanding - 0.001;

    return SwipeBackDetector(
      enabled: isMobile,
      onSwipeBack: _handleCancel,
      child: Material(
        color: AppTheme.backgroundLight,
        child: SizedBox(
          width: double.infinity,
          height: double.infinity,
          child: Column(
          children: [
            // Header
            if (!isMobile)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                decoration: const BoxDecoration(
                  color: AppTheme.darkNavy,
                ),
                child: Row(
                  children: [
                IconButton(
                  tooltip: 'Back',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                  icon: const Icon(Icons.arrow_back, color: Colors.white),
                  onPressed: _handleCancel,
                ),
                const SizedBox(width: 6),
                Container(
                  width: isMobile ? 32 : 36,
                  height: isMobile ? 32 : 36,
                  decoration: BoxDecoration(
                    color: AppTheme.goldPrimary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: const Icon(Icons.lock_clock, color: AppTheme.goldPrimary, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Final Settlement & Loan Closure: ${loan.loanNo}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(color: Colors.white, fontWeight: FontWeight.bold, fontSize: isMobile ? 14 : 16),
                  ),
                ),
              ],
            ),
          ),
          // Form Body
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(isMobile ? 12 : 20),
              child: Center(
                child: Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(maxWidth: 1200),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppTheme.silverBorder, width: 0.8),
                    boxShadow: const [BoxShadow(color: Color(0x05000000), blurRadius: 10, offset: Offset(0, 4))],
                  ),
                  padding: EdgeInsets.all(isMobile ? 16 : 24),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Loan & Customer Meta Panel
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppTheme.silverLight,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppTheme.silverBorder),
                          ),
                          child: isMobile
                              ? Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Customer: ${customer?.name ?? 'Customer'} (${customer?.customerCode ?? ''})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                    const SizedBox(height: 4),
                                    Text('Loan Type: ${loan.loanType.replaceAll('_', ' ')} • Opened: ${loan.displayCreationDate}', style: const TextStyle(fontSize: 10, color: AppTheme.silverDark)),
                                    const SizedBox(height: 6),
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text('Original Principal: ${AppConstants.formatCurrency(loan.principalAmount)}', style: const TextStyle(fontSize: 10)),
                                        Text('Total Paid: ${AppConstants.formatCurrency(loan.totalPaid)}', style: const TextStyle(fontSize: 10, color: Color(0xFF065F46), fontWeight: FontWeight.bold)),
                                      ],
                                    ),
                                  ],
                                )
                              : Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text('Customer: ${customer?.name ?? 'Customer'} (${customer?.customerCode ?? ''})', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                        Text('Loan Type: ${loan.loanType.replaceAll('_', ' ')} • Opened: ${loan.displayCreationDate}', style: const TextStyle(fontSize: 11, color: AppTheme.silverDark)),
                                      ],
                                    ),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text('Original Principal: ${AppConstants.formatCurrency(loan.principalAmount)}', style: const TextStyle(fontSize: 11)),
                                        Text('Total Paid To Date: ${AppConstants.formatCurrency(loan.totalPaid)}', style: const TextStyle(fontSize: 11, color: Color(0xFF065F46), fontWeight: FontWeight.bold)),
                                      ],
                                    ),
                                  ],
                                ),
                        ),
                        const SizedBox(height: 18),

                        // SECTION: Manual Final Interest & Live Calculation
                        if (isMobile) ...[
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppTheme.silverBorder),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Current Outstanding', style: TextStyle(fontSize: 10, color: AppTheme.silverDark, fontWeight: FontWeight.w600)),
                                const SizedBox(height: 2),
                                Text(
                                  AppConstants.formatCurrency(_currentOutstanding),
                                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: AppTheme.darkNavy),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _manualFinalInterestCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: const InputDecoration(
                              labelText: 'Manual Final Interest (₹)',
                              hintText: '0.00',
                              prefixIcon: Icon(Icons.edit_note, color: AppTheme.goldDark),
                            ),
                            onChanged: (_) => setState(() => _recalculate()),
                          ),
                        ] else
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: AppTheme.silverBorder),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text('Current Outstanding', style: TextStyle(fontSize: 11, color: AppTheme.silverDark, fontWeight: FontWeight.w600)),
                                      const SizedBox(height: 4),
                                      Text(
                                        AppConstants.formatCurrency(_currentOutstanding),
                                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppTheme.darkNavy),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextFormField(
                                  controller: _manualFinalInterestCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  decoration: const InputDecoration(
                                    labelText: 'Manual Final Interest (₹)',
                                    hintText: '0.00',
                                    prefixIcon: Icon(Icons.edit_note, color: AppTheme.goldDark),
                                  ),
                                  onChanged: (_) => setState(() => _recalculate()),
                                ),
                              ),
                            ],
                          ),
                        const SizedBox(height: 14),

                        // Live Final Settlement Amount Banner
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppTheme.goldLight.withValues(alpha: 0.4),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppTheme.goldPrimary, width: 1.5),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('FINAL SETTLEMENT AMOUNT', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppTheme.darkNavy)),
                                  Text('(Current Outstanding + Manual Final Interest)', style: TextStyle(fontSize: 9, color: AppTheme.silverDark)),
                                ],
                              ),
                              Text(
                                AppConstants.formatCurrency(_finalSettlementAmount),
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: AppTheme.goldDark),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),

                        // Payment Amount Input & Quick Full Pay Button
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _paymentAmountCtrl,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                decoration: const InputDecoration(
                                  labelText: 'Payment Received Now (₹) *',
                                  hintText: 'Enter partial or full amount',
                                  prefixIcon: Icon(Icons.payments, color: AppTheme.goldDark),
                                ),
                                onChanged: (_) => setState(() => _recalculate()),
                                validator: (val) {
                                  if (val == null || val.trim().isEmpty) return 'Enter payment amount';
                                  final d = double.tryParse(val.trim());
                                  if (d == null || d < 0) return 'Enter valid amount';
                                  if (d > _finalSettlementAmount + 0.01) return 'Exceeds settlement amount';
                                  return null;
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            ElevatedButton(
                              onPressed: _setFullPayment,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.darkNavy,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                              ),
                              child: const Text('PAY FULL', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11)),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // Payment Mode & Remarks
                        if (isMobile) ...[
                          DropdownButtonFormField<String>(
                            initialValue: _paymentMode,
                            decoration: const InputDecoration(labelText: 'Payment Mode', prefixIcon: Icon(Icons.account_balance, color: AppTheme.silverDark)),
                            items: ['CASH', 'BANK_TRANSFER', 'UPI', 'CHEQUE'].map((m) {
                              return DropdownMenuItem(value: m, child: Text(m.replaceAll('_', ' '), style: const TextStyle(fontSize: 13)));
                            }).toList(),
                            onChanged: (val) => setState(() => _paymentMode = val ?? 'CASH'),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _remarksCtrl,
                            decoration: const InputDecoration(labelText: 'Remarks (Optional)', prefixIcon: Icon(Icons.notes, color: AppTheme.silverDark)),
                          ),
                        ] else
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  initialValue: _paymentMode,
                                  decoration: const InputDecoration(labelText: 'Payment Mode', prefixIcon: Icon(Icons.account_balance, color: AppTheme.silverDark)),
                                  items: ['CASH', 'BANK_TRANSFER', 'UPI', 'CHEQUE'].map((m) {
                                    return DropdownMenuItem(value: m, child: Text(m.replaceAll('_', ' '), style: const TextStyle(fontSize: 13)));
                                  }).toList(),
                                  onChanged: (val) => setState(() => _paymentMode = val ?? 'CASH'),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextFormField(
                                  controller: _remarksCtrl,
                                  decoration: const InputDecoration(labelText: 'Remarks (Optional)', prefixIcon: Icon(Icons.notes, color: AppTheme.silverDark)),
                                ),
                              ),
                            ],
                          ),
                        const SizedBox(height: 16),

                        // Live Status Prediction Banner
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: isFullSettlement
                                ? const Color(0xFFECFDF5)
                                : (isPrincipalCleared ? const Color(0xFFFFFBEB) : AppTheme.silverLight),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isFullSettlement
                                  ? const Color(0xFFA7F3D0)
                                  : (isPrincipalCleared ? const Color(0xFFFDE68A) : AppTheme.silverBorder),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      isFullSettlement
                                          ? 'RESULT: LOAN WILL BE CLOSED & ALL GOLD RELEASED'
                                          : (isPrincipalCleared
                                              ? 'RESULT: LOAN WILL REMAIN ACTIVE (INTEREST PENDING)'
                                              : 'RESULT: LOAN WILL REMAIN ACTIVE (PARTIAL PAYMENT)'),
                                      style: TextStyle(
                                        fontSize: isMobile ? 10 : 11,
                                        fontWeight: FontWeight.w800,
                                        color: isFullSettlement
                                            ? const Color(0xFF065F46)
                                            : (isPrincipalCleared ? const Color(0xFFD97706) : AppTheme.darkNavy),
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      isFullSettlement
                                          ? 'Principal and interest cleared. Remaining balance: Rs 0.00'
                                          : (isPrincipalCleared
                                              ? 'Principal cleared (${AppConstants.formatCurrency(_currentOutstanding)}). Interest pending: ${AppConstants.formatCurrency(_remainingAfterPayment)}'
                                              : 'Partial payment received (${AppConstants.formatCurrency(pay)}). Remaining balance: ${AppConstants.formatCurrency(_remainingAfterPayment)}'),
                                      style: TextStyle(
                                        fontSize: isMobile ? 10 : 11,
                                        color: isFullSettlement
                                            ? const Color(0xFF047857)
                                            : (isPrincipalCleared ? const Color(0xFFB45309) : AppTheme.silverDark),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                isFullSettlement
                                    ? Icons.check_circle
                                    : (isPrincipalCleared ? Icons.info_outline : Icons.pending),
                                color: isFullSettlement
                                    ? const Color(0xFF065F46)
                                    : (isPrincipalCleared ? const Color(0xFFD97706) : AppTheme.silverDark),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 24),

                        // Submit Buttons
                        if (isMobile)
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              ElevatedButton(
                                onPressed: _isSubmitting ? null : _handleSubmit,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: isFullSettlement ? const Color(0xFF065F46) : AppTheme.goldPrimary,
                                  foregroundColor: isFullSettlement ? Colors.white : AppTheme.darkNavy,
                                  padding: const EdgeInsets.symmetric(vertical: 14),
                                ),
                                child: _isSubmitting
                                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                    : Text(
                                        isFullSettlement ? 'CONFIRM FULL SETTLEMENT & CLOSE LOAN' : 'SAVE PARTIAL SETTLEMENT PAYMENT',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
                                      ),
                              ),
                              const SizedBox(height: 8),
                              OutlinedButton(onPressed: _handleCancel, child: const Text('Cancel')),
                            ],
                          )
                        else
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              OutlinedButton(onPressed: _handleCancel, child: const Text('Cancel')),
                              const SizedBox(width: 12),
                              ElevatedButton(
                                onPressed: _isSubmitting ? null : _handleSubmit,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: isFullSettlement ? const Color(0xFF065F46) : AppTheme.goldPrimary,
                                  foregroundColor: isFullSettlement ? Colors.white : AppTheme.darkNavy,
                                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                                ),
                                child: _isSubmitting
                                    ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                                    : Text(
                                        isFullSettlement ? 'CONFIRM FULL SETTLEMENT & CLOSE LOAN' : 'SAVE PARTIAL SETTLEMENT PAYMENT',
                                        style: const TextStyle(fontWeight: FontWeight.bold),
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
          ),
        ],
      ),
    ),
    ),
    );
  }
}

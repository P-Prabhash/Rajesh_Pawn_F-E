// lib/screens/loans/create_additional_loan_screen.dart

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../config/constants.dart';
import '../../config/theme.dart';
import '../../models/gold_item.dart';
import '../../models/loan.dart';
import '../../providers/loan_provider.dart';
import '../../providers/mobile_title_provider.dart';
import '../../services/api_service.dart';
import '../../widgets/a4_receipt_viewer.dart';
import '../../widgets/app_notification.dart';
import '../../widgets/gold_badge.dart';
import '../../widgets/success_dialog.dart';
import '../../widgets/swipe_back_detector.dart';

class CreateAdditionalLoanScreen extends StatefulWidget {
  final int? preselectedCustomerId;
  final VoidCallback? onBack;
  final VoidCallback? onSuccess;
  final Function(int targetTab, {Map<String, dynamic>? initialParams})? onNavigate;

  const CreateAdditionalLoanScreen({
    super.key,
    this.preselectedCustomerId,
    this.onBack,
    this.onSuccess,
    this.onNavigate,
  });

  @override
  State<CreateAdditionalLoanScreen> createState() =>
      _CreateAdditionalLoanScreenState();
}

class _CreateAdditionalLoanScreenState
    extends State<CreateAdditionalLoanScreen> {
  final _formKey = GlobalKey<FormState>();
  Map<String, dynamic>? _activeReceiptData;

  // ============================================================
  // ADDITIONAL LOAN TYPES
  // ============================================================

  static const String goldAdded = 'GOLD_ITEM';
  static const String amountOnly = 'AMOUNT_ONLY';

  String _additionalType = goldAdded;

  // ============================================================
  // CUSTOMER SEARCH
  // ============================================================

  final TextEditingController _customerSearchCtrl = TextEditingController();
  Timer? _searchDebounce;
  bool _isSearchingCustomers = false;
  List<Map<String, dynamic>> _customerResults = [];
  Map<String, dynamic>? _selectedCustomer;

  // ============================================================
  // EXISTING LOANS
  // ============================================================

  int? _selectedLoanId;
  List<Loan> _existingLoans = [];

  // ============================================================
  // AVAILABLE GOLD
  // ============================================================

  List<GoldItem> _customerAvailableGold = [];
  final Set<int> _selectedGoldItemIds = {};
  double _totalPledgedWeight = 0.0;

  // ============================================================
  // FORM
  // ============================================================

  final TextEditingController _principalCtrl = TextEditingController();
  final TextEditingController _manualInterestCtrl = TextEditingController(text: '0.00');
  final TextEditingController _monthlyRateCtrl = TextEditingController(text: '2.00');
  final TextEditingController _remarksCtrl = TextEditingController();

  // ============================================================
  // STATE
  // ============================================================

  bool _isLoadingCustomerData = false;
  bool _isSubmitting = false;

  Loan? get _selectedLoan {
    if (_selectedLoanId == null) return null;
    for (final loan in _existingLoans) {
      if (loan.id == _selectedLoanId) return loan;
    }
    return null;
  }

  int get _currentStepNum {
    if (_selectedCustomer == null || _selectedLoanId == null) return 1;
    if (_principalCtrl.text.trim().isEmpty) return 2;
    return 3;
  }

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (mounted) {
        context.read<MobileTitleProvider>().setTitle('Additional Loan');
      }
      if (widget.preselectedCustomerId != null) {
        await _loadCustomerById(widget.preselectedCustomerId!);
      }
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _customerSearchCtrl.dispose();
    _principalCtrl.dispose();
    _manualInterestCtrl.dispose();
    _monthlyRateCtrl.dispose();
    _remarksCtrl.dispose();
    super.dispose();
  }

  // ============================================================
  // CUSTOMER SEARCH
  // ============================================================

  void _onCustomerSearchChanged(String value) {
    _searchDebounce?.cancel();
    final query = value.trim();

    if (query.isEmpty) {
      setState(() {
        _customerResults = [];
        _isSearchingCustomers = false;
      });
      return;
    }

    _searchDebounce = Timer(
      const Duration(milliseconds: 400),
      () => _searchCustomers(query),
    );
  }

  Future<void> _searchCustomers(String query) async {
    if (!mounted) return;

    setState(() {
      _isSearchingCustomers = true;
    });

    try {
      final results = await ApiService.searchAdditionalLoanCustomers(query);
      if (!mounted) return;

      setState(() {
        _customerResults = results;
        _isSearchingCustomers = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _customerResults = [];
        _isSearchingCustomers = false;
      });

      _showError('Customer search failed: ${e.toString().replaceFirst('Exception: ', '')}');
    }
  }

  Future<void> _loadCustomerById(int customerId) async {
    try {
      final data = await ApiService.getCustomerDetails(customerId);
      if (data['customer'] is Map) {
        final cust = Map<String, dynamic>.from(data['customer'] as Map);
        await _selectCustomer(cust);
      }
    } catch (_) {}
  }

  // ============================================================
  // SELECT CUSTOMER
  // ============================================================

  Future<void> _selectCustomer(Map<String, dynamic> customer) async {
    final customerId = int.tryParse('${customer['customer_id'] ?? customer['id'] ?? 0}');
    if (customerId == null || customerId <= 0) return;

    FocusScope.of(context).unfocus();

    final cName = customer['name'] ?? customer['customer_name'] ?? '';
    final cCode = customer['customer_code'] ?? '';

    setState(() {
      _selectedCustomer = customer;
      _customerSearchCtrl.text = '$cName ($cCode)'.trim();
      _customerResults = [];
      _selectedLoanId = null;
      _existingLoans = [];
      _customerAvailableGold = [];
      _selectedGoldItemIds.clear();
      _totalPledgedWeight = 0;
      _isLoadingCustomerData = true;
    });

    try {
      final loans = await ApiService.getLoans(customerId: customerId);
      final gold = await ApiService.getGoldItems(customerId: customerId, status: 'AVAILABLE');

      final activeLoans = loans.where((loan) {
        final st = loan.status.toUpperCase();
        return st != 'CLOSED';
      }).toList();

      int? autoLoanId;
      if (activeLoans.length == 1) {
        autoLoanId = activeLoans.first.id;
      }

      if (!mounted) return;

      setState(() {
        _existingLoans = activeLoans;
        _selectedLoanId = autoLoanId;
        _customerAvailableGold = gold;
        _isLoadingCustomerData = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _existingLoans = [];
        _customerAvailableGold = [];
        _isLoadingCustomerData = false;
      });

      _showError('Unable to load customer loan/gold data: $e');
    }
  }

  void _clearCustomer() {
    if (_isSubmitting) return;

    setState(() {
      _selectedCustomer = null;
      _selectedLoanId = null;
      _existingLoans = [];
      _customerAvailableGold = [];
      _selectedGoldItemIds.clear();
      _totalPledgedWeight = 0;
      _customerSearchCtrl.clear();
    });
  }

  void _selectLoan(int? loanId) {
    setState(() {
      _selectedLoanId = loanId;
      _selectedGoldItemIds.clear();
      _totalPledgedWeight = 0;
    });
  }

  void _toggleGoldSelection(GoldItem item) {
    if (_additionalType != goldAdded) return;

    setState(() {
      if (_selectedGoldItemIds.contains(item.id)) {
        _selectedGoldItemIds.remove(item.id);
        _totalPledgedWeight -= item.weight;
        if (_totalPledgedWeight < 0) _totalPledgedWeight = 0;
      } else {
        _selectedGoldItemIds.add(item.id);
        _totalPledgedWeight += item.weight;
      }
    });
  }

  void _changeAdditionalType(String type) {
    if (_isSubmitting) return;

    setState(() {
      _additionalType = type;
      if (type == amountOnly) {
        _selectedGoldItemIds.clear();
        _totalPledgedWeight = 0;
      }
    });
  }

  // ============================================================
  // SUBMIT
  // ============================================================

  Future<void> _handleSubmit() async {
    if (_isSubmitting) return;
    if (!_formKey.currentState!.validate()) return;

    if (_selectedCustomer == null) {
      _showError('Please search and select a customer.');
      return;
    }

    if (_selectedLoanId == null) {
      _showError('Please select an active pawn loan.');
      return;
    }

    final principal = double.tryParse(_principalCtrl.text.trim()) ?? 0.0;
    if (principal <= 0) {
      _showError('Enter a valid additional loan amount.');
      return;
    }

    final manualInterest = double.tryParse(_manualInterestCtrl.text.trim()) ?? 0.0;
    if (manualInterest < 0) {
      _showError('Manual interest cannot be negative.');
      return;
    }

    final monthlyRate = double.tryParse(_monthlyRateCtrl.text.trim()) ?? 2.0;
    if (monthlyRate < 0) {
      _showError('Monthly rate cannot be negative.');
      return;
    }

    final typeToSubmit = _selectedGoldItemIds.isNotEmpty ? goldAdded : amountOnly;

    setState(() {
      _isSubmitting = true;
    });

    try {
      final provider = context.read<LoanProvider>();

      final data = <String, dynamic>{
        'customer_id': int.tryParse('${_selectedCustomer!['id'] ?? _selectedCustomer!['customer_id'] ?? 0}') ?? 0,
        'loan_id': _selectedLoanId,
        'parent_loan_id': _selectedLoanId,
        'additional_type': typeToSubmit,
        'gold_item_ids': typeToSubmit == goldAdded ? _selectedGoldItemIds.toList() : <int>[],
        'principal_amount': principal,
        'additional_amount': principal,
        'initial_interest': manualInterest,
        'manual_interest': manualInterest,
        'monthly_interest_rate': monthlyRate,
        'interest_type': 'MONTHLY_SIMPLE',
        'remarks': _remarksCtrl.text.trim(),
      };

      final res = await provider.createAdditionalLoan(data);

      if (!mounted) return;

      setState(() {
        _isSubmitting = false;
      });

      if (res != null && res['success'] == true) {
        final receipt = res['data']?['receipt'] ?? res['receipt'];
        final loanData = res['data']?['loan'] ?? res['data'] ?? res['loan'];
        final loanId = loanData?['id'] ?? res['data']?['loan_id'];

        SuccessDialog.show(
          context: context,
          title: 'Additional Loan Created Successfully',
          message: 'Additional pawn loan has been saved successfully.',
          onOk: () {
            if (widget.onSuccess != null) {
              widget.onSuccess!();
            } else if (widget.onBack != null) {
              widget.onBack!();
            }
          },
          nextLabel: 'Process Payment',
          onNext: () {
            final targetLoanId = loanId is int ? loanId : int.tryParse(loanId?.toString() ?? '');
            final targetLoanData = loanData is Map<String, dynamic>
                ? loanData
                : (loanData is Map ? Map<String, dynamic>.from(loanData) : null);

            if (widget.onNavigate != null) {
              widget.onNavigate!(3, initialParams: {
                'action': 'new_payment',
                'preselectedLoanId': targetLoanId,
                'initialLoanData': targetLoanData,
              });
            } else if (widget.onSuccess != null) {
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
        return;
      }

      _showError(provider.errorMessage ?? 'Unable to update pawn loan.');
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isSubmitting = false;
      });

      _showError('Additional loan error: $e');
    }
  }

  void _showError(String message) {
    AppNotification.error(context, message);
  }

  void _handleCancel() {
    if (_isSubmitting) return;
    if (widget.onBack != null) {
      widget.onBack!();
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  // ============================================================
  // STEPPER HEADER
  // ============================================================

  Widget _buildStepperBar(bool isMobile) {
    if (isMobile) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _buildStepCircle(1, 'Select Loan', _currentStepNum >= 1),
          Container(
            width: 70,
            height: 1.5,
            color: _currentStepNum >= 2 ? AppTheme.primaryDarkTeal : AppTheme.borderLight,
            margin: const EdgeInsets.symmetric(horizontal: 14),
          ),
          _buildStepCircle(2, 'Loan Details', _currentStepNum >= 2),
          Container(
            width: 70,
            height: 1.5,
            color: _currentStepNum >= 3 ? AppTheme.primaryDarkTeal : AppTheme.borderLight,
            margin: const EdgeInsets.symmetric(horizontal: 14),
          ),
          _buildStepCircle(3, 'Confirm', _currentStepNum >= 3),
        ],
      ),
    );
  }

  Widget _buildStepCircle(int number, String label, bool isActive) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(
          radius: 13,
          backgroundColor: isActive ? AppTheme.primaryDarkTeal : const Color(0xFFF1F5F9),
          child: Text(
            '$number',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: isActive ? Colors.white : AppTheme.secondaryText,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 13,
            fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
            color: isActive ? AppTheme.primaryDarkTeal : AppTheme.secondaryText,
          ),
        ),
      ],
    );
  }

  // ============================================================
  // CARDS & UI COMPONENTS
  // ============================================================

  Widget _buildLoanCard(Loan loan) {
    final selected = _selectedLoanId == loan.id;

    return InkWell(
      onTap: () => _selectLoan(loan.id),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFF0FDF4) : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? AppTheme.primaryDarkTeal : AppTheme.borderLight,
            width: selected ? 1.5 : 0.8,
          ),
        ),
        child: Row(
          children: [
            Radio<int>(
              value: loan.id,
              groupValue: _selectedLoanId,
              activeColor: AppTheme.primaryDarkTeal,
              onChanged: _selectLoan,
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    loan.loanNo,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppTheme.darkNavy,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Original Loan Created: ${loan.displayCreationDate} • Additional Date: ${AppConstants.formatDate(DateTime.now().toString())}',
                    style: const TextStyle(
                      fontSize: 10,
                      color: AppTheme.secondaryText,
                    ),
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                const Text('Principal', style: TextStyle(fontSize: 10, color: AppTheme.secondaryText)),
                Text(
                  AppConstants.formatCurrency(loan.principalAmount),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 3),
                Text(
                  'Outstanding ${AppConstants.formatCurrency(loan.remainingBalance)}',
                  style: const TextStyle(fontSize: 10, color: AppTheme.primaryDarkTeal, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(width: 8),
            GoldBadge(status: loan.status, fontSize: 8),
          ],
        ),
      ),
    );
  }

  Widget _buildGoldCard(GoldItem item) {
    final selected = _selectedGoldItemIds.contains(item.id);

    return InkWell(
      onTap: _selectedLoanId == null ? null : () => _toggleGoldSelection(item),
      borderRadius: BorderRadius.circular(10),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFF0FDF4) : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? AppTheme.primaryDarkTeal : AppTheme.borderLight,
            width: selected ? 1.4 : 0.8,
          ),
        ),
        child: Row(
          children: [
            Checkbox(
              value: selected,
              activeColor: AppTheme.primaryDarkTeal,
              onChanged: _selectedLoanId == null ? null : (_) => _toggleGoldSelection(item),
            ),
            const Icon(Icons.diamond, color: AppTheme.secondaryTeal, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${item.itemName} • ${item.purity}',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Weight: ${AppConstants.formatWeight(item.weight)}',
                    style: const TextStyle(fontSize: 11, color: AppTheme.secondaryText),
                  ),
                ],
              ),
            ),
            const Text(
              'AVAILABLE',
              style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: AppTheme.statusActive),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTypeCard({
    required String type,
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    final selected = _additionalType == type;

    return InkWell(
      onTap: _isSubmitting ? null : () => _changeAdditionalType(type),
      borderRadius: BorderRadius.circular(12),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFF0FDF4) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? AppTheme.primaryDarkTeal : AppTheme.borderLight,
            width: selected ? 1.8 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
              color: selected ? AppTheme.primaryDarkTeal : AppTheme.secondaryText,
              size: 20,
            ),
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: selected ? const Color(0xFFDCFCE7) : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                icon,
                color: selected ? AppTheme.primaryDarkTeal : AppTheme.secondaryText,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: selected ? AppTheme.primaryDarkTeal : AppTheme.mainText,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppTheme.secondaryText,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: Colors.white70, fontSize: 11),
            ),
          ),
          Text(
            value,
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _submitButton() {
    if (_isSubmitting) {
      return const SizedBox(
        height: 20,
        width: 20,
        child: CircularProgressIndicator(color: AppTheme.darkNavy, strokeWidth: 2),
      );
    }

    return const Text(
      'UPDATE PAWN LOAN',
      style: TextStyle(fontWeight: FontWeight.bold),
    );
  }

  // ============================================================
  // BUILD MAIN
  // ============================================================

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

    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 600;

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
              // TOP BANNER
              if (!isMobile)
                Container(
                  width: double.infinity,
                  height: 76,
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryDarkTeal,
                    borderRadius: BorderRadius.circular(14),
                    gradient: const LinearGradient(
                      colors: [Color(0xFF00443F), Color(0xFF005B55), Color(0xFF087F75)],
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                    ),
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        right: 0,
                        top: -20,
                        bottom: -20,
                        child: Container(
                          width: 90,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppTheme.sidebarActiveMint.withValues(alpha: 0.18),
                              width: 18,
                            ),
                          ),
                        ),
                      ),
                      Row(
                        children: [
                          IconButton(
                            tooltip: 'Back',
                            icon: const Icon(Icons.arrow_back, color: Colors.white, size: 22),
                            onPressed: _handleCancel,
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.white24),
                            ),
                            child: const Icon(Icons.layers_rounded, color: Colors.white, size: 20),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  'Additional Loan',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                const Text(
                                  'Add new gold collateral or an additional amount to an existing pawn loan',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: Colors.white70,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

              // STEPPER HEADER
              _buildStepperBar(isMobile),

              // BODY
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(isMobile ? 6 : 16),
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(isMobile ? 8 : 12),
                      border: Border.all(color: AppTheme.borderLight, width: 0.8),
                      boxShadow: const [BoxShadow(color: Color(0x05000000), blurRadius: 10, offset: Offset(0, 4))],
                    ),
                    padding: EdgeInsets.all(isMobile ? 10 : 20),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // INFO NOTICE BANNER
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEBF5FF),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFFBFDBFE)),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: const BoxDecoration(
                                    color: Color(0xFF1E3A8A),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.info_outline_rounded, size: 14, color: Colors.white),
                                ),
                                const SizedBox(width: 12),
                                const Expanded(
                                  child: Text(
                                    'Additional loan is applied to the selected ACTIVE pawn loan. Choose either new available gold collateral or an additional amount against the existing collateral.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF1E3A8A),
                                      height: 1.3,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 18),

                          // TYPE HEADING
                          Row(
                            children: [
                              const Icon(Icons.layers_outlined, color: AppTheme.primaryDarkTeal, size: 20),
                              const SizedBox(width: 8),
                              Text(
                                'Additional Loan Type',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.primaryDarkTeal,
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 10),

                          LayoutBuilder(
                            builder: (context, typeConstraints) {
                              final compact = typeConstraints.maxWidth < 520;

                              if (compact) {
                                return Column(
                                  children: [
                                    _buildTypeCard(
                                      type: goldAdded,
                                      icon: Icons.diamond_outlined,
                                      title: 'Add New Gold',
                                      subtitle: 'Add available gold as new collateral',
                                    ),
                                    const SizedBox(height: 10),
                                    _buildTypeCard(
                                      type: amountOnly,
                                      icon: Icons.currency_rupee_rounded,
                                      title: 'Additional Amount Only',
                                      subtitle: 'Give amount against existing gold',
                                    ),
                                  ],
                                );
                              }

                              return Row(
                                children: [
                                  Expanded(
                                    child: _buildTypeCard(
                                      type: goldAdded,
                                      icon: Icons.diamond_outlined,
                                      title: 'Add New Gold',
                                      subtitle: 'Add available gold as new collateral',
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: _buildTypeCard(
                                      type: amountOnly,
                                      icon: Icons.currency_rupee_rounded,
                                      title: 'Additional Amount Only',
                                      subtitle: 'Give amount against existing gold',
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),

                          const SizedBox(height: 20),

                          // CUSTOMER SEARCH HEADING
                          Row(
                            children: [
                              const Icon(Icons.person_search_outlined, color: AppTheme.primaryDarkTeal, size: 20),
                              const SizedBox(width: 8),
                              Text(
                                'Search Customer / Loan',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.primaryDarkTeal,
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 8),

                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _customerSearchCtrl,
                                  onChanged: _onCustomerSearchChanged,
                                  decoration: InputDecoration(
                                    hintText: 'Search by Name / Mobile / Aadhaar / Customer No / Loan No',
                                    hintStyle: const TextStyle(color: AppTheme.secondaryText, fontSize: 13),
                                    prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.secondaryTeal),
                                    suffixIcon: _isSearchingCustomers
                                        ? const Padding(
                                            padding: EdgeInsets.all(12),
                                            child: SizedBox(
                                              width: 18,
                                              height: 18,
                                              child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.primaryDarkTeal),
                                            ),
                                          )
                                        : null,
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                      borderSide: const BorderSide(color: AppTheme.borderLight),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                      borderSide: const BorderSide(color: AppTheme.borderLight),
                                    ),
                                    focusedBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(10),
                                      borderSide: const BorderSide(color: AppTheme.secondaryTeal, width: 1.5),
                                    ),
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              ElevatedButton(
                                onPressed: () {
                                  final q = _customerSearchCtrl.text.trim();
                                  if (q.isNotEmpty) {
                                    _searchCustomers(q);
                                  }
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppTheme.primaryDarkTeal,
                                  foregroundColor: Colors.white,
                                  minimumSize: const Size(110, 48),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  elevation: 0,
                                ),
                                child: Text(
                                  'Search',
                                  style: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w800),
                                ),
                              ),
                            ],
                          ),

                          // RESULTS
                          if (_customerResults.isNotEmpty)
                            Container(
                              margin: const EdgeInsets.only(top: 6),
                              constraints: const BoxConstraints(maxHeight: 280),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AppTheme.borderLight),
                                boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 10)],
                              ),
                              child: ListView.builder(
                                shrinkWrap: true,
                                itemCount: _customerResults.length,
                                itemBuilder: (context, index) {
                                  final customer = _customerResults[index];

                                  return Material(
                                    color: Colors.transparent,
                                    child: ListTile(
                                      dense: true,
                                      leading: const CircleAvatar(
                                        backgroundColor: Color(0xFFF0FDF4),
                                        child: Icon(Icons.person, color: AppTheme.primaryDarkTeal),
                                      ),
                                      title: Text(
                                        '${customer['name'] ?? customer['customer_name'] ?? '-'}',
                                        style: const TextStyle(fontWeight: FontWeight.bold),
                                      ),
                                      subtitle: Text(
                                        'Customer: ${customer['customer_code'] ?? '-'}\n'
                                        'Mobile: ${customer['mobile'] ?? '-'}\n'
                                        'Aadhaar: ${customer['aadhaar_number'] ?? customer['aadhaar'] ?? '-'}\n'
                                        'Loans: ${customer['existing_loans_count'] ?? 1} active loan(s)',
                                        style: const TextStyle(fontSize: 10.5),
                                      ),
                                      isThreeLine: true,
                                      trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: AppTheme.primaryDarkTeal),
                                      onTap: () => _selectCustomer(customer),
                                    ),
                                  );
                                },
                              ),
                            ),

                          // SELECTED CUSTOMER
                          if (_selectedCustomer != null)
                            Container(
                              margin: const EdgeInsets.only(top: 10),
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF0FDF4),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AppTheme.primaryDarkTeal),
                              ),
                              child: Row(
                                children: [
                                  const CircleAvatar(
                                    backgroundColor: AppTheme.primaryDarkTeal,
                                    child: Icon(Icons.person, color: Colors.white),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${_selectedCustomer!['name'] ?? '-'}',
                                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                                        ),
                                        Text(
                                          '${_selectedCustomer!['customer_code'] ?? '-'} • ${_selectedCustomer!['mobile'] ?? '-'}',
                                          style: const TextStyle(fontSize: 11, color: AppTheme.secondaryText),
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: _clearCustomer,
                                    icon: const Icon(Icons.clear, color: AppTheme.statusDanger),
                                  ),
                                ],
                              ),
                            ),

                          const SizedBox(height: 20),

                          // ACTIVE LOANS
                          Row(
                            children: [
                              const Icon(Icons.format_list_bulleted_rounded, color: AppTheme.primaryDarkTeal, size: 20),
                              const SizedBox(width: 8),
                              Text(
                                '1. Select Existing Active Pawn Loan',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.primaryDarkTeal,
                                ),
                              ),
                            ],
                          ),

                          const SizedBox(height: 8),

                          _isLoadingCustomerData
                              ? Container(
                                  height: 120,
                                  alignment: Alignment.center,
                                  child: const CircularProgressIndicator(color: AppTheme.primaryDarkTeal),
                                )
                              : _selectedCustomer == null
                                  ? Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF0FDF4),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: AppTheme.sidebarActiveMint.withValues(alpha: 0.6)),
                                      ),
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(14),
                                            decoration: BoxDecoration(
                                              color: AppTheme.sidebarActiveMint.withValues(alpha: 0.35),
                                              shape: BoxShape.circle,
                                            ),
                                            child: const Icon(
                                              Icons.manage_search_rounded,
                                              size: 44,
                                              color: AppTheme.primaryDarkTeal,
                                            ),
                                          ),
                                          const SizedBox(height: 12),
                                          Text(
                                            'Search and select a customer first',
                                            style: GoogleFonts.plusJakartaSans(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w800,
                                              color: AppTheme.primaryDarkTeal,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          const Text(
                                            'Use the search above to find a customer or loan.',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: AppTheme.secondaryText,
                                            ),
                                          ),
                                        ],
                                      ),
                                    )
                                  : _existingLoans.isEmpty
                                      ? Container(
                                          width: double.infinity,
                                          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFFEF2F2),
                                            borderRadius: BorderRadius.circular(10),
                                            border: Border.all(color: const Color(0xFFFCA5A5)),
                                          ),
                                          child: const Center(
                                            child: Text(
                                              'No ACTIVE pawn loan found for this customer.',
                                              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: AppTheme.statusDanger),
                                            ),
                                          ),
                                        )
                                      : ListView.builder(
                                          shrinkWrap: true,
                                          physics: const NeverScrollableScrollPhysics(),
                                          itemCount: _existingLoans.length,
                                          itemBuilder: (context, index) {
                                            return _buildLoanCard(_existingLoans[index]);
                                          },
                                        ),

                          // GOLD
                          if (_additionalType == goldAdded && _selectedCustomer != null) ...[
                            const SizedBox(height: 20),
                            Row(
                              children: [
                                const Icon(Icons.diamond_outlined, color: AppTheme.primaryDarkTeal, size: 20),
                                const SizedBox(width: 8),
                                Text(
                                  '2. Select Available Gold Collateral',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.primaryDarkTeal,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            _selectedLoanId == null
                                ? const Padding(
                                    padding: EdgeInsets.symmetric(vertical: 12),
                                    child: Text(
                                      'Select an active pawn loan above first.',
                                      style: TextStyle(fontSize: 12, color: AppTheme.secondaryText),
                                    ),
                                  )
                                : _customerAvailableGold.isEmpty
                                    ? const Padding(
                                        padding: EdgeInsets.symmetric(vertical: 12),
                                        child: Text(
                                          'No AVAILABLE gold items for this customer.',
                                          style: TextStyle(fontSize: 12, color: AppTheme.secondaryText),
                                        ),
                                      )
                                    : ListView.builder(
                                        shrinkWrap: true,
                                        physics: const NeverScrollableScrollPhysics(),
                                        itemCount: _customerAvailableGold.length,
                                        itemBuilder: (context, index) {
                                          return _buildGoldCard(_customerAvailableGold[index]);
                                        },
                                      ),
                            const SizedBox(height: 8),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'Selected: ${_selectedGoldItemIds.length} item(s)',
                                  style: const TextStyle(fontSize: 12, color: AppTheme.secondaryText),
                                ),
                                Text(
                                  'Total Pledged Weight: ${AppConstants.formatWeight(_totalPledgedWeight)}',
                                  style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppTheme.primaryDarkTeal),
                                ),
                              ],
                            ),
                          ],

                          const SizedBox(height: 20),

                          // AMOUNT + MANUAL INTEREST FIELDS
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final compact = constraints.maxWidth < 500;

                              final amountField = TextFormField(
                                controller: _principalCtrl,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                decoration: const InputDecoration(
                                  labelText: 'Additional Amount (₹) *',
                                  hintText: 'e.g. 5000',
                                  prefixIcon: Icon(Icons.currency_rupee_rounded, color: AppTheme.secondaryTeal),
                                ),
                                onChanged: (_) => setState(() {}),
                                validator: (value) {
                                  if (value == null || value.trim().isEmpty) {
                                    return 'Additional amount is required';
                                  }
                                  final amount = double.tryParse(value.trim());
                                  if (amount == null || amount <= 0) {
                                    return 'Enter valid amount';
                                  }
                                  return null;
                                },
                              );

                              final manualInterestField = TextFormField(
                                controller: _manualInterestCtrl,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                decoration: const InputDecoration(
                                  labelText: 'Initial / Manual Interest (₹)',
                                  hintText: 'e.g. 100',
                                  prefixIcon: Icon(Icons.percent_rounded, color: AppTheme.secondaryTeal),
                                ),
                                onChanged: (_) => setState(() {}),
                                validator: (value) {
                                  if (value == null || value.trim().isEmpty) return null;
                                  final amount = double.tryParse(value.trim());
                                  if (amount == null || amount < 0) {
                                    return 'Enter valid interest amount';
                                  }
                                  return null;
                                },
                              );

                              if (compact) {
                                return Column(
                                  children: [
                                    amountField,
                                    const SizedBox(height: 14),
                                    manualInterestField,
                                  ],
                                );
                              }

                              return Row(
                                children: [
                                  Expanded(child: amountField),
                                  const SizedBox(width: 12),
                                  Expanded(child: manualInterestField),
                                ],
                              );
                            },
                          ),

                          const SizedBox(height: 16),

                          // RATE + REMARKS
                          LayoutBuilder(
                            builder: (context, fieldConstraints) {
                              final rateField = TextFormField(
                                controller: _monthlyRateCtrl,
                                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                decoration: const InputDecoration(
                                  labelText: 'Monthly Rate (%)',
                                  suffixText: '% / mo',
                                  prefixIcon: Icon(Icons.percent_rounded, color: AppTheme.secondaryTeal),
                                ),
                              );

                              final remarksField = TextFormField(
                                controller: _remarksCtrl,
                                decoration: const InputDecoration(
                                  labelText: 'Remarks (Optional)',
                                  prefixIcon: Icon(Icons.notes_rounded, color: AppTheme.secondaryText),
                                ),
                              );

                              if (fieldConstraints.maxWidth < 500) {
                                return Column(
                                  children: [
                                    rateField,
                                    const SizedBox(height: 14),
                                    remarksField,
                                  ],
                                );
                              }

                              return Row(
                                children: [
                                  Expanded(child: rateField),
                                  const SizedBox(width: 12),
                                  Expanded(child: remarksField),
                                ],
                              );
                            },
                          ),

                          const SizedBox(height: 20),

                          // SUMMARY
                          if (_selectedLoan != null)
                            Builder(
                              builder: (context) {
                                final additionalVal = double.tryParse(_principalCtrl.text.trim()) ?? 0.0;
                                final interestVal = double.tryParse(_manualInterestCtrl.text.trim()) ?? 0.0;
                                final newPrincipalVal = _selectedLoan!.principalAmount + additionalVal;
                                final newBalanceVal = _selectedLoan!.remainingBalance + additionalVal + interestVal;

                                return Container(
                                  padding: const EdgeInsets.all(16),
                                  decoration: BoxDecoration(
                                    color: AppTheme.primaryDarkTeal,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'ADDITIONAL LOAN SUMMARY',
                                        style: GoogleFonts.plusJakartaSans(
                                          color: AppTheme.sidebarActiveMint,
                                          fontWeight: FontWeight.w900,
                                          fontSize: 12,
                                          letterSpacing: 0.8,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      _summaryRow('Pawn Loan No', _selectedLoan!.loanNo),
                                      _summaryRow('Current Principal', AppConstants.formatCurrency(_selectedLoan!.principalAmount)),
                                      _summaryRow('Current Balance / Due', AppConstants.formatCurrency(_selectedLoan!.remainingBalance)),
                                      _summaryRow('New Additional Amount', AppConstants.formatCurrency(additionalVal)),
                                      if (interestVal > 0) _summaryRow('Initial Interest Charged', AppConstants.formatCurrency(interestVal)),
                                      const Divider(color: Colors.white24, height: 16),
                                      _summaryRow('NEW TOTAL PRINCIPAL', AppConstants.formatCurrency(newPrincipalVal)),
                                      _summaryRow('NEW REMAINING BALANCE / DUE', AppConstants.formatCurrency(newBalanceVal)),
                                      _summaryRow(
                                        'New Gold Collateral',
                                        _selectedGoldItemIds.isNotEmpty
                                            ? AppConstants.formatWeight(_totalPledgedWeight)
                                            : '0.00g (Existing Collateral)',
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),

                          const SizedBox(height: 24),

                          // BUTTONS
                          Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              OutlinedButton(
                                onPressed: _isSubmitting ? null : _handleCancel,
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                                ),
                                child: const Text('Cancel'),
                              ),
                              const SizedBox(width: 12),
                              Container(
                                decoration: BoxDecoration(
                                  gradient: AppTheme.goldGradient,
                                  borderRadius: BorderRadius.circular(10),
                                  boxShadow: const [BoxShadow(color: Color(0x22D4AF37), blurRadius: 8, offset: Offset(0, 3))],
                                ),
                                child: ElevatedButton(
                                  onPressed: _isSubmitting ? null : _handleSubmit,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.transparent,
                                    shadowColor: Colors.transparent,
                                    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
                                  ),
                                  child: _submitButton(),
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

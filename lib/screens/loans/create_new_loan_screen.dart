// lib/screens/loans/create_new_loan_screen.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../config/constants.dart';
import '../../config/theme.dart';
import '../../models/gold_item.dart';
import '../../providers/customer_provider.dart';
import '../../providers/loan_provider.dart';
import '../../providers/mobile_title_provider.dart';
import '../../services/api_service.dart';
import '../../widgets/a4_receipt_viewer.dart';
import '../../widgets/app_notification.dart';
import '../../widgets/success_dialog.dart';
import '../../widgets/swipe_back_detector.dart';

class CreateNewLoanScreen extends StatefulWidget {
  final int? preselectedCustomerId;
  final List<int>? preselectedGoldItemIds;
  final VoidCallback? onBack;
  final VoidCallback? onSuccess;
  final VoidCallback? onBackNavigation;
  final Function(int targetTab, {Map<String, dynamic>? initialParams})? onNavigate;

  const CreateNewLoanScreen({
    super.key,
    this.preselectedCustomerId,
    this.preselectedGoldItemIds,
    this.onBack,
    this.onSuccess,
    this.onBackNavigation,
    this.onNavigate,
  });

  @override
  State<CreateNewLoanScreen> createState() => _CreateNewLoanScreenState();
}

class _CreateNewLoanScreenState extends State<CreateNewLoanScreen> {
  final _formKey = GlobalKey<FormState>();

  Map<String, dynamic>? _activeReceiptData;
  int? _selectedCustomerId;

  final TextEditingController _customerSearchCtrl = TextEditingController();
  final TextEditingController _principalCtrl = TextEditingController();
  final TextEditingController _monthlyRateCtrl = TextEditingController(text: '2.00');
  final TextEditingController _remarksCtrl = TextEditingController();

  List<dynamic> _filteredCustomers = [];
  bool _showCustomerResults = false;
  bool _isLoadingGold = false;
  bool _isSubmitting = false;

  List<GoldItem> _customerAvailableGold = [];
  final Set<int> _selectedGoldItemIds = {};
  final Map<int, int> _itemQuantities = {};
  double _totalPledgedWeight = 0.0;

  // ============================================================
  // INIT
  // ============================================================

  @override
  void initState() {
    super.initState();

    _selectedCustomerId = widget.preselectedCustomerId;

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      context.read<MobileTitleProvider>().setTitle('New Pawn Loan');

      final custProvider = context.read<CustomerProvider>();
      await custProvider.fetchCustomers();

      if (_selectedCustomerId != null && _selectedCustomerId! > 0) {
        final matches = custProvider.customers.where((c) => c.id == _selectedCustomerId).toList();
        if (matches.isNotEmpty) {
          _selectCustomer(matches.first);
        } else {
          await _fetchCustomerAvailableGold(_selectedCustomerId!);
        }
      }
    });
  }

  @override
  void dispose() {
    _customerSearchCtrl.dispose();
    _principalCtrl.dispose();
    _monthlyRateCtrl.dispose();
    _remarksCtrl.dispose();
    super.dispose();
  }

  // ============================================================
  // CUSTOMER SEARCH
  // ============================================================

  void _searchCustomer(String value) {
    final customers = context.read<CustomerProvider>().customers;

    setState(() {
      if (value.trim().isEmpty) {
        _filteredCustomers = [];
        _showCustomerResults = false;
        return;
      }

      final search = value.toLowerCase().trim();

      _filteredCustomers = customers.where((customer) {
        final name = customer.name.toString().toLowerCase();
        final code = customer.customerCode.toString().toLowerCase();
        final mobile = customer.mobile.toString().toLowerCase();

        return name.contains(search) || code.contains(search) || mobile.contains(search);
      }).toList();

      _showCustomerResults = true;
    });
  }

  void _selectCustomer(dynamic customer) {
    setState(() {
      _selectedCustomerId = customer.id;
      _customerSearchCtrl.text = '${customer.name} (${customer.customerCode})';
      _showCustomerResults = false;
    });

    _fetchCustomerAvailableGold(customer.id);
  }

  Future<void> _fetchCustomerAvailableGold(int customerId) async {
    setState(() {
      _isLoadingGold = true;
      _selectedGoldItemIds.clear();
      _itemQuantities.clear();
      _totalPledgedWeight = 0.0;
      _customerAvailableGold = [];
    });

    try {
      final items = await ApiService.getGoldItems(
        customerId: customerId,
        status: 'AVAILABLE',
      );

      if (!mounted) return;

      if (widget.preselectedGoldItemIds != null && widget.preselectedGoldItemIds!.isNotEmpty) {
        for (final item in items) {
          if (widget.preselectedGoldItemIds!.contains(item.id)) {
            _selectedGoldItemIds.add(item.id);
            _itemQuantities[item.id] = 1;
            _totalPledgedWeight += item.weight;
          }
        }
      } else {
        // Auto-select all available gold items by default for convenience
        for (final item in items) {
          _selectedGoldItemIds.add(item.id);
          _itemQuantities[item.id] = 1;
          _totalPledgedWeight += item.weight;
        }
      }

      setState(() {
        _customerAvailableGold = items;
        _isLoadingGold = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoadingGold = false;
      });

      AppNotification.error(context, 'Unable to load gold items: $e');
    }
  }

  void _recalculatePledgedWeight() {
    double total = 0.0;
    for (final item in _customerAvailableGold) {
      if (_selectedGoldItemIds.contains(item.id)) {
        final qty = _itemQuantities[item.id] ?? 1;
        total += (item.weight * qty);
      }
    }
    setState(() {
      _totalPledgedWeight = total;
    });
  }

  void _toggleGoldSelection(GoldItem item) {
    setState(() {
      if (_selectedGoldItemIds.contains(item.id)) {
        _selectedGoldItemIds.remove(item.id);
      } else {
        _selectedGoldItemIds.add(item.id);
        _itemQuantities[item.id] ??= 1;
      }
      _recalculatePledgedWeight();
    });
  }

  void _toggleSelectAllGold() {
    setState(() {
      if (_selectedGoldItemIds.length == _customerAvailableGold.length) {
        _selectedGoldItemIds.clear();
      } else {
        for (final item in _customerAvailableGold) {
          _selectedGoldItemIds.add(item.id);
          _itemQuantities[item.id] ??= 1;
        }
      }
      _recalculatePledgedWeight();
    });
  }

  void _updateItemQuantity(int itemId, int delta) {
    final current = _itemQuantities[itemId] ?? 1;
    final next = current + delta;
    if (next < 1) return;

    setState(() {
      _itemQuantities[itemId] = next;
      _recalculatePledgedWeight();
    });
  }

  // ============================================================
  // SUBMIT
  // ============================================================

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedCustomerId == null) {
      AppNotification.validation(
        context,
        'Please select a customer before creating a loan.',
      );
      return;
    }

    if (_selectedGoldItemIds.isEmpty) {
      AppNotification.validation(
        context,
        'Please select at least one gold item to pledge as collateral.',
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final provider = context.read<LoanProvider>();
      final principal = double.tryParse(_principalCtrl.text.trim()) ?? 0.0;
      final rate = double.tryParse(_monthlyRateCtrl.text.trim()) ?? 2.0;

      final res = await provider.createNewLoan({
        'customer_id': _selectedCustomerId,
        'gold_item_ids': _selectedGoldItemIds.toList(),
        'principal_amount': principal,
        'monthly_interest_rate': rate,
        'initial_interest': 0.0,
        'remarks': _remarksCtrl.text.trim(),
      });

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
          title: 'Pawn Loan Created Successfully',
          message: 'The pawn loan has been saved successfully.',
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
      } else {
        final message = provider.errorMessage ?? 'Unable to create loan';
        AppNotification.error(context, message);
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isSubmitting = false;
      });

      AppNotification.error(context, e.toString());
    }
  }

  void _handleBackNavigation() {
    if (_isSubmitting) return;

    if (widget.onBackNavigation != null) {
      widget.onBackNavigation!();
    } else if (widget.onBack != null) {
      widget.onBack!();
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop({
        'action': 'back',
        'customerId': _selectedCustomerId,
        'goldItemIds': _selectedGoldItemIds.toList(),
      });
    }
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

    final width = MediaQuery.of(context).size.width;
    final isMobile = width < 600;

    return SwipeBackDetector(
      enabled: isMobile,
      onSwipeBack: _handleBackNavigation,
      child: Material(
        color: AppTheme.backgroundLight,
        child: SizedBox(
          width: double.infinity,
          height: double.infinity,
          child: Column(
            children: [
              _buildHeader(isMobile),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(isMobile ? 8 : 16),
                  child: Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(isMobile ? 8 : 12),
                      border: Border.all(color: AppTheme.borderLight, width: 0.8),
                      boxShadow: const [BoxShadow(color: Color(0x05000000), blurRadius: 10, offset: Offset(0, 4))],
                    ),
                    padding: EdgeInsets.all(isMobile ? 12 : 20),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // ROW 1: CUSTOMER & LOAN AMOUNT CARDS
                          if (isMobile) ...[
                            _buildCustomerSection(),
                            const SizedBox(height: 14),
                            _buildLoanAmountSection(),
                          ] else ...[
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: _buildCustomerSection()),
                                const SizedBox(width: 16),
                                Expanded(child: _buildLoanAmountSection()),
                              ],
                            ),
                          ],

                          const SizedBox(height: 18),

                          // ROW 2: GOLD COLLATERAL TABLE SECTION
                          _buildCollateralSection(isMobile),

                          const SizedBox(height: 18),

                          // ROW 3: INTEREST & REMARKS
                          if (isMobile) ...[
                            _buildInterestSection(),
                            const SizedBox(height: 14),
                            _buildRemarksSection(),
                          ] else ...[
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: _buildInterestSection()),
                                const SizedBox(width: 16),
                                Expanded(child: _buildRemarksSection()),
                              ],
                            ),
                          ],

                          const SizedBox(height: 24),

                          // ROW 4: ACTION BUTTONS
                          _buildActionButtons(isMobile),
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

  // ============================================================
  // HEADER BANNER
  // ============================================================

  Widget _buildHeader(bool isMobile) {
    if (isMobile) return const SizedBox.shrink();

    return Container(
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
                onPressed: _handleBackNavigation,
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white24),
                ),
                child: const Icon(Icons.add_circle_outline_rounded, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Create New Pawn Loan',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'New Pawn Loan Creation',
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
              IconButton(
                tooltip: 'Close',
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ============================================================
  // CUSTOMER SECTION
  // ============================================================

  Widget _buildCustomerSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.person_outline_rounded, color: AppTheme.primaryDarkTeal, size: 18),
              const SizedBox(width: 6),
              RichText(
                text: TextSpan(
                  style: GoogleFonts.plusJakartaSans(fontSize: 13.5, fontWeight: FontWeight.w800, color: AppTheme.primaryDarkTeal),
                  children: const [
                    TextSpan(text: 'Customer '),
                    TextSpan(text: '*', style: TextStyle(color: Colors.red)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _customerSearchCtrl,
            onChanged: _searchCustomer,
            decoration: InputDecoration(
              hintText: 'Search Customer (Name / Mobile / Aadhaar)',
              hintStyle: const TextStyle(color: AppTheme.secondaryText, fontSize: 13),
              prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.secondaryTeal),
              suffixIcon: const Icon(Icons.person_search_outlined, color: AppTheme.secondaryTeal),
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
          if (_showCustomerResults) _buildCustomerResults(),
          if (_selectedCustomerId != null)
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppTheme.primaryDarkTeal.withValues(alpha: 0.3)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.check_circle, size: 16, color: AppTheme.statusActive),
                  SizedBox(width: 6),
                  Text(
                    'Customer selected',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.statusActive),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCustomerResults() {
    if (_filteredCustomers.isEmpty) {
      return Container(
        margin: const EdgeInsets.only(top: 6),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppTheme.borderLight),
        ),
        child: const Text('No matching customers found.', style: TextStyle(fontSize: 11, color: AppTheme.secondaryText)),
      );
    }

    return Container(
      margin: const EdgeInsets.only(top: 6),
      constraints: const BoxConstraints(maxHeight: 200),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.borderLight),
        boxShadow: const [BoxShadow(blurRadius: 8, color: Colors.black12)],
      ),
      child: ListView.separated(
        shrinkWrap: true,
        itemCount: _filteredCustomers.length,
        separatorBuilder: (_, __) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final customer = _filteredCustomers[index];

          return Material(
            color: Colors.transparent,
            child: ListTile(
              dense: true,
              leading: const CircleAvatar(
                radius: 14,
                backgroundColor: Color(0xFFF0FDF4),
                child: Icon(Icons.person, size: 16, color: AppTheme.primaryDarkTeal),
              ),
              title: Text(customer.name.toString(), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              subtitle: Text('${customer.customerCode} • ${customer.mobile}', style: const TextStyle(fontSize: 10, color: AppTheme.secondaryText)),
              onTap: () => _selectCustomer(customer),
            ),
          );
        },
      ),
    );
  }

  // ============================================================
  // LOAN AMOUNT SECTION
  // ============================================================

  Widget _buildLoanAmountSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.account_balance_wallet_outlined, color: AppTheme.primaryDarkTeal, size: 18),
              const SizedBox(width: 6),
              Text(
                'Loan Amount',
                style: GoogleFonts.plusJakartaSans(fontSize: 13.5, fontWeight: FontWeight.w800, color: AppTheme.primaryDarkTeal),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _principalCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Principal Loan Amount (₹) *',
              hintText: 'Enter principal loan amount',
              prefixIcon: const Icon(Icons.payments_outlined, color: AppTheme.secondaryTeal),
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
            validator: (value) {
              if (value == null || value.trim().isEmpty) return 'Principal amount is required';
              final amount = double.tryParse(value.trim());
              if (amount == null || amount <= 0) return 'Enter valid amount';
              return null;
            },
          ),
        ],
      ),
    );
  }

  // ============================================================
  // GOLD COLLATERAL TABLE SECTION
  // ============================================================

  Widget _buildCollateralSection(bool isMobile) {
    final bool allSelected = _customerAvailableGold.isNotEmpty && _selectedGoldItemIds.length == _customerAvailableGold.length;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // HEADER ROW WITH + ADD GOLD ITEM BUTTON
          isMobile
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.layers_outlined, color: AppTheme.primaryDarkTeal, size: 18),
                        const SizedBox(width: 6),
                        Expanded(
                          child: RichText(
                            text: TextSpan(
                              style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w800, color: AppTheme.primaryDarkTeal),
                              children: const [
                                TextSpan(text: 'Select Gold Collateral Items '),
                                TextSpan(text: '*', style: TextStyle(color: Colors.red)),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () {
                        if (widget.onNavigate != null) {
                          widget.onNavigate!(4); // Open Gold Inventory / Add Gold
                        } else {
                          AppNotification.info(context, 'Please add gold items from Gold Inventory tab.');
                        }
                      },
                      icon: const Icon(Icons.add, size: 15, color: AppTheme.primaryDarkTeal),
                      label: const Text('Add Gold Item'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.primaryDarkTeal,
                        side: const BorderSide(color: AppTheme.primaryDarkTeal, width: 1.2),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ],
                )
              : Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.layers_outlined, color: AppTheme.primaryDarkTeal, size: 20),
                        const SizedBox(width: 8),
                        RichText(
                          text: TextSpan(
                            style: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w800, color: AppTheme.primaryDarkTeal),
                            children: const [
                              TextSpan(text: 'Select Gold Collateral Items '),
                              TextSpan(text: '*', style: TextStyle(color: Colors.red)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    OutlinedButton.icon(
                      onPressed: () {
                        if (widget.onNavigate != null) {
                          widget.onNavigate!(4); // Open Gold Inventory / Add Gold
                        } else {
                          AppNotification.info(context, 'Please add gold items from Gold Inventory tab.');
                        }
                      },
                      icon: const Icon(Icons.add, size: 16, color: AppTheme.primaryDarkTeal),
                      label: const Text('Add Gold Item'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.primaryDarkTeal,
                        side: const BorderSide(color: AppTheme.primaryDarkTeal, width: 1.2),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                    ),
                  ],
                ),

          const SizedBox(height: 12),

          // TABLE CONTENT
          if (_isLoadingGold)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 30),
              child: Center(child: CircularProgressIndicator(color: AppTheme.primaryDarkTeal)),
            )
          else if (_customerAvailableGold.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppTheme.borderLight),
              ),
              child: Column(
                children: [
                  const Icon(Icons.diamond_outlined, size: 36, color: AppTheme.secondaryText),
                  const SizedBox(height: 8),
                  Text(
                    _selectedCustomerId == null ? 'Select a customer first to load available gold collateral.' : 'No available gold items found for this customer.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.secondaryText),
                  ),
                ],
              ),
            )
          else
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: AppTheme.borderLight),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: isMobile ? 650 : 900),
                    child: Column(
                      children: [
                        // TABLE HEADER ROW
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: const BoxDecoration(
                            color: Color(0xFFE9F7F1), // Soft mint header background
                          ),
                          child: Row(
                            children: [
                              SizedBox(
                                width: 36,
                                child: Checkbox(
                                  value: allSelected,
                                  activeColor: AppTheme.primaryDarkTeal,
                                  onChanged: (_) => _toggleSelectAllGold(),
                                ),
                              ),
                              const SizedBox(width: 40, child: Text('#', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppTheme.primaryDarkTeal))),
                              const Expanded(flex: 3, child: Text('Gold Item', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppTheme.primaryDarkTeal))),
                              const SizedBox(width: 70, child: Text('Purity', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppTheme.primaryDarkTeal))),
                              const SizedBox(width: 100, child: Text('Weight (g)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppTheme.primaryDarkTeal))),
                              const SizedBox(width: 80, child: Text('Qty', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppTheme.primaryDarkTeal))),
                              const SizedBox(width: 110, child: Text('Total Weight (g)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppTheme.primaryDarkTeal))),
                              const SizedBox(width: 60, child: Text('Actions', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppTheme.primaryDarkTeal))),
                            ],
                          ),
                        ),

                        const Divider(height: 1, color: AppTheme.borderLight),

                        // TABLE DATA ROWS
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _customerAvailableGold.length,
                          separatorBuilder: (_, __) => const Divider(height: 1, color: AppTheme.borderLight),
                          itemBuilder: (context, idx) {
                            final item = _customerAvailableGold[idx];
                            final isSelected = _selectedGoldItemIds.contains(item.id);
                            final qty = _itemQuantities[item.id] ?? 1;
                            final totalWeight = item.weight * qty;

                            return Container(
                              color: isSelected ? const Color(0xFFF0FDF4) : Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              child: Row(
                                children: [
                                  SizedBox(
                                    width: 36,
                                    child: Checkbox(
                                      value: isSelected,
                                      activeColor: AppTheme.primaryDarkTeal,
                                      onChanged: (_) => _toggleGoldSelection(item),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 40,
                                    child: Text(
                                      '${idx + 1}',
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                    ),
                                  ),
                                  Expanded(
                                    flex: 3,
                                    child: Row(
                                      children: [
                                        Container(
                                          width: 32,
                                          height: 32,
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFFFF6DA),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: const Icon(Icons.diamond_outlined, size: 18, color: Color(0xFFD97706)),
                                        ),
                                        const SizedBox(width: 10),
                                        Text(
                                          item.itemName,
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                            color: isSelected ? AppTheme.primaryDarkTeal : AppTheme.mainText,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(
                                    width: 70,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFDCFCE7),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Text(
                                        item.purity,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.primaryDarkTeal),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 100,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: isSelected ? Colors.white : const Color(0xFFF1F5F9),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(color: AppTheme.borderLight),
                                      ),
                                      child: Text(
                                        AppConstants.formatWeight(item.weight),
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 80,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(color: AppTheme.borderLight),
                                      ),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(' $qty', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                                          Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              InkWell(
                                                onTap: isSelected ? () => _updateItemQuantity(item.id, 1) : null,
                                                child: const Icon(Icons.keyboard_arrow_up, size: 14),
                                              ),
                                              InkWell(
                                                onTap: isSelected ? () => _updateItemQuantity(item.id, -1) : null,
                                                child: const Icon(Icons.keyboard_arrow_down, size: 14),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 110,
                                    child: Text(
                                      AppConstants.formatWeight(totalWeight),
                                      textAlign: TextAlign.center,
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w900,
                                        color: isSelected ? AppTheme.primaryDarkTeal : AppTheme.secondaryText,
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    width: 60,
                                    child: Center(
                                      child: IconButton(
                                        icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppTheme.statusDanger),
                                        onPressed: () {
                                          setState(() {
                                            _selectedGoldItemIds.remove(item.id);
                                            _recalculatePledgedWeight();
                                          });
                                        },
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),

          const SizedBox(height: 12),

          // SUMMARY CHIPS
          isMobile
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppTheme.borderLight),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.check_circle_outline, size: 14, color: AppTheme.secondaryText),
                          const SizedBox(width: 6),
                          Text(
                            'Selected Items: ${_selectedGoldItemIds.length}',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.mainText),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE4FAEF),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppTheme.sidebarActiveMint),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.scale_outlined, size: 14, color: AppTheme.primaryDarkTeal),
                          const SizedBox(width: 6),
                          Text(
                            'Total Pledged Weight: ${AppConstants.formatWeight(_totalPledgedWeight)}',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w900,
                              color: AppTheme.primaryDarkTeal,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                )
              : Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppTheme.borderLight),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle_outline, size: 16, color: AppTheme.secondaryText),
                          const SizedBox(width: 6),
                          Text(
                            'Selected Items: ${_selectedGoldItemIds.length}',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.mainText),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE4FAEF),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AppTheme.sidebarActiveMint),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.scale_outlined, size: 16, color: AppTheme.primaryDarkTeal),
                          const SizedBox(width: 8),
                          Text(
                            'Total Pledged Weight: ${AppConstants.formatWeight(_totalPledgedWeight)}',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w900,
                              color: AppTheme.primaryDarkTeal,
                            ),
                          ),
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
  // INTEREST SECTION
  // ============================================================

  Widget _buildInterestSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.percent_rounded, color: AppTheme.primaryDarkTeal, size: 18),
              const SizedBox(width: 6),
              Text(
                'Monthly Interest',
                style: GoogleFonts.plusJakartaSans(fontSize: 13.5, fontWeight: FontWeight.w800, color: AppTheme.primaryDarkTeal),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _monthlyRateCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Monthly Rate (%) *',
              suffixText: '% / mo',
              prefixIcon: const Icon(Icons.percent, color: AppTheme.secondaryTeal),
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
            validator: (value) {
              if (value == null || value.trim().isEmpty) return 'Monthly rate is required';
              final rate = double.tryParse(value.trim());
              if (rate == null || rate < 0) return 'Enter valid rate';
              return null;
            },
          ),
        ],
      ),
    );
  }

  // ============================================================
  // REMARKS SECTION
  // ============================================================

  Widget _buildRemarksSection() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.notes_rounded, color: AppTheme.primaryDarkTeal, size: 18),
              const SizedBox(width: 6),
              Text(
                'Remarks (Optional)',
                style: GoogleFonts.plusJakartaSans(fontSize: 13.5, fontWeight: FontWeight.w800, color: AppTheme.primaryDarkTeal),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: _remarksCtrl,
            decoration: InputDecoration(
              labelText: 'Remarks (Optional)',
              hintText: 'Enter loan remarks...',
              prefixIcon: const Icon(Icons.notes, color: AppTheme.secondaryText),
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
        ],
      ),
    );
  }

  // ============================================================
  // ACTION BUTTONS
  // ============================================================

  Widget _buildActionButtons(bool isMobile) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        OutlinedButton.icon(
          onPressed: _isSubmitting ? null : _handleBackNavigation,
          icon: const Icon(Icons.close_rounded, size: 18),
          label: const Text('Cancel'),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
        const SizedBox(width: 12),
        Container(
          decoration: BoxDecoration(
            color: AppTheme.primaryDarkTeal,
            borderRadius: BorderRadius.circular(10),
            boxShadow: const [BoxShadow(color: Color(0x22005B55), blurRadius: 8, offset: Offset(0, 3))],
          ),
          child: ElevatedButton.icon(
            onPressed: _isSubmitting ? null : _handleSubmit,
            icon: _isSubmitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.save_outlined, size: 18, color: Colors.white),
            label: Text(
              _isSubmitting ? 'Processing...' : 'Create Pawn Loan',
              style: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primaryDarkTeal,
              foregroundColor: Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ),
      ],
    );
  }
}

// lib/screens/releases/partial_release_screen.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../config/constants.dart';
import '../../config/theme.dart';
import '../../models/loan.dart';
import '../../providers/mobile_title_provider.dart';
import '../../providers/release_provider.dart';
import '../../services/api_service.dart';
import '../../widgets/a4_receipt_viewer.dart';
import '../../widgets/app_notification.dart';
import '../../widgets/success_dialog.dart';
import '../../widgets/swipe_back_detector.dart';

class PartialReleaseScreen extends StatefulWidget {
  final int? preselectedLoanId;
  final VoidCallback? onBack;
  final VoidCallback? onSuccess;
  final Function(int targetTab, {Map<String, dynamic>? initialParams})? onNavigate;

  const PartialReleaseScreen({
    super.key,
    this.preselectedLoanId,
    this.onBack,
    this.onSuccess,
    this.onNavigate,
  });

  @override
  State<PartialReleaseScreen> createState() => _PartialReleaseScreenState();
}

class _PartialReleaseScreenState extends State<PartialReleaseScreen> {
  final _formKey = GlobalKey<FormState>();
  Map<String, dynamic>? _activeReceiptData;

  int? _selectedLoanId;
  final TextEditingController _paymentAmountCtrl = TextEditingController(text: '0.00');
  final TextEditingController _remarksCtrl = TextEditingController();
  final TextEditingController _loanSearchCtrl = TextEditingController();

  String _paymentMode = 'CASH';
  List<Loan> _activeLoans = [];
  List<Loan> _filteredLoans = [];

  bool _showLoanResults = false;
  List<LoanCollateralItem> _pledgedItems = [];
  final Set<int> _selectedItemIdsToRelease = {};
  double _releasedWeightSum = 0.0;

  bool _isLoading = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();

    _selectedLoanId = widget.preselectedLoanId;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<MobileTitleProvider>().setTitle('Releases');
      }
      _fetchActiveLoans();
    });
  }

  @override
  void dispose() {
    _paymentAmountCtrl.dispose();
    _remarksCtrl.dispose();
    _loanSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchActiveLoans() async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final loans = await ApiService.getLoans(status: 'ACTIVE');

      if (!mounted) return;

      setState(() {
        _activeLoans = loans;
        _filteredLoans = loans;
        _isLoading = false;
      });

      if (_selectedLoanId != null) {
        final match = _activeLoans.where((l) => l.id == _selectedLoanId).toList();

        if (match.isNotEmpty) {
          final loan = match.first;
          _loanSearchCtrl.text = "${loan.loanNo} - ${loan.customerName}";
          await _loadCollateralForLoan(_selectedLoanId!);
        }
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      AppNotification.error(context, 'Failed to load active loans: $e');
    }
  }

  void _searchLoan(String value) {
    setState(() {
      if (value.trim().isEmpty) {
        _filteredLoans = _activeLoans;
        _showLoanResults = false;
        return;
      }

      final search = value.toLowerCase();

      _filteredLoans = _activeLoans.where((loan) {
        return loan.loanNo.toString().toLowerCase().contains(search) ||
            loan.customerName.toString().toLowerCase().contains(search);
      }).toList();

      _showLoanResults = true;
    });
  }

  void _selectLoan(Loan loan) {
    setState(() {
      _selectedLoanId = loan.id;
      _loanSearchCtrl.text = "${loan.loanNo} - ${loan.customerName}";
      _showLoanResults = false;
    });

    _loadCollateralForLoan(loan.id);
  }

  Future<void> _loadCollateralForLoan(int loanId) async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _selectedItemIdsToRelease.clear();
      _releasedWeightSum = 0.0;
      _pledgedItems = [];
    });

    try {
      final res = await ApiService.getLoanDetails(loanId);
      final rawCol = res['collateral'] as List? ?? [];
      final allItems = rawCol.map((c) => LoanCollateralItem.fromJson(c)).toList();

      if (!mounted) return;

      setState(() {
        _pledgedItems = allItems.where((i) => i.collateralStatus == 'PLEDGED').toList();
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      AppNotification.error(context, 'Failed to load collateral: $e');
    }
  }

  void _toggleItemSelection(LoanCollateralItem item) {
    setState(() {
      if (_selectedItemIdsToRelease.contains(item.goldItemId)) {
        _selectedItemIdsToRelease.remove(item.goldItemId);
        _releasedWeightSum -= item.pledgedWeight;
      } else {
        _selectedItemIdsToRelease.add(item.goldItemId);
        _releasedWeightSum += item.pledgedWeight;
      }

      if (_releasedWeightSum < 0) {
        _releasedWeightSum = 0;
      }
    });
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedLoanId == null) {
      AppNotification.validation(
        context,
        'Please select a loan before releasing collateral items.',
      );
      return;
    }

    if (_selectedItemIdsToRelease.isEmpty) {
      AppNotification.validation(
        context,
        'Select at least one gold item to release.',
      );
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final provider = context.read<ReleaseProvider>();
      final payment = double.tryParse(_paymentAmountCtrl.text.trim()) ?? 0.0;

      final res = await provider.processPartialRelease({
        'loan_id': _selectedLoanId,
        'gold_item_ids': _selectedItemIdsToRelease.toList(),
        'payment_amount': payment,
        'payment_mode': _paymentMode,
        'remarks': _remarksCtrl.text.trim(),
      });

      if (!mounted) return;

      setState(() {
        _isSubmitting = false;
      });

      if (res != null && res['success'] == true) {
        final receipt = res['data']?['receipt'] ?? res['receipt'];

        SuccessDialog.show(
          context: context,
          title: 'Partial Release Successful',
          message: 'Partial release transaction has been processed successfully.',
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
      } else if (provider.errorMessage != null) {
        final err = provider.errorMessage!;
        if (err.toLowerCase().contains('already') || err.toLowerCase().contains('released')) {
          AppNotification.warning(
            context,
            'This gold collateral item has already been released.',
            title: 'Collateral Already Released',
          );
        } else {
          AppNotification.error(context, err);
        }
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isSubmitting = false;
      });

      AppNotification.error(context, e.toString());
    }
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
              // HEADER BANNER
              if (!isMobile) _buildHeader(isMobile),

              // BODY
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
                          // 1. SEARCH LOAN DROPDOWN / FIELD
                          _buildLoanSearchSection(),

                          const SizedBox(height: 18),

                          // 2. PLEDGED GOLD ITEMS TO RELEASE SECTION
                          _buildCollateralSection(isMobile),

                          const SizedBox(height: 18),

                          // 3. PAYMENT REFUNDABLE & WEIGHT TO RELEASE SUMMARY PANELS
                          _buildSummaryPanels(isMobile),

                          const SizedBox(height: 16),

                          // 4. PAYMENT MODE & REMARKS
                          _buildPaymentAndRemarksSection(isMobile),

                          const SizedBox(height: 24),

                          // 5. ACTION BUTTONS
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
                child: const Icon(Icons.lock_reset_rounded, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Process Partial Gold Release',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    const Text(
                      'Release pledged gold items partially',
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
  // LOAN SEARCH SECTION
  // ============================================================

  Widget _buildLoanSearchSection() {
    if (_isLoading && _activeLoans.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 18),
        child: Center(
          child: CircularProgressIndicator(color: AppTheme.primaryDarkTeal),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _loanSearchCtrl,
          onChanged: _searchLoan,
          decoration: InputDecoration(
            hintText: 'Search Loan Account *',
            hintStyle: const TextStyle(color: AppTheme.secondaryText, fontSize: 13.5),
            prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.secondaryTeal),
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
        if (_showLoanResults)
          Container(
            margin: const EdgeInsets.only(top: 6),
            constraints: const BoxConstraints(maxHeight: 200),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppTheme.borderLight),
              boxShadow: const [BoxShadow(blurRadius: 8, color: Colors.black12)],
            ),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: _filteredLoans.length,
              separatorBuilder: (_, __) => const Divider(height: 1, color: AppTheme.borderLight),
              itemBuilder: (context, index) {
                final loan = _filteredLoans[index];

                return Material(
                  color: Colors.transparent,
                  child: ListTile(
                    dense: true,
                    leading: const CircleAvatar(
                      radius: 14,
                      backgroundColor: Color(0xFFF0FDF4),
                      child: Icon(Icons.receipt_long, size: 16, color: AppTheme.primaryDarkTeal),
                    ),
                    title: Text(loan.loanNo, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5)),
                    subtitle: Text(
                      '${loan.customerName} • Created: ${loan.displayCreationDate} • ${AppConstants.formatCurrency(loan.remainingBalance)}',
                      style: const TextStyle(fontSize: 10.5, color: AppTheme.secondaryText),
                    ),
                    onTap: () => _selectLoan(loan),
                  ),
                );
              },
            ),
          ),
      ],
    );
  }

  // ============================================================
  // PLEDGED GOLD ITEMS TO RELEASE SECTION
  // ============================================================

  Widget _buildCollateralSection(bool isMobile) {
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
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFFDCFCE7),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.diamond_outlined, color: AppTheme.primaryDarkTeal, size: 18),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: RichText(
                  text: TextSpan(
                    style: GoogleFonts.plusJakartaSans(fontSize: 13.5, fontWeight: FontWeight.w800, color: AppTheme.primaryDarkTeal),
                    children: const [
                      TextSpan(text: 'Select Pledged Gold Items to Release '),
                      TextSpan(text: '*', style: TextStyle(color: Colors.red)),
                    ],
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          if (_isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 30),
              child: Center(child: CircularProgressIndicator(color: AppTheme.primaryDarkTeal)),
            )
          else if (_pledgedItems.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 20),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppTheme.borderLight),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: const BoxDecoration(
                      color: Color(0xFFDCFCE7),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.diamond_outlined,
                      size: 40,
                      color: AppTheme.primaryDarkTeal,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'No pledged collateral items found under this loan',
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.primaryDarkTeal,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Please select a loan account to view pledged items',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppTheme.secondaryText,
                    ),
                  ),
                ],
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _pledgedItems.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, idx) {
                final item = _pledgedItems[idx];
                final isSelected = _selectedItemIdsToRelease.contains(item.goldItemId);

                return InkWell(
                  onTap: () => _toggleItemSelection(item),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isSelected ? const Color(0xFFF0FDF4) : Colors.white,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected ? AppTheme.primaryDarkTeal : AppTheme.borderLight,
                        width: isSelected ? 1.4 : 0.8,
                      ),
                    ),
                    child: Row(
                      children: [
                        Checkbox(
                          value: isSelected,
                          activeColor: AppTheme.primaryDarkTeal,
                          onChanged: (_) => _toggleItemSelection(item),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${item.itemName} (${item.purity})',
                                style: GoogleFonts.plusJakartaSans(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                  color: isSelected ? AppTheme.primaryDarkTeal : AppTheme.mainText,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Pledged Weight: ${AppConstants.formatWeight(item.pledgedWeight)}',
                                style: const TextStyle(fontSize: 11, color: AppTheme.secondaryText),
                              ),
                            ],
                          ),
                        ),
                        if (isSelected)
                          const Text(
                            'TO RELEASE',
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppTheme.primaryDarkTeal),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  // ============================================================
  // SUMMARY PANELS (PAYMENT REFUNDABLE & WEIGHT TO RELEASE)
  // ============================================================

  Widget _buildSummaryPanels(bool isMobile) {
    final paymentCard = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFE9F7F1), // Soft mint green
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD6EEE3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.scale_rounded, color: AppTheme.primaryDarkTeal, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Payment Refundable (₹)',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.primaryDarkTeal),
                ),
                const SizedBox(height: 2),
                Text(
                  AppConstants.formatCurrency(double.tryParse(_paymentAmountCtrl.text.trim()) ?? 0.0),
                  style: GoogleFonts.plusJakartaSans(fontSize: 16, fontWeight: FontWeight.w900, color: AppTheme.primaryDarkTeal),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    final weightCard = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFE9F7F1), // Soft mint green
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD6EEE3)),
      ),
      child: Row(
        children: [
          const Icon(Icons.balance_rounded, color: AppTheme.primaryDarkTeal, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Weight to Release (Grams)',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.primaryDarkTeal),
                ),
                const SizedBox(height: 2),
                Text(
                  AppConstants.formatWeight(_releasedWeightSum),
                  style: GoogleFonts.plusJakartaSans(fontSize: 16, fontWeight: FontWeight.w900, color: AppTheme.primaryDarkTeal),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (isMobile) {
      return Column(
        children: [
          paymentCard,
          const SizedBox(height: 10),
          weightCard,
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: paymentCard),
        const SizedBox(width: 14),
        Expanded(child: weightCard),
      ],
    );
  }

  // ============================================================
  // PAYMENT MODE & REMARKS
  // ============================================================

  Widget _buildPaymentAndRemarksSection(bool isMobile) {
    final paymentModeField = DropdownButtonFormField<String>(
      initialValue: _paymentMode,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: 'Payment Mode *',
        prefixIcon: const Icon(Icons.credit_card_outlined, color: AppTheme.secondaryTeal),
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
      items: ['CASH', 'BANK_TRANSFER', 'UPI', 'CHEQUE'].map((mode) {
        return DropdownMenuItem<String>(
          value: mode,
          child: Text(mode.replaceAll('_', ' '), style: const TextStyle(fontWeight: FontWeight.w600)),
        );
      }).toList(),
      onChanged: (val) {
        setState(() {
          _paymentMode = val ?? 'CASH';
        });
      },
    );

    final remarksField = TextFormField(
      controller: _remarksCtrl,
      decoration: InputDecoration(
        labelText: 'Release Remarks (Optional)',
        hintText: 'Enter remarks (optional)',
        prefixIcon: const Icon(Icons.notes_rounded, color: AppTheme.secondaryText),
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
    );

    if (isMobile) {
      return Column(
        children: [
          paymentModeField,
          const SizedBox(height: 14),
          remarksField,
        ],
      );
    }

    return Row(
      children: [
        Expanded(child: paymentModeField),
        const SizedBox(width: 14),
        Expanded(child: remarksField),
      ],
    );
  }

  // ============================================================
  // ACTION BUTTONS
  // ============================================================

  Widget _buildActionButtons(bool isMobile) {
    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
                  : const Icon(Icons.print_outlined, size: 18, color: Colors.white),
              label: Text(
                _isSubmitting ? 'Processing...' : 'Confirm Release & Print',
                style: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w800, color: Colors.white),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.primaryDarkTeal,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _isSubmitting ? null : _handleCancel,
            icon: const Icon(Icons.close_rounded, size: 18),
            label: const Text('Cancel'),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        OutlinedButton.icon(
          onPressed: _isSubmitting ? null : _handleCancel,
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
                : const Icon(Icons.print_outlined, size: 18, color: Colors.white),
            label: Text(
              _isSubmitting ? 'Processing...' : 'Confirm Release & Print',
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

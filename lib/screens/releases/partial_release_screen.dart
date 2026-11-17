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
  State<PartialReleaseScreen> createState() =>
      _PartialReleaseScreenState();
}

class _PartialReleaseScreenState
    extends State<PartialReleaseScreen> {
  final _formKey = GlobalKey<FormState>();
  Map<String, dynamic>? _activeReceiptData;

  int? _selectedLoanId;

  final _paymentAmountCtrl =
      TextEditingController(text: '0.00');

  final _remarksCtrl =
      TextEditingController();

  String _paymentMode = 'CASH';

  List<Loan> _activeLoans = [];

  List<Loan> _filteredLoans = [];

  final TextEditingController _loanSearchCtrl =
      TextEditingController();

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
      final loans =
          await ApiService.getLoans(status: 'ACTIVE');

      if (!mounted) return;

      setState(() {
        _activeLoans = loans;
        _filteredLoans = loans;
        _isLoading = false;
      });

      if (_selectedLoanId != null) {
        final match = _activeLoans
            .where((l) => l.id == _selectedLoanId)
            .toList();

        if (match.isNotEmpty) {
          setState(() {
          });

          await _loadCollateralForLoan(
            _selectedLoanId!,
          );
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

      if(value.trim().isEmpty){

        _filteredLoans = _activeLoans;
        _showLoanResults = false;

        return;
      }


      final search =
          value.toLowerCase();


      _filteredLoans =
          _activeLoans.where((loan){

            return loan.loanNo
                .toString()
                .toLowerCase()
                .contains(search)
                ||
                loan.customerName
                .toString()
                .toLowerCase()
                .contains(search);

          }).toList();


      _showLoanResults = true;

    });

  }



  void _selectLoan(Loan loan){

    setState(() {

      _selectedLoanId = loan.id;


      _loanSearchCtrl.text =
          "${loan.loanNo} - ${loan.customerName}";

      _showLoanResults = false;

    });


    _loadCollateralForLoan(loan.id);

  }



  Future<void> _loadCollateralForLoan(
      int loanId) async {
    if (!mounted) return;

    setState(() {
      _isLoading = true;
      _selectedItemIdsToRelease.clear();
      _releasedWeightSum = 0.0;
      _pledgedItems = [];
    });

    try {
      final res =
          await ApiService.getLoanDetails(loanId);

      final rawCol =
          res['collateral'] as List? ?? [];

      final allItems = rawCol
          .map(
            (c) => LoanCollateralItem.fromJson(c),
          )
          .toList();

      if (!mounted) return;

      setState(() {
        _pledgedItems = allItems
            .where(
              (i) =>
                  i.collateralStatus == 'PLEDGED',
            )
            .toList();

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

  void _toggleItemSelection(
      LoanCollateralItem item) {
    setState(() {
      if (_selectedItemIdsToRelease
          .contains(item.goldItemId)) {
        _selectedItemIdsToRelease
            .remove(item.goldItemId);

        _releasedWeightSum -=
            item.pledgedWeight;
      } else {
        _selectedItemIdsToRelease
            .add(item.goldItemId);

        _releasedWeightSum +=
            item.pledgedWeight;
      }

      if (_releasedWeightSum < 0) {
        _releasedWeightSum = 0;
      }
    });
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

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
      final provider =
          context.read<ReleaseProvider>();

      final payment =
          double.tryParse(
                _paymentAmountCtrl.text.trim(),
              ) ??
              0.0;

      final res =
          await provider.processPartialRelease({
        'loan_id': _selectedLoanId,
        'gold_item_ids':
            _selectedItemIdsToRelease.toList(),
        'payment_amount': payment,
        'payment_mode': _paymentMode,
        'remarks':
            _remarksCtrl.text.trim(),
      });

      if (!mounted) return;

      setState(() {
        _isSubmitting = false;
      });

      if (res != null &&
          res['success'] == true) {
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


  Widget _buildLoanDropdown() {

    if (_isLoading && _activeLoans.isEmpty) {

      return const Center(

        child: Padding(

          padding: EdgeInsets.all(16),

          child: CircularProgressIndicator(

            color: AppTheme.goldPrimary,

          ),

        ),

      );

    }


    return Column(

      crossAxisAlignment:
          CrossAxisAlignment.stretch,

      children: [


        TextField(

          controller:
              _loanSearchCtrl,


          decoration:
              const InputDecoration(

                labelText:
                    'Search Loan Account *',

                hintText:
                    'Loan Number / Customer Name',

                prefixIcon:
                    Icon(

                      Icons.search,

                      color:
                          AppTheme.goldDark,

                    ),

              ),


          onChanged:
              _searchLoan,


        ),



        if(_showLoanResults)

        Container(

          margin:
              const EdgeInsets.only(top:5),


          constraints:
              const BoxConstraints(
                maxHeight:180,
              ),


          decoration:
              BoxDecoration(

                color:
                    Colors.white,

                border:
                    Border.all(
                      color:
                          AppTheme.silverBorder,
                    ),

                borderRadius:
                    BorderRadius.circular(8),

              ),



          child:

          ListView.builder(

            itemCount:
                _filteredLoans.length,


            itemBuilder:
                (context,index){

              final loan =
                  _filteredLoans[index];


              return Material(
                color: Colors.transparent,
                child: ListTile(

                  dense:true,


                  title:
                      Text(loan.loanNo),


                  subtitle: Text(
                    '${loan.customerName} | Created: ${loan.displayCreationDate} | ${AppConstants.formatCurrency(loan.remainingBalance)}',
                  ),


                  onTap:
                      () => _selectLoan(loan),


                ),
              );


            },

          ),

        ),


      ],

    );

  }



  Widget _buildCollateralList() {
    final isMobile = MediaQuery.of(context).size.width < 600;

    return Container(
      constraints: BoxConstraints(
        maxHeight: _pledgedItems.isEmpty
            ? (isMobile ? 70 : 100)
            : (isMobile ? 130 : 200),
      ),
      padding: EdgeInsets.all(isMobile ? 4 : 6),
      decoration: BoxDecoration(
        color: AppTheme.silverLight,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: AppTheme.silverBorder,
        ),
      ),
      child: _pledgedItems.isEmpty
          ? Center(
              child: Padding(
                padding: EdgeInsets.all(isMobile ? 8 : 18),
                child: Text(
                  'No pledged collateral items found under this loan',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: isMobile ? 11 : 12,
                    color: AppTheme.silverDark,
                  ),
                ),
              ),
            )
          : ListView.builder(
              shrinkWrap: true,
              itemCount: _pledgedItems.length,
              itemBuilder: (
                context,
                index,
              ) {
                final item =
                    _pledgedItems[index];

                final isSelected =
                    _selectedItemIdsToRelease
                        .contains(
                  item.goldItemId,
                );

                return CheckboxListTile(
                  dense: true,
                  contentPadding:
                      const EdgeInsets.symmetric(
                    horizontal: 4,
                  ),
                  title: Text(
                    '${item.itemName} '
                    '(${item.purity})',
                    maxLines: 1,
                    overflow:
                        TextOverflow.ellipsis,
                    style:
                        const TextStyle(
                      fontWeight:
                          FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                  subtitle: Text(
                    'Weight: '
                    '${AppConstants.formatWeight(item.pledgedWeight)}',
                    maxLines: 1,
                    overflow:
                        TextOverflow.ellipsis,
                  ),
                  value: isSelected,
                  activeColor:
                      AppTheme.goldDark,
                  onChanged: (_) =>
                      _toggleItemSelection(
                    item,
                  ),
                );
              },
            ),
    );
  }

  Widget _buildPaymentAndRemarks(
      bool isMobile) {
    final paymentField =
        TextFormField(
      controller: _paymentAmountCtrl,
      keyboardType:
          const TextInputType.numberWithOptions(
        decimal: true,
      ),
      decoration: const InputDecoration(
        labelText:
            'Payment Received For Release (₹)',
        hintText:
            'e.g. 20000 (0.00 if no payment)',
        prefixIcon: Icon(
          Icons.currency_rupee,
          color: AppTheme.goldDark,
        ),
      ),
    );

    final paymentModeField =
        DropdownButtonFormField<String>(
      initialValue: _paymentMode,
      isExpanded: true,
      decoration: const InputDecoration(
        labelText: 'Payment Mode',
        prefixIcon: Icon(
          Icons.account_balance,
          color: AppTheme.silverDark,
        ),
      ),
      items: [
        'CASH',
        'BANK_TRANSFER',
        'UPI',
        'CHEQUE',
      ].map((mode) {
        return DropdownMenuItem<String>(
          value: mode,
          child: Text(
            mode.replaceAll('_', ' '),
            overflow:
                TextOverflow.ellipsis,
          ),
        );
      }).toList(),
      onChanged: (val) {
        setState(() {
          _paymentMode =
              val ?? 'CASH';
        });
      },
    );

    final remarksField =
        TextFormField(
      controller: _remarksCtrl,
      maxLines: isMobile ? 3 : 1,
      decoration:
          const InputDecoration(
        labelText:
            'Release Remarks (Optional)',
        prefixIcon: Icon(
          Icons.notes,
          color: AppTheme.silverDark,
        ),
      ),
    );

    return Column(
      crossAxisAlignment:
          CrossAxisAlignment.stretch,
      children: [
        paymentField,
        const SizedBox(height: 16),
        if (isMobile) ...[
          paymentModeField,
          const SizedBox(height: 16),
          remarksField,
        ] else
          Row(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Expanded(
                child: paymentModeField,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: remarksField,
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildActionButtons(
      bool isMobile) {
    final cancelButton =
        OutlinedButton(
      onPressed: _isSubmitting
          ? null
          : () =>
              Navigator.of(context).pop(),
      child: const Text('Cancel'),
    );

    final confirmButton =
        ElevatedButton(
      onPressed:
          _isSubmitting
              ? null
              : _handleSubmit,
      style:
          ElevatedButton.styleFrom(
        backgroundColor:
            AppTheme.goldPrimary,
        foregroundColor:
            AppTheme.darkNavy,
        padding:
            const EdgeInsets.symmetric(
          horizontal: 20,
          vertical: 14,
        ),
      ),
      child: _isSubmitting
          ? const SizedBox(
              height: 20,
              width: 20,
              child:
                  CircularProgressIndicator(
                color:
                    AppTheme.darkNavy,
                strokeWidth: 2,
              ),
            )
          : const Text(
              'CONFIRM RELEASE & PRINT',
              textAlign:
                  TextAlign.center,
              style: TextStyle(
                fontWeight:
                    FontWeight.bold,
              ),
            ),
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment:
            CrossAxisAlignment.stretch,
        children: [
          confirmButton,
          const SizedBox(height: 10),
          cancelButton,
        ],
      );
    }

    return Row(
      mainAxisAlignment:
          MainAxisAlignment.end,
      children: [
        cancelButton,
        const SizedBox(width: 12),
        confirmButton,
      ],
    );
  }

  void _handleCancel() {
    if (_isSubmitting) return;
    if (widget.onBack != null) {
      widget.onBack!();
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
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
            // HEADER
            if (!isMobile)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 16,
                ),
                decoration: const BoxDecoration(
                  color: AppTheme.darkNavy,
                ),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Back',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 36,
                        minHeight: 36,
                      ),
                      icon: const Icon(
                        Icons.arrow_back,
                        color: Colors.white,
                      ),
                      onPressed: _handleCancel,
                    ),
                    const SizedBox(width: 6),
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppTheme.goldPrimary.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(9),
                      ),
                      child: const Icon(
                        Icons.lock_open,
                        color: AppTheme.goldPrimary,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Process Partial Gold Release',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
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
                        const SizedBox(height: 2),

                        // LOAN
                        _buildLoanDropdown(),

                        SizedBox(height: isMobile ? 8 : 18),

                        // TITLE
                        Text(
                          'Select Pledged Gold Items to Release *',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppTheme.darkNavy,
                          ),
                        ),

                        const SizedBox(height: 5),

                        // COLLATERAL
                        _buildCollateralList(),

                        const SizedBox(height: 5),

                        // SUMMARY
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          runSpacing: 6,
                          children: [
                            Text(
                              'Selected for Release: ${_selectedItemIdsToRelease.length} items',
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppTheme.silverDark,
                              ),
                            ),
                            Text(
                              'Weight to Release: ${AppConstants.formatWeight(_releasedWeightSum)}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.goldDark,
                              ),
                            ),
                          ],
                        ),

                        SizedBox(height: isMobile ? 8 : 18),

                        // PAYMENT + REMARKS
                        _buildPaymentAndRemarks(
                          isMobile,
                        ),

                        SizedBox(height: isMobile ? 10 : 24),

                        // BUTTONS
                        _buildActionButtons(
                          isMobile,
                        ),

                        SizedBox(height: isMobile ? 4 : 4),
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
// lib/screens/customers/new_customer_screen.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../config/constants.dart';
import '../../config/theme.dart';
import '../../models/customer.dart';
import '../../models/gold_item.dart';
import '../../providers/customer_provider.dart';
import '../../providers/mobile_title_provider.dart';
import '../../services/api_service.dart';
import '../../services/pdf_receipt_service.dart';
import '../../widgets/a4_receipt_viewer.dart';
import '../../widgets/app_notification.dart';
import '../../widgets/image_picker_widget.dart';
import '../../widgets/swipe_back_detector.dart';

class NewCustomerScreen extends StatefulWidget {
  final VoidCallback? onBack;
  final VoidCallback? onSuccess;
  final void Function(dynamic newCustomer)? onSuccessNext;
  final void Function(int customerId, bool autoOpenAddGold)? onCustomerCreated;

  const NewCustomerScreen({
    super.key,
    this.onBack,
    this.onSuccess,
    this.onSuccessNext,
    this.onCustomerCreated,
  });

  @override
  State<NewCustomerScreen> createState() => _NewCustomerScreenState();
}

class _NewCustomerScreenState extends State<NewCustomerScreen> {
  int _currentStep = 1; // Step 1: Personal, Step 2: Gold, Step 3: Loan, Step 4: Receipt

  // Step 1: Customer Form
  final _step1FormKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _mobileCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _aadhaarCtrl = TextEditingController();
  final _panCtrl = TextEditingController();
  String _uploadedPhotoUrl = '';
  Customer? _createdCustomer;

  // Step 2: Gold Items Form
  final _goldItemNameCtrl = TextEditingController();
  final _goldWeightCtrl = TextEditingController();
  final _goldRemarksCtrl = TextEditingController();
  String _goldPurity = '22K';
  String _goldPhotoUrl = '';
  final List<Map<String, dynamic>> _addedGoldItems = [];

  // Step 3: Pawn Loan Form
  final _principalCtrl = TextEditingController();
  final _interestRateCtrl = TextEditingController(text: '2.0');
  String _interestType = 'MONTHLY_SIMPLE';
  int? _createdLoanId;

  // Step 4: Receipt Data
  Map<String, dynamic>? _generatedReceiptData;

  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<MobileTitleProvider>().setTitle('Register New Customer');
      }
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _mobileCtrl.dispose();
    _addressCtrl.dispose();
    _aadhaarCtrl.dispose();
    _panCtrl.dispose();

    _goldItemNameCtrl.dispose();
    _goldWeightCtrl.dispose();
    _goldRemarksCtrl.dispose();

    _principalCtrl.dispose();
    _interestRateCtrl.dispose();
    super.dispose();
  }

  void _handleCancel() {
    if (widget.onBack != null) {
      widget.onBack!();
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  // ============================================================
  // STEP 1: CREATE CUSTOMER
  // ============================================================

  Future<void> _submitStep1() async {
    if (!_step1FormKey.currentState!.validate()) return;

    if (_createdCustomer != null) {
      setState(() => _currentStep = 2);
      return;
    }

    setState(() => _isSubmitting = true);

    final provider = context.read<CustomerProvider>();
    final newCust = await provider.createCustomer({
      'name': _nameCtrl.text.trim(),
      'mobile': _mobileCtrl.text.trim(),
      'address': _addressCtrl.text.trim(),
      'aadhaar_number': _aadhaarCtrl.text.trim(),
      'pan_number': _panCtrl.text.trim(),
      'photo_url': _uploadedPhotoUrl,
    });

    setState(() => _isSubmitting = false);

    if (newCust != null && mounted) {
      _createdCustomer = newCust;
      AppNotification.success(context, 'Customer "${newCust.name}" registered successfully.');
      setState(() => _currentStep = 2);
    } else if (provider.errorMessage != null && mounted) {
      final err = provider.errorMessage!;
      if (err.toLowerCase().contains('mobile') ||
          err.toLowerCase().contains('already') ||
          err.toLowerCase().contains('registered') ||
          err.toLowerCase().contains('exists')) {
        AppNotification.duplicate(
          context,
          'This mobile number is already registered. Please search for the existing customer.',
          title: 'Customer Already Exists',
        );
      } else {
        AppNotification.error(context, err);
      }
    }
  }

  // ============================================================
  // STEP 2: ADD GOLD ITEM
  // ============================================================

  void _addGoldItemToList() {
    final name = _goldItemNameCtrl.text.trim();
    final weight = double.tryParse(_goldWeightCtrl.text.trim()) ?? 0.0;

    if (name.isEmpty) {
      AppNotification.error(context, 'Gold item name is required.');
      return;
    }
    if (weight <= 0) {
      AppNotification.error(context, 'Please enter a valid net weight in grams.');
      return;
    }

    setState(() {
      _addedGoldItems.add({
        'item_name': name,
        'purity': _goldPurity,
        'weight': weight,
        'remarks': _goldRemarksCtrl.text.trim(),
        'photo_url': _goldPhotoUrl,
      });

      _goldItemNameCtrl.clear();
      _goldWeightCtrl.clear();
      _goldRemarksCtrl.clear();
      _goldPhotoUrl = '';
    });

    AppNotification.success(context, 'Gold item "$name" ($weight g) added to collateral list.');
  }

  Future<void> _submitStep2() async {
    if (_createdCustomer == null) return;

    if (_addedGoldItems.isEmpty) {
      // Auto try adding if user typed in text field without clicking add
      if (_goldItemNameCtrl.text.trim().isNotEmpty && _goldWeightCtrl.text.trim().isNotEmpty) {
        _addGoldItemToList();
      }
    }

    if (_addedGoldItems.isEmpty) {
      AppNotification.error(context, 'Please add at least one gold item as collateral before proceeding.');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final List<int> savedGoldIds = [];
      for (final item in _addedGoldItems) {
        final res = await ApiService.addGoldItem({
          'customer_id': _createdCustomer!.id,
          'item_name': item['item_name'],
          'purity': item['purity'],
          'weight': item['weight'],
          'remarks': item['remarks'],
          'photo_url': item['photo_url'],
        });
        final int id = res.id;
        if (id > 0) savedGoldIds.add(id);
      }

      setState(() => _isSubmitting = false);

      if (mounted) {
        AppNotification.success(context, 'Saved ${savedGoldIds.length} gold item(s) to vault collateral.');
        setState(() => _currentStep = 3);
      }
    } catch (e) {
      setState(() => _isSubmitting = false);
      if (mounted) AppNotification.error(context, 'Failed to save gold items: $e');
    }
  }

  // ============================================================
  // STEP 3: CREATE PAWN LOAN
  // ============================================================

  Future<void> _submitStep3() async {
    if (_createdCustomer == null) return;

    final principal = double.tryParse(_principalCtrl.text.trim()) ?? 0.0;
    final interestRate = double.tryParse(_interestRateCtrl.text.trim()) ?? 2.0;

    if (principal <= 0) {
      AppNotification.error(context, 'Please enter a valid principal loan amount.');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      // Fetch customer's available gold items to link to loan
      final availableGold = await ApiService.getGoldItems(
        customerId: _createdCustomer!.id,
        status: 'AVAILABLE',
      );

      final List<int> goldIdsToPledge = availableGold.map((g) => g.id).toList();

      final res = await ApiService.createNewLoan({
        'customer_id': _createdCustomer!.id,
        'principal_amount': principal,
        'monthly_interest_rate': interestRate,
        'interest_type': _interestType,
        'gold_item_ids': goldIdsToPledge,
      });

      final loanData = res['data'] ?? res;
      final int loanId = int.tryParse(loanData['id']?.toString() ?? loanData['loan_id']?.toString() ?? '0') ?? 0;
      _createdLoanId = loanId;

      // Retrieve official A4 receipt
      final receipt = await ApiService.getReceipt(loanId: loanId, type: 'LOAN');
      _generatedReceiptData = receipt.rawData;

      setState(() => _isSubmitting = false);

      if (mounted) {
        AppNotification.success(context, 'Pawn loan contract created successfully.');
        setState(() => _currentStep = 4);
      }
    } catch (e) {
      setState(() => _isSubmitting = false);
      if (mounted) AppNotification.error(context, 'Failed to create pawn loan: $e');
    }
  }

  void _completeWorkflow() {
    if (_createdCustomer != null) {
      if (widget.onCustomerCreated != null) {
        widget.onCustomerCreated!(_createdCustomer!.id, false);
      } else if (widget.onSuccess != null) {
        widget.onSuccess!();
      } else if (widget.onBack != null) {
        widget.onBack!();
      } else {
        _handleCancel();
      }
    } else {
      _handleCancel();
    }
  }

  // ============================================================
  // BUILD MAIN
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isMobile = width < 600;
    final isTablet = width >= 600 && width < 1100;

    return SwipeBackDetector(
      enabled: isMobile,
      onSwipeBack: _handleCancel,
      child: Scaffold(
        backgroundColor: AppTheme.backgroundLight,
        body: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? 8 : 16,
            vertical: isMobile ? 8 : 10,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1400),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. BANNER HEADER
                  _buildHeaderBanner(isMobile),

                  const SizedBox(height: 8),

                  // 2. 4-STEP WIZARD STEPPER BAR
                  _buildStepperBar(isMobile: isMobile, isTablet: isTablet),

                  const SizedBox(height: 10),

                  // 3. STEP CONTENT
                  if (_currentStep == 1)
                    _buildStep1Personal(isMobile: isMobile, isTablet: isTablet)
                  else if (_currentStep == 2)
                    _buildStep2GoldCollateral(isMobile: isMobile)
                  else if (_currentStep == 3)
                    _buildStep3PawnLoan(isMobile: isMobile)
                  else if (_currentStep == 4)
                    _buildStep4ReceiptPreview(isMobile: isMobile),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ============================================================
  // WIZARD BANNER HEADER
  // ============================================================

  Widget _buildHeaderBanner(bool isMobile) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 14, vertical: isMobile ? 8 : 10),
      decoration: BoxDecoration(
        color: AppTheme.darkNavy,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.goldPrimary, width: 1.2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x15000000),
            blurRadius: 10,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: AppTheme.goldPrimary.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppTheme.goldPrimary.withValues(alpha: 0.4)),
            ),
            child: const Icon(Icons.person_add_alt_1_rounded, size: 20, color: AppTheme.goldPrimary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Register New Customer & Pawn Loan',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: isMobile ? 14 : 15.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Create customer profile, attach gold collateral, grant loan & generate A4 receipt in 4 structured steps',
                  style: TextStyle(
                    fontSize: isMobile ? 10.5 : 11.5,
                    color: Colors.white70,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (!isMobile)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppTheme.goldPrimary,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                'STEP $_currentStep OF 4',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  color: AppTheme.darkNavy,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ============================================================
  // STEPPER NAVIGATION BAR (4 STEPPER CARDS)
  // ============================================================

  Widget _buildStepperBar({required bool isMobile, required bool isTablet}) {
    if (isMobile) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: AppTheme.cardDecoration(hasShadow: false),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Step $_currentStep of 4: ${_getStepTitle(_currentStep)}',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.bold,
                fontSize: 12.5,
                color: AppTheme.darkNavy,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppTheme.goldLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$_currentStep/4',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: AppTheme.goldDark),
              ),
            ),
          ],
        ),
      );
    }

    return Row(
      children: [
        Expanded(child: _buildStepCard(1, '1', 'Personal', 'Contact & Basic Details', Icons.person_rounded)),
        const SizedBox(width: 8),
        Expanded(child: _buildStepCard(2, '2', 'Gold Collateral', 'Purity & Weight', Icons.diamond_rounded)),
        const SizedBox(width: 8),
        Expanded(child: _buildStepCard(3, '3', 'Pawn Loan', 'Principal & Rate', Icons.monetization_on_rounded)),
        const SizedBox(width: 8),
        Expanded(child: _buildStepCard(4, '4', 'Print Receipt', 'A4 Official Receipt', Icons.receipt_long_rounded)),
      ],
    );
  }

  String _getStepTitle(int step) {
    switch (step) {
      case 1:
        return 'Personal & Contact Details';
      case 2:
        return 'Gold Collateral Items';
      case 3:
        return 'Pawn Loan Contract';
      case 4:
        return 'Official Receipt Preview';
      default:
        return '';
    }
  }

  Widget _buildStepCard(int stepNum, String badge, String title, String subtitle, IconData icon) {
    final bool isCurrent = _currentStep == stepNum;
    final bool isDone = _currentStep > stepNum;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: isCurrent ? AppTheme.darkNavy : Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isCurrent
              ? AppTheme.goldPrimary
              : isDone
                  ? const Color(0xFF10B981)
                  : AppTheme.silverBorder,
          width: isCurrent ? 1.5 : 1.0,
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 11,
            backgroundColor: isCurrent
                ? AppTheme.goldPrimary
                : isDone
                    ? const Color(0xFF10B981)
                    : AppTheme.silverLight,
            child: isDone
                ? const Icon(Icons.check, size: 12, color: Colors.white)
                : Text(
                    badge,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                      color: isCurrent ? AppTheme.darkNavy : AppTheme.silverDark,
                    ),
                  ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                    color: isCurrent ? Colors.white : AppTheme.darkNavy,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 10,
                    color: isCurrent ? Colors.white70 : AppTheme.silverDark,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // STEP 1: PERSONAL DETAILS
  // ============================================================

  Widget _buildStep1Personal({required bool isMobile, required bool isTablet}) {
    return Form(
      key: _step1FormKey,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: isMobile ? 12 : 16, vertical: isMobile ? 10 : 12),
        decoration: AppTheme.cardDecoration(hasShadow: false),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const Icon(Icons.person_outline_rounded, color: AppTheme.goldDark, size: 18),
                const SizedBox(width: 6),
                Text(
                  'Step 1: Personal Information',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14.5,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.darkNavy,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            const Text(
              'Enter core customer contact, identity details, and profile photo.',
              style: TextStyle(color: AppTheme.silverDark, fontSize: 11.5),
            ),

            const SizedBox(height: 10),

            if (isMobile)
              Column(
                children: [
                  _buildPhotoUploadSection(),
                  const SizedBox(height: 10),
                  _buildCustomerFormFields(),
                ],
              )
            else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 190, child: _buildPhotoUploadSection()),
                  const SizedBox(width: 16),
                  Expanded(child: _buildCustomerFormFields()),
                ],
              ),

            const SizedBox(height: 12),

            // NAVIGATION BUTTONS
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                OutlinedButton(
                  onPressed: _handleCancel,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                    minimumSize: const Size(0, 38),
                  ),
                  child: const Text('Cancel'),
                ),
                Container(
                  decoration: BoxDecoration(
                    gradient: AppTheme.goldGradient,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: const [
                      BoxShadow(color: Color(0x22D4AF37), blurRadius: 6, offset: Offset(0, 2)),
                    ],
                  ),
                  child: ElevatedButton(
                    onPressed: _isSubmitting ? null : _submitStep1,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 10),
                    ),
                    child: Text(
                      _isSubmitting ? 'Saving...' : 'Next',
                      style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800, color: AppTheme.darkNavy),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhotoUploadSection() {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppTheme.silverLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.silverBorder),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ImagePickerWidget(
            initialImageUrl: _uploadedPhotoUrl,
            uploadType: 'customer',
            onImageUploaded: (url) {
              setState(() {
                _uploadedPhotoUrl = url;
              });
            },
          ),
          const SizedBox(height: 6),
          Text(
            'Customer Profile Photo',
            style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold, fontSize: 12, color: AppTheme.darkNavy),
          ),
          const SizedBox(height: 1),
          const Text(
            'JPG or PNG, Max 5MB',
            style: TextStyle(fontSize: 10.5, color: AppTheme.silverDark),
          ),
        ],
      ),
    );
  }

  Widget _buildCustomerFormFields() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextFormField(
                controller: _nameCtrl,
                decoration: const InputDecoration(
                  labelText: 'Customer Full Name *',
                  hintText: 'Enter customer full name',
                  prefixIcon: Icon(Icons.person_outlined, color: AppTheme.goldDark),
                ),
                validator: (val) => (val == null || val.trim().isEmpty) ? 'Customer name is required' : null,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _mobileCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Mobile Number *',
                  hintText: '10-digit mobile number',
                  prefixIcon: Icon(Icons.phone_outlined, color: AppTheme.goldDark),
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) return 'Mobile number is required';
                  final cleaned = val.trim().replaceAll(RegExp(r'[\s\-+]'), '');
                  if (!RegExp(r'^[0-9]{10}$').hasMatch(cleaned)) return 'Enter valid 10-digit mobile';
                  return null;
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: _aadhaarCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Aadhaar Number',
                  hintText: '12-digit Aadhaar ID',
                  prefixIcon: Icon(Icons.credit_card_outlined, color: AppTheme.silverDark),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _panCtrl,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'PAN Card Number',
                  hintText: 'ABCDE1234F',
                  prefixIcon: Icon(Icons.badge_outlined, color: AppTheme.silverDark),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextFormField(
          controller: _addressCtrl,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Full Residential Address *',
            hintText: 'House no, Street, Landmark, City...',
            prefixIcon: Icon(Icons.home_outlined, color: AppTheme.goldDark),
            alignLabelWithHint: true,
          ),
          validator: (val) => (val == null || val.trim().isEmpty) ? 'Address is required' : null,
        ),
      ],
    );
  }

  // ============================================================
  // STEP 2: GOLD COLLATERAL
  // ============================================================

  Widget _buildStep2GoldCollateral({required bool isMobile}) {
    final double currentTotalWeight = _addedGoldItems.fold<double>(0.0, (sum, item) => sum + (item['weight'] as double));

    return Container(
      padding: EdgeInsets.all(isMobile ? 14 : 20),
      decoration: AppTheme.cardDecoration(hasShadow: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.diamond_outlined, color: AppTheme.goldDark, size: 20),
              const SizedBox(width: 8),
              Text(
                'Step 2: Add Gold Collateral Items',
                style: GoogleFonts.plusJakartaSans(fontSize: 15, fontWeight: FontWeight.bold, color: AppTheme.darkNavy),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Attach pledged gold items for customer "${_createdCustomer?.name ?? ''}".',
            style: const TextStyle(color: AppTheme.silverDark, fontSize: 12),
          ),

          const SizedBox(height: 18),

          // GOLD ITEM INPUT CARD
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.silverLight,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.silverBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        controller: _goldItemNameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Gold Item Name *',
                          hintText: 'e.g. Necklace, Ring, Bangles',
                          prefixIcon: Icon(Icons.diamond_outlined, color: AppTheme.goldDark),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _goldWeightCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Net Weight (Grams) *',
                          hintText: 'e.g. 50.00',
                          prefixIcon: Icon(Icons.scale_outlined, color: AppTheme.goldDark),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _goldPurity,
                        decoration: const InputDecoration(
                          labelText: 'Purity',
                          prefixIcon: Icon(Icons.verified_outlined, color: AppTheme.goldDark),
                        ),
                        items: const [
                          DropdownMenuItem(value: '22K', child: Text('22K Gold (91.6%)')),
                          DropdownMenuItem(value: '24K', child: Text('24K Gold (99.9%)')),
                          DropdownMenuItem(value: '18K', child: Text('18K Gold (75.0%)')),
                          DropdownMenuItem(value: '20K', child: Text('20K Gold (83.3%)')),
                        ],
                        onChanged: (val) => setState(() => _goldPurity = val ?? '22K'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _goldRemarksCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Item Remarks / Description',
                          hintText: 'Condition, stone weight, design details...',
                          prefixIcon: Icon(Icons.notes_outlined, color: AppTheme.silverDark),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  onPressed: _addGoldItemToList,
                  icon: const Icon(Icons.add_circle, size: 18),
                  label: const Text('Add Gold Item to List'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.darkNavy,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),

          // ADDED COLLATERAL LIST TABLE
          if (_addedGoldItems.isNotEmpty) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Collateral Items (${_addedGoldItems.length})',
                  style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.bold, fontSize: 13, color: AppTheme.darkNavy),
                ),
                Text(
                  'Total Pledged Weight: ${AppConstants.formatWeight(currentTotalWeight)}',
                  style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800, fontSize: 13, color: AppTheme.goldDark),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _addedGoldItems.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, idx) {
                final item = _addedGoldItems[idx];
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppTheme.silverBorder),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.diamond_outlined, color: AppTheme.goldDark, size: 20),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(item['item_name'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            Text('Purity: ${item['purity']} • Remarks: ${item['remarks'] ?? "-"}', style: const TextStyle(fontSize: 11, color: AppTheme.silverDark)),
                          ],
                        ),
                      ),
                      Text(
                        AppConstants.formatWeight(item['weight']),
                        style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800, fontSize: 13, color: AppTheme.darkNavy),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline, size: 18, color: AppTheme.statusDanger),
                        onPressed: () {
                          setState(() {
                            _addedGoldItems.removeAt(idx);
                          });
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
          ],

          const SizedBox(height: 24),

          // NAVIGATION BUTTONS
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              OutlinedButton(
                onPressed: () => setState(() => _currentStep = 1),
                child: const Text('Back'),
              ),
              Container(
                decoration: BoxDecoration(
                  gradient: AppTheme.goldGradient,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: const [BoxShadow(color: Color(0x33D4AF37), blurRadius: 10, offset: Offset(0, 4))],
                ),
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submitStep2,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
                  ),
                  child: Text(
                    _isSubmitting ? 'Saving Gold...' : 'Next',
                    style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800, color: AppTheme.darkNavy),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ============================================================
  // STEP 3: PAWN LOAN
  // ============================================================

  Widget _buildStep3PawnLoan({required bool isMobile}) {
    final double principal = double.tryParse(_principalCtrl.text.trim()) ?? 0.0;
    final double rate = double.tryParse(_interestRateCtrl.text.trim()) ?? 2.0;
    final double monthlyInterest = (principal * rate) / 100;

    final double totalPledgedWeight = _addedGoldItems.fold<double>(0.0, (sum, item) => sum + (item['weight'] as double));

    return Container(
      padding: EdgeInsets.all(isMobile ? 14 : 20),
      decoration: AppTheme.cardDecoration(hasShadow: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.monetization_on_outlined, color: AppTheme.goldDark, size: 20),
              const SizedBox(width: 8),
              Text(
                'Step 3: Create Pawn Loan Contract',
                style: GoogleFonts.plusJakartaSans(fontSize: 15, fontWeight: FontWeight.bold, color: AppTheme.darkNavy),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Grant pawn loan against ${_addedGoldItems.length} pledged gold item(s) (${AppConstants.formatWeight(totalPledgedWeight)}).',
            style: const TextStyle(color: AppTheme.silverDark, fontSize: 12),
          ),

          const SizedBox(height: 18),

          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _principalCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  style: GoogleFonts.plusJakartaSans(fontSize: 15, fontWeight: FontWeight.bold),
                  decoration: const InputDecoration(
                    labelText: 'Principal Loan Amount (INR) *',
                    hintText: 'e.g. 50000.00',
                    prefixIcon: Icon(Icons.account_balance_wallet_outlined, color: AppTheme.goldDark),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: TextFormField(
                  controller: _interestRateCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Monthly Interest Rate (%) *',
                    hintText: 'e.g. 2.0',
                    prefixIcon: Icon(Icons.percent_outlined, color: AppTheme.goldDark),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // SUMMARY CALCULATION CARD
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.darkNavy,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.goldPrimary),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Principal Granted', style: TextStyle(color: Colors.white70, fontSize: 11)),
                    const SizedBox(height: 2),
                    Text(
                      AppConstants.formatCurrency(principal),
                      style: GoogleFonts.plusJakartaSans(fontSize: 16, fontWeight: FontWeight.w900, color: Colors.white),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text('Est. Monthly Interest', style: TextStyle(color: Colors.white70, fontSize: 11)),
                    const SizedBox(height: 2),
                    Text(
                      AppConstants.formatCurrency(monthlyInterest),
                      style: GoogleFonts.plusJakartaSans(fontSize: 16, fontWeight: FontWeight.w900, color: AppTheme.goldPrimary),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // NAVIGATION BUTTONS
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              OutlinedButton(
                onPressed: () => setState(() => _currentStep = 2),
                child: const Text('Back'),
              ),
              Container(
                decoration: BoxDecoration(
                  gradient: AppTheme.goldGradient,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: const [BoxShadow(color: Color(0x33D4AF37), blurRadius: 10, offset: Offset(0, 4))],
                ),
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submitStep3,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
                  ),
                  child: Text(
                    _isSubmitting ? 'Creating Loan...' : 'Next',
                    style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800, color: AppTheme.darkNavy),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ============================================================
  // STEP 4: RECEIPT PREVIEW
  // ============================================================

  Widget _buildStep4ReceiptPreview({required bool isMobile}) {
    if (_generatedReceiptData == null) {
      return Container(
        padding: const EdgeInsets.all(40),
        decoration: AppTheme.cardDecoration(),
        child: const Center(
          child: CircularProgressIndicator(color: AppTheme.goldPrimary),
        ),
      );
    }

    return Container(
      padding: EdgeInsets.all(isMobile ? 10 : 16),
      decoration: AppTheme.cardDecoration(hasShadow: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // TOP ACTION BAR WITH PRINT RECEIPT & COMPLETE BUTTONS
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Container(
                decoration: BoxDecoration(
                  gradient: AppTheme.goldGradient,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: const [
                    BoxShadow(color: Color(0x33D4AF37), blurRadius: 10, offset: Offset(0, 4)),
                  ],
                ),
                child: ElevatedButton.icon(
                  onPressed: () {
                    if (_generatedReceiptData != null) {
                      PdfReceiptService.printReceipt(_generatedReceiptData!);
                    }
                  },
                  icon: const Icon(Icons.print_rounded, size: 17, color: AppTheme.darkNavy),
                  label: Text(
                    'Print Receipt',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.darkNavy,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.transparent,
                    shadowColor: Colors.transparent,
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton.icon(
                onPressed: _completeWorkflow,
                icon: const Icon(Icons.check_circle_outline_rounded, size: 17),
                label: const Text('Complete & View Profile'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.darkNavy,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // LIVE CLEAN RECEIPT PREVIEW (Toolbar Hidden)
          SizedBox(
            height: 600,
            child: A4ReceiptViewer(
              receiptData: _generatedReceiptData!,
              isDialog: false,
              showToolbar: false,
              onClose: _completeWorkflow,
            ),
          ),
        ],
      ),
    );
  }
}

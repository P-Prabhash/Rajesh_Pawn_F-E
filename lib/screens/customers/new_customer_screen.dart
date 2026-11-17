// lib/screens/customers/new_customer_screen.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/customer_provider.dart';
import '../../providers/mobile_title_provider.dart';
import '../../widgets/app_notification.dart';
import '../../widgets/image_picker_widget.dart';
import '../../widgets/success_dialog.dart';
import '../../widgets/swipe_back_detector.dart';

class NewCustomerScreen extends StatefulWidget {
  final VoidCallback? onBack;
  final VoidCallback? onSuccess;
  final void Function(dynamic newCustomer)? onSuccessNext;

  const NewCustomerScreen({
    super.key,
    this.onBack,
    this.onSuccess,
    this.onSuccessNext,
  });

  @override
  State<NewCustomerScreen> createState() => _NewCustomerScreenState();
}

class _NewCustomerScreenState extends State<NewCustomerScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _mobileCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _aadhaarCtrl = TextEditingController();
  final _panCtrl = TextEditingController();
  String _uploadedPhotoUrl = '';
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
    super.dispose();
  }

  void _handleCancel() {
    if (widget.onBack != null) {
      widget.onBack!();
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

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
      SuccessDialog.show(
        context: context,
        title: 'Customer Created Successfully',
        message: 'Customer details have been saved successfully.',
        onOk: () {
          if (widget.onSuccess != null) {
            widget.onSuccess!();
          } else if (widget.onBack != null) {
            widget.onBack!();
          }
        },
        nextLabel: 'Next',
        onNext: () {
          if (widget.onSuccessNext != null) {
            widget.onSuccessNext!(newCust);
          } else if (widget.onSuccess != null) {
            widget.onSuccess!();
          } else if (widget.onBack != null) {
            widget.onBack!();
          }
        },
      );
    } else if (provider.errorMessage != null && mounted) {
      final err = provider.errorMessage!;
      if (err.toLowerCase().contains('mobile') ||
          err.toLowerCase().contains('already') ||
          err.toLowerCase().contains('registered') ||
          err.toLowerCase().contains('exists')) {
        AppNotification.duplicate(
          context,
          'This mobile number is already registered. Please search for the existing customer instead of creating a duplicate record.',
          title: 'Customer Already Exists',
        );
      } else {
        AppNotification.error(context, err);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isMobile = width < 600;

    final nameField = TextFormField(
      controller: _nameCtrl,
      textInputAction: TextInputAction.next,
      decoration: const InputDecoration(
        labelText: 'Customer Full Name *',
        hintText: 'Enter customer full name',
        prefixIcon: Icon(
          Icons.person_outlined,
          color: AppTheme.goldDark,
        ),
      ),
      validator: (val) => (val == null || val.trim().isEmpty)
          ? 'Customer name is required'
          : null,
    );

    final mobileField = TextFormField(
      controller: _mobileCtrl,
      keyboardType: TextInputType.phone,
      textInputAction: TextInputAction.next,
      decoration: const InputDecoration(
        labelText: 'Mobile Number *',
        hintText: 'Enter mobile number',
        prefixIcon: Icon(
          Icons.phone_outlined,
          color: AppTheme.goldDark,
        ),
      ),
      validator: (val) {
        if (val == null || val.trim().isEmpty) {
          return 'Mobile number is required';
        }
        final cleaned = val.trim().replaceAll(RegExp(r'[\s\-+]'), '');
        if (!RegExp(r'^[0-9]{10}$').hasMatch(cleaned)) {
          return 'Enter valid 10-digit mobile number';
        }
        return null;
      },
    );

    final addressField = TextFormField(
      controller: _addressCtrl,
      maxLines: 2,
      textInputAction: TextInputAction.next,
      decoration: const InputDecoration(
        labelText: 'Full Residential Address *',
        hintText: 'Enter full residential address',
        prefixIcon: Icon(
          Icons.home_outlined,
          color: AppTheme.goldDark,
        ),
        alignLabelWithHint: true,
      ),
      validator: (val) => (val == null || val.trim().isEmpty)
          ? 'Address is required'
          : null,
    );

    final aadhaarField = TextFormField(
      controller: _aadhaarCtrl,
      keyboardType: TextInputType.number,
      textInputAction: TextInputAction.next,
      decoration: const InputDecoration(
        labelText: 'Aadhaar (Opt)',
        hintText: 'Enter Aadhaar number',
        prefixIcon: Icon(
          Icons.credit_card_outlined,
          color: AppTheme.silverDark,
        ),
      ),
      validator: (val) {
        if (val == null || val.trim().isEmpty) return null;
        final cleaned = val.trim().replaceAll(RegExp(r'[\s\-]'), '');
        if (!RegExp(r'^[0-9]{12}$').hasMatch(cleaned)) {
          return 'Must be 12 digits';
        }
        return null;
      },
    );

    final panField = TextFormField(
      controller: _panCtrl,
      textCapitalization: TextCapitalization.characters,
      textInputAction: TextInputAction.done,
      decoration: const InputDecoration(
        labelText: 'PAN (Opt)',
        hintText: 'Enter PAN number',
        prefixIcon: Icon(
          Icons.work_outline,
          color: AppTheme.silverDark,
        ),
      ),
      validator: (val) {
        if (val == null || val.trim().isEmpty) return null;
        final cleaned = val.trim().toUpperCase();
        if (!RegExp(r'^[A-Z]{5}[0-9]{4}[A-Z]$').hasMatch(cleaned)) {
          return 'Invalid PAN';
        }
        return null;
      },
    );

    return SwipeBackDetector(
      enabled: isMobile,
      onSwipeBack: _handleCancel,
      child: Scaffold(
        backgroundColor: AppTheme.backgroundLight,
        body: SafeArea(
          child: Column(
            children: [
              _buildHeader(isMobile),
              Expanded(
                child: SingleChildScrollView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.all(isMobile ? 12 : 20),
                  child: Center(
                    child: Container(
                      width: double.infinity,
                      constraints: const BoxConstraints(maxWidth: 1200),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppTheme.silverBorder,
                          width: 0.8,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x05000000),
                            blurRadius: 10,
                            offset: Offset(0, 4),
                          ),
                        ],
                      ),
                      padding: EdgeInsets.all(isMobile ? 16 : 24),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // 1. Photograph Section
                            ImagePickerWidget(
                              uploadType: 'customers',
                              label: 'Customer Photograph (Camera / Gallery)',
                              onImageUploaded: (url) {
                                setState(() => _uploadedPhotoUrl = url);
                              },
                            ),

                            SizedBox(height: isMobile ? 14 : 22),

                            // 2. Name & Mobile Row
                            if (isMobile) ...[
                              nameField,
                              const SizedBox(height: 12),
                              mobileField,
                            ] else
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: nameField),
                                  const SizedBox(width: 18),
                                  Expanded(child: mobileField),
                                ],
                              ),

                            SizedBox(height: isMobile ? 12 : 18),

                            // 3. Address Row
                            addressField,

                            SizedBox(height: isMobile ? 12 : 18),

                            // 4. Aadhaar & PAN Row
                            if (isMobile) ...[
                              aadhaarField,
                              const SizedBox(height: 12),
                              panField,
                            ] else
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(child: aadhaarField),
                                  const SizedBox(width: 18),
                                  Expanded(child: panField),
                                ],
                              ),

                            SizedBox(height: isMobile ? 20 : 28),

                            // 5. Bottom Action Buttons
                            Row(
                              mainAxisAlignment: isMobile
                                  ? MainAxisAlignment.spaceBetween
                                  : MainAxisAlignment.end,
                              children: [
                                if (isMobile) ...[
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: _isSubmitting ? null : _handleCancel,
                                      style: OutlinedButton.styleFrom(
                                        minimumSize: const Size.fromHeight(44),
                                        side: const BorderSide(color: AppTheme.silverBorder),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                      ),
                                      child: const Text('CANCEL', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.darkNavy)),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: ElevatedButton(
                                      onPressed: _isSubmitting ? null : _handleSubmit,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppTheme.goldPrimary,
                                        foregroundColor: AppTheme.darkNavy,
                                        minimumSize: const Size.fromHeight(44),
                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                      ),
                                      child: _isSubmitting
                                          ? const SizedBox(
                                              height: 18,
                                              width: 18,
                                              child: CircularProgressIndicator(
                                                color: AppTheme.darkNavy,
                                                strokeWidth: 2,
                                              ),
                                            )
                                          : const Text(
                                              'SAVE CUSTOMER',
                                              style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 12,
                                              ),
                                            ),
                                    ),
                                  ),
                                ] else ...[
                                  OutlinedButton(
                                    onPressed: _isSubmitting ? null : _handleCancel,
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 28,
                                        vertical: 16,
                                      ),
                                      side: const BorderSide(color: AppTheme.silverBorder),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    ),
                                    child: const Text('CANCEL', style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.darkNavy)),
                                  ),
                                  const SizedBox(width: 14),
                                  ElevatedButton(
                                    onPressed: _isSubmitting ? null : _handleSubmit,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppTheme.goldPrimary,
                                      foregroundColor: AppTheme.darkNavy,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 32,
                                        vertical: 16,
                                      ),
                                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                    ),
                                    child: _isSubmitting
                                        ? const SizedBox(
                                            height: 20,
                                            width: 20,
                                            child: CircularProgressIndicator(
                                              color: AppTheme.darkNavy,
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Text(
                                            'SAVE CUSTOMER',
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13,
                                            ),
                                          ),
                                  ),
                                ],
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

  Widget _buildHeader(bool isMobile) {
    if (isMobile) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 14,
      ),
      decoration: const BoxDecoration(
        color: AppTheme.darkNavy,
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back to Customers List',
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
              color: AppTheme.goldPrimary.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(9),
            ),
            child: const Icon(
              Icons.person_add_alt_1_rounded,
              color: AppTheme.goldPrimary,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Register New Customer',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 17,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

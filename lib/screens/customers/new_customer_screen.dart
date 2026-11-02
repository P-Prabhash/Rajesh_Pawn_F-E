// lib/screens/customers/new_customer_screen.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/customer_provider.dart';
import 'customer_profile_screen.dart';
import '../../widgets/app_notification.dart';
import '../../widgets/image_picker_widget.dart';
import '../../widgets/success_dialog.dart';

class NewCustomerScreen extends StatefulWidget {
  const NewCustomerScreen({super.key});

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
  void dispose() {
    _nameCtrl.dispose();
    _mobileCtrl.dispose();
    _addressCtrl.dispose();
    _aadhaarCtrl.dispose();
    _panCtrl.dispose();
    super.dispose();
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
          Navigator.of(context).pop(true);
        },
        nextLabel: 'Next',
        onNext: () {
          Navigator.of(context).pop(true);
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => CustomerProfileScreen(
                customerId: newCust.id,
                autoOpenAddGold: true,
              ),
            ),
          );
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
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
        Navigator.of(context).pop();
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : MediaQuery.of(context).size.width;

          final isMobile = width < 600;
          final isTablet = width >= 600 && width < 1000;
          final horizontalPadding = isMobile
              ? 14.0
              : isTablet
                  ? 20.0
                  : 24.0;

          final screenHeight = MediaQuery.of(context).size.height;

          return Material(
            color: Colors.transparent,
            child: Center(
              child: Container(
                width: double.infinity,
                constraints: BoxConstraints(
                  maxWidth: isMobile
                      ? double.infinity
                      : isTablet
                          ? 760
                          : 900,
                  maxHeight: isMobile
                      ? screenHeight * 0.90
                      : screenHeight * 0.94,
                ),
                margin: EdgeInsets.symmetric(
                  horizontal: isMobile ? 8 : 12,
                  vertical: isMobile ? 8 : 12,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(isMobile ? 12 : 16),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black26,
                      blurRadius: 20,
                      offset: Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildHeader(isMobile),
                    Expanded(
                      child: SingleChildScrollView(
                        keyboardDismissBehavior:
                            ScrollViewKeyboardDismissBehavior.onDrag,
                        padding: EdgeInsets.fromLTRB(
                          horizontalPadding,
                          isMobile ? 10 : 20,
                          horizontalPadding,
                        isMobile ? 10 : 20,
                      ),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Customer photograph.
                            ImagePickerWidget(
                              uploadType: 'customers',
                              label: 'Customer Photograph (Camera / Gallery)',
                              onImageUploaded: (url) {
                                setState(() => _uploadedPhotoUrl = url);
                              },
                            ),

                            SizedBox(height: isMobile ? 8 : 14),

                            TextFormField(
                              controller: _nameCtrl,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: 'Customer Full Name *',
                                hintText: 'e.g. Ravi Kumar',
                                prefixIcon: Icon(
                                  Icons.person,
                                  color: AppTheme.goldDark,
                                ),
                              ),
                              validator: (val) => (val == null ||
                                      val.trim().isEmpty)
                                  ? 'Customer name is required'
                                  : null,
                            ),
                            SizedBox(height: isMobile ? 8 : 12),

                            TextFormField(
                              controller: _mobileCtrl,
                              keyboardType: TextInputType.phone,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: 'Mobile Number *',
                                hintText: 'e.g. 9876543210',
                                prefixIcon: Icon(
                                  Icons.phone,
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
                            ),
                            SizedBox(height: isMobile ? 8 : 12),

                            TextFormField(
                              controller: _addressCtrl,
                              maxLines: 2,
                              textInputAction: TextInputAction.next,
                              decoration: const InputDecoration(
                                labelText: 'Full Residential Address *',
                                hintText: 'Door No, Street Name, City, Pincode',
                                prefixIcon: Icon(
                                  Icons.home,
                                  color: AppTheme.goldDark,
                                ),
                                alignLabelWithHint: true,
                              ),
                              validator: (val) => (val == null ||
                                      val.trim().isEmpty)
                                  ? 'Address is required'
                                  : null,
                            ),
                            SizedBox(height: isMobile ? 8 : 12),

                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _aadhaarCtrl,
                                    keyboardType: TextInputType.number,
                                    textInputAction: TextInputAction.next,
                                    decoration: const InputDecoration(
                                      labelText: 'Aadhaar (Opt)',
                                      hintText: '12-digit no',
                                      prefixIcon: Icon(
                                        Icons.credit_card,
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
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: TextFormField(
                                    controller: _panCtrl,
                                    textCapitalization:
                                        TextCapitalization.characters,
                                    textInputAction: TextInputAction.done,
                                    decoration: const InputDecoration(
                                      labelText: 'PAN (Opt)',
                                      hintText: 'ABCDE1234F',
                                      prefixIcon: Icon(
                                        Icons.badge,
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
                                  ),
                                ),
                              ],
                            ),

                            SizedBox(height: isMobile ? 12 : 20),

                            if (isMobile)
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: _isSubmitting
                                          ? null
                                          : () => Navigator.of(context).pop(),
                                      style: OutlinedButton.styleFrom(
                                        minimumSize: const Size.fromHeight(42),
                                      ),
                                      child: const Text('CANCEL'),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: ElevatedButton(
                                      onPressed:
                                          _isSubmitting ? null : _handleSubmit,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: AppTheme.goldPrimary,
                                        foregroundColor: AppTheme.darkNavy,
                                        minimumSize: const Size.fromHeight(42),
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
                                                fontSize: 11.5,
                                              ),
                                            ),
                                    ),
                                  ),
                                ],
                              )
                            else
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  OutlinedButton(
                                    onPressed: _isSubmitting
                                        ? null
                                        : () => Navigator.of(context).pop(),
                                    child: const Text('CANCEL'),
                                  ),
                                  const SizedBox(width: 12),
                                  ElevatedButton(
                                    onPressed:
                                        _isSubmitting ? null : _handleSubmit,
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: AppTheme.goldPrimary,
                                      foregroundColor: AppTheme.darkNavy,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 24,
                                        vertical: 14,
                                      ),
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
                                            ),
                                          ),
                                  ),
                                ],
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

  Widget _buildHeader(bool isMobile) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 12 : 20,
        vertical: isMobile ? 12 : 16,
      ),
      decoration: BoxDecoration(
        color: AppTheme.darkNavy,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(isMobile ? 12 : 16),
        ),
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
              color: Colors.white70,
            ),
            onPressed: () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: 4),
          Container(
            width: isMobile ? 32 : 36,
            height: isMobile ? 32 : 36,
            decoration: BoxDecoration(
              color: AppTheme.goldPrimary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(
              Icons.person_add,
              color: AppTheme.goldPrimary,
              size: isMobile ? 18 : 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Register New Customer',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: isMobile ? 14 : 16,
              ),
            ),
          ),
          IconButton(
            tooltip: 'Close',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(
              minWidth: 36,
              minHeight: 36,
            ),
            icon: const Icon(
              Icons.close,
              color: Colors.white70,
            ),
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}

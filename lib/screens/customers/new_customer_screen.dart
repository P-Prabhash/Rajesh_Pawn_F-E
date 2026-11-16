import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../providers/customer_provider.dart';
import 'customer_profile_screen.dart';
import '../../widgets/app_notification.dart';
import '../../widgets/image_picker_widget.dart';
import '../../widgets/module_header.dart';
import '../../widgets/success_dialog.dart';

class NewCustomerScreen extends StatefulWidget {
  final VoidCallback onBack;
  final Function(int customerId, bool autoOpenAddGold)? onCustomerCreated;

  const NewCustomerScreen({
    super.key,
    required this.onBack,
    this.onCustomerCreated,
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
          widget.onBack();
        },
        nextLabel: 'Next',
        onNext: () {
          if (widget.onCustomerCreated != null) {
            widget.onCustomerCreated!(newCust.id, true);
          } else {
            widget.onBack();
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => CustomerProfileScreen(
                  customerId: newCust.id,
                  autoOpenAddGold: true,
                ),
              ),
            );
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
    final isMobile = MediaQuery.of(context).size.width < 600;

    return Material(
      color: Colors.transparent,
      child: Center(
        child: SingleChildScrollView(
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(maxWidth: 1050),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.silverBorder),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ModuleHeader(
                    title: 'Register New Customer',
                    subtitle: 'Create a new customer profile in the ERP system',
                    icon: Icons.person_add,
                    onBack: _isSubmitting ? null : widget.onBack,
                  ),

            // Form Body
            Padding(
              padding: EdgeInsets.all(isMobile ? 14 : 24),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ImagePickerWidget(
                      uploadType: 'customers',
                      label: 'Customer Photograph (Camera / Gallery)',
                      onImageUploaded: (url) {
                        setState(() => _uploadedPhotoUrl = url);
                      },
                    ),
                    const SizedBox(height: 18),

                    // Customer Full Name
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
                      validator: (val) => (val == null || val.trim().isEmpty)
                          ? 'Customer name is required'
                          : null,
                    ),
                    const SizedBox(height: 14),

                    // Mobile Number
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
                    const SizedBox(height: 14),

                    // Full Residential Address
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
                      validator: (val) => (val == null || val.trim().isEmpty)
                          ? 'Address is required'
                          : null,
                    ),
                    const SizedBox(height: 14),

                    // Aadhaar & PAN Row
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
                        const SizedBox(width: 14),
                        Expanded(
                          child: TextFormField(
                            controller: _panCtrl,
                            textCapitalization: TextCapitalization.characters,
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
                    const SizedBox(height: 24),

                    // Bottom Action Buttons
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton(
                          onPressed: _isSubmitting ? null : widget.onBack,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                          ),
                          child: const Text('CANCEL'),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton(
                          onPressed: _isSubmitting ? null : _handleSubmit,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.goldPrimary,
                            foregroundColor: AppTheme.darkNavy,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 28,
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
          ],
        ),
      ),
    ),
  ),
),
);
  }
}

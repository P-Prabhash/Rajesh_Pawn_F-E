// lib/screens/receipts/receipt_view_screen.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../config/theme.dart';
import '../../models/loan.dart';
import '../../providers/mobile_title_provider.dart';
import '../../services/api_service.dart';
import '../../widgets/a4_receipt_viewer.dart';
import '../../widgets/app_notification.dart';
import '../../widgets/common_page_header.dart';

class ReceiptViewScreen extends StatefulWidget {
  final Map<String, dynamic>? initialParams;

  const ReceiptViewScreen({
    super.key,
    this.initialParams,
  });

  @override
  State<ReceiptViewScreen> createState() => _ReceiptViewScreenState();
}

class _ReceiptViewScreenState extends State<ReceiptViewScreen> {
  final TextEditingController _receiptNoCtrl = TextEditingController();
  List<Loan> _loans = [];
  int? _selectedLoanId;
  String _selectedType = 'LOAN';
  bool _isLoading = false;
  Map<String, dynamic>? _loadedReceiptData;

  @override
  void initState() {
    super.initState();
    _fetchLoans();
    _checkInitialParams();
  }

  @override
  void didUpdateWidget(ReceiptViewScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialParams != oldWidget.initialParams) {
      _checkInitialParams();
    }
  }

  void _checkInitialParams() {
    if (widget.initialParams == null) return;

    final data = widget.initialParams!['receiptData'];
    if (data is Map<String, dynamic>) {
      setState(() {
        _loadedReceiptData = data;
      });
      return;
    }

    final receiptNo = widget.initialParams!['receiptNo']?.toString();
    if (receiptNo != null && receiptNo.isNotEmpty) {
      _receiptNoCtrl.text = receiptNo;
      _searchByReceiptNo();
    }
  }

  @override
  void dispose() {
    _receiptNoCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchLoans() async {
    final loans = await ApiService.getLoans();
    if (!mounted) return;
    setState(() => _loans = loans);
  }

  Future<void> _searchByReceiptNo() async {
    final no = _receiptNoCtrl.text.trim();
    if (no.isEmpty) return;

    setState(() => _isLoading = true);
    try {
      final receipt = await ApiService.getReceipt(receiptNo: no);
      if (!mounted) return;
      setState(() {
        _loadedReceiptData = receipt.rawData;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      AppNotification.error(context, 'Receipt not found: $e');
    }
  }

  Future<void> _searchByLoanAndType() async {
    if (_selectedLoanId == null) return;

    Loan? selectedLoan;
    for (final loan in _loans) {
      if (loan.id == _selectedLoanId) {
        selectedLoan = loan;
        break;
      }
    }

    final status = selectedLoan?.status.trim().toUpperCase() ?? '';

    if (_selectedType == 'CLOSURE' && status != 'CLOSED') {
      if (!mounted) return;

      setState(() {
        _selectedType = 'PAYMENT';
        _isLoading = false;
      });

      AppNotification.info(
        context,
        status == 'ACTIVE'
            ? 'This loan is ACTIVE. Closure receipt is available only after full settlement. Payment Receipt selected.'
            : 'Closure receipt is available only for a CLOSED/SETTLED loan. Payment Receipt selected.',
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final receipt = await ApiService.getReceipt(
        loanId: _selectedLoanId,
        type: _selectedType,
      );

      if (!mounted) return;

      setState(() {
        _loadedReceiptData = receipt.rawData;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() => _isLoading = false);

      AppNotification.error(context, 'Receipt retrieval failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 600;
    final isTablet = MediaQuery.of(context).size.width >= 600 && MediaQuery.of(context).size.width < 1100;

    if (_loadedReceiptData != null) {
      return Container(
        color: AppTheme.backgroundLight,
        width: double.infinity,
        height: double.infinity,
        child: Column(
          children: [
            if (!isMobile)
              CommonPageHeader(
                title: 'Official A4 Receipt Viewer',
                icon: Icons.receipt_long_rounded,
                onBack: () {
                  setState(() {
                    _loadedReceiptData = null;
                  });
                },
              ),
            Expanded(
              child: Padding(
                padding: EdgeInsets.all(isMobile ? 8 : 16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1000),
                    child: A4ReceiptViewer(
                      receiptData: _loadedReceiptData!,
                      isDialog: false,
                      onClose: () {
                        setState(() {
                          _loadedReceiptData = null;
                        });
                      },
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (isMobile) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.read<MobileTitleProvider>().clearTitle();
        }
      });
    }

    return Scaffold(
      backgroundColor: AppTheme.backgroundLight,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(isMobile ? 12 : 20),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1400),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // 1. TOP HEADER BANNER
                  _buildHeader(isMobile),

                  const SizedBox(height: 18),

                  // 2. RECEIPT CATEGORY KPI CARDS
                  _buildKpiSection(isMobile: isMobile, isTablet: isTablet),

                  const SizedBox(height: 18),

                  // 3. SEARCH CARDS
                  if (isMobile)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildReceiptSearchCard(isMobile),
                        const SizedBox(height: 14),
                        _buildLoanSearchCard(isMobile),
                      ],
                    )
                  else
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _buildReceiptSearchCard(isMobile),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _buildLoanSearchCard(isMobile),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(bool isMobile) {
    return Container(
      padding: EdgeInsets.all(isMobile ? 14 : 20),
      decoration: AppTheme.cardDecoration(hasShadow: true),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: isMobile ? 40 : 48,
            height: isMobile ? 40 : 48,
            decoration: BoxDecoration(
              color: AppTheme.goldLight,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppTheme.goldPrimary.withValues(alpha: 0.4)),
            ),
            child: Icon(
              Icons.receipt_long_rounded,
              color: AppTheme.goldDark,
              size: isMobile ? 22 : 26,
            ),
          ),
          SizedBox(width: isMobile ? 12 : 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'A4 Official Receipts Center',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: isMobile ? 15 : 18,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.darkNavy,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Search, preview, and print official A4 government compliant receipts for Pawn Loans, Payments, Partial Releases, and Loan Closures.',
                  style: TextStyle(
                    color: AppTheme.silverDark,
                    fontSize: isMobile ? 11 : 12.5,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKpiSection({required bool isMobile, required bool isTablet}) {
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
          title: 'PAWN LOAN RECEIPTS',
          subtitle: 'Pledge Contracts',
          icon: Icons.history_edu_rounded,
          accentColor: const Color(0xFF2563EB),
          bgColor: const Color(0xFFEFF6FF),
          typeKey: 'LOAN',
        ),
        _buildMetricCard(
          title: 'PAYMENT RECEIPTS',
          subtitle: 'Repayment Receipts',
          icon: Icons.payments_rounded,
          accentColor: const Color(0xFF059669),
          bgColor: const Color(0xFFECFDF5),
          typeKey: 'PAYMENT',
        ),
        _buildMetricCard(
          title: 'RELEASE RECEIPTS',
          subtitle: 'Partial Release Receipts',
          icon: Icons.lock_open_rounded,
          accentColor: const Color(0xFF4F46E5),
          bgColor: const Color(0xFFEEF2FF),
          typeKey: 'PARTIAL_RELEASE',
        ),
        _buildMetricCard(
          title: 'CLOSURE RECEIPTS',
          subtitle: 'Settlement Receipts',
          icon: Icons.task_alt_rounded,
          accentColor: AppTheme.secondaryTeal,
          bgColor: const Color(0xFFE4FAEF),
          typeKey: 'CLOSURE',
        ),
      ],
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required Color accentColor,
    required Color bgColor,
    required String typeKey,
  }) {
    final isSelected = _selectedType == typeKey;

    return InkWell(
      onTap: () {
        setState(() {
          _selectedType = typeKey;
        });
      },
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? AppTheme.goldPrimary : AppTheme.silverBorder,
            width: isSelected ? 2.0 : 1.0,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0A000000),
              blurRadius: 16,
              offset: Offset(0, 4),
            ),
          ],
        ),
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
                      color: isSelected ? AppTheme.goldDark : AppTheme.silverDark,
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
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AppTheme.darkNavy,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildReceiptSearchCard(bool isMobile) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isMobile ? 16 : 20),
      decoration: AppTheme.cardDecoration(hasShadow: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.pin_outlined, color: AppTheme.goldDark, size: 20),
              const SizedBox(width: 8),
              Text(
                'Option 1: Search by Exact Receipt Number',
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.bold,
                  fontSize: isMobile ? 13 : 14,
                  color: AppTheme.darkNavy,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Enter the exact receipt number (e.g. RCP-LN-..., RCP-PAY-..., REL-...) to retrieve the official receipt.',
            style: TextStyle(fontSize: 11.5, color: AppTheme.silverDark, height: 1.35),
          ),
          SizedBox(height: isMobile ? 14 : 18),
          TextField(
            controller: _receiptNoCtrl,
            textInputAction: TextInputAction.search,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.darkNavy,
            ),
            onSubmitted: (_) {
              if (!_isLoading) {
                _searchByReceiptNo();
              }
            },
            decoration: InputDecoration(
              labelText: 'Receipt Number',
              hintText: 'e.g. RCP-LN-2026..., RCP-PAY-...',
              prefixIcon: const Icon(Icons.receipt_rounded, color: AppTheme.goldDark, size: 20),
              filled: true,
              fillColor: AppTheme.silverLight,
            ),
          ),
          SizedBox(height: isMobile ? 14 : 18),
          Container(
            height: isMobile ? 46 : 44,
            decoration: BoxDecoration(
              gradient: AppTheme.goldGradient,
              borderRadius: BorderRadius.circular(10),
              boxShadow: const [
                BoxShadow(color: Color(0x33D4AF37), blurRadius: 10, offset: Offset(0, 4)),
              ],
            ),
            child: ElevatedButton.icon(
              onPressed: _isLoading ? null : _searchByReceiptNo,
              icon: _isLoading
                  ? const SizedBox(
                      width: 17,
                      height: 17,
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.darkNavy),
                    )
                  : const Icon(Icons.search_rounded, size: 18, color: AppTheme.darkNavy),
              label: Text(
                _isLoading ? 'Retrieving...' : 'Retrieve Receipt',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.darkNavy,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoanSearchCard(bool isMobile) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isMobile ? 16 : 20),
      decoration: AppTheme.cardDecoration(hasShadow: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.monetization_on_outlined, color: AppTheme.goldDark, size: 20),
              const SizedBox(width: 8),
              Text(
                'Option 2: Generate by Loan Account & Type',
                style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.bold,
                  fontSize: isMobile ? 13 : 14,
                  color: AppTheme.darkNavy,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Select an active or settled loan account and the receipt category you wish to preview.',
            style: TextStyle(fontSize: 11.5, color: AppTheme.silverDark, height: 1.35),
          ),
          SizedBox(height: isMobile ? 14 : 18),
          DropdownButtonFormField<int>(
            initialValue: _selectedLoanId,
            isExpanded: true,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppTheme.darkNavy,
            ),
            decoration: const InputDecoration(
              labelText: 'Select Loan Account',
              prefixIcon: Icon(Icons.badge_outlined, color: AppTheme.goldDark, size: 20),
              filled: true,
              fillColor: AppTheme.silverLight,
            ),
            items: _loans.map((l) {
              return DropdownMenuItem<int>(
                value: l.id,
                child: Text(
                  '${l.loanNo} - ${l.customerName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              );
            }).toList(),
            onChanged: (val) {
              Loan? selectedLoan;
              for (final loan in _loans) {
                if (loan.id == val) {
                  selectedLoan = loan;
                  break;
                }
              }

              final status = selectedLoan?.status.trim().toUpperCase() ?? '';

              setState(() {
                _selectedLoanId = val;
                if (status == 'CLOSED') {
                  _selectedType = 'CLOSURE';
                } else if (_selectedType == 'CLOSURE') {
                  _selectedType = 'PAYMENT';
                }
              });
            },
          ),
          SizedBox(height: isMobile ? 10 : 12),
          DropdownButtonFormField<String>(
            initialValue: _selectedType,
            isExpanded: true,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppTheme.darkNavy,
            ),
            decoration: const InputDecoration(
              labelText: 'Receipt Category',
              prefixIcon: Icon(Icons.category_outlined, color: AppTheme.silverDark, size: 20),
              filled: true,
              fillColor: AppTheme.silverLight,
            ),
            items: const [
              DropdownMenuItem(
                value: 'LOAN',
                child: Text('Pawn Loan Pledge Receipt'),
              ),
              DropdownMenuItem(
                value: 'PAYMENT',
                child: Text('Payment Receipt'),
              ),
              DropdownMenuItem(
                value: 'PARTIAL_RELEASE',
                child: Text('Partial Release Receipt'),
              ),
              DropdownMenuItem(
                value: 'CLOSURE',
                child: Text('Loan Closure & Settlement Receipt'),
              ),
            ],
            onChanged: (val) {
              setState(() => _selectedType = val ?? 'LOAN');
            },
          ),
          SizedBox(height: isMobile ? 14 : 18),
          Container(
            height: isMobile ? 46 : 44,
            decoration: BoxDecoration(
              color: AppTheme.darkNavy,
              borderRadius: BorderRadius.circular(10),
            ),
            child: ElevatedButton.icon(
              onPressed: (_isLoading || _selectedLoanId == null) ? null : _searchByLoanAndType,
              icon: _isLoading
                  ? const SizedBox(
                      width: 17,
                      height: 17,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.preview_rounded, size: 18, color: Colors.white),
              label: Text(
                _isLoading ? 'Loading...' : 'Open A4 Receipt Preview',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                shadowColor: Colors.transparent,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

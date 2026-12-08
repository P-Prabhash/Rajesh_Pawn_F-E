// lib/widgets/a4_receipt_viewer.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../config/constants.dart';
import '../config/theme.dart';
import '../providers/mobile_title_provider.dart';
import '../services/api_service.dart';
import '../services/pdf_receipt_service.dart';
import 'app_logo.dart';
import 'swipe_back_detector.dart';

class A4ReceiptViewer extends StatefulWidget {
  final Map<String, dynamic> receiptData;
  final VoidCallback? onClose;
  final bool isDialog;
  final bool showToolbar;

  const A4ReceiptViewer({
    super.key,
    required this.receiptData,
    this.onClose,
    this.isDialog = true,
    this.showToolbar = true,
  });

  @override
  State<A4ReceiptViewer> createState() => _A4ReceiptViewerState();
}

class _A4ReceiptViewerState extends State<A4ReceiptViewer> {
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<MobileTitleProvider>().setTitle('Receipts');
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  static const double mobileBreakpoint = 600;
  static const double tabletBreakpoint = 1000;

  bool _isMobile(double width) => width < mobileBreakpoint;
  bool _isTablet(double width) => width >= mobileBreakpoint && width < tabletBreakpoint;

  num _toNum(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value;
    return num.tryParse(value.toString().trim()) ?? 0;
  }

  String _currency(dynamic value) {
    return AppConstants.formatCurrency(_toNum(value));
  }

  String _weight(dynamic value) {
    return AppConstants.formatWeight(_toNum(value));
  }

  Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return <String, dynamic>{};
  }

  List _asList(dynamic value) {
    if (value is List) return value;
    return <dynamic>[];
  }

  String? _getImageValue(dynamic item) {
    if (item is! Map) return null;
    final candidates = <dynamic>[
      item['photo_url'],
      item['photoUrl'],
      item['customer_photo_url'],
      item['customerPhotoUrl'],
      item['photo'],
      item['image_url'],
      item['imageUrl'],
      item['image'],
      item['customer_photo'],
      item['customerPhoto'],
    ];

    for (final value in candidates) {
      if (value == null) continue;
      final text = value.toString().trim();
      if (text.isNotEmpty && text.toLowerCase() != 'null' && text.toLowerCase() != 'undefined') {
        return text;
      }
    }
    return null;
  }

  String? _resolveImageUrl(dynamic item) {
    final rawValue = (item is String) ? item : _getImageValue(item);
    if (rawValue == null) return null;
    final raw = rawValue.trim();
    if (raw.isEmpty || raw.toLowerCase() == 'null' || raw.toLowerCase() == 'undefined') {
      return null;
    }
    if (raw.startsWith('data:image/') || raw.startsWith('http://') || raw.startsWith('https://')) {
      return raw;
    }
    final base = ApiService.baseUrl.trim().replaceFirst(RegExp(r'/+$'), '');
    if (base.isEmpty) return raw;
    if (raw.startsWith('/')) return '$base$raw';
    return '$base/$raw';
  }

  void _handleClose(BuildContext context) {
    if (widget.onClose != null) {
      widget.onClose!();
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  Widget _receiptImage({
    required String? imageUrl,
    required double width,
    required double height,
  }) {
    if (imageUrl != null && imageUrl.isNotEmpty) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: Image.network(
          imageUrl,
          width: width,
          height: height,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _imagePlaceholder(width, height),
        ),
      );
    }
    return _imagePlaceholder(width, height);
  }

  Widget _imagePlaceholder(double width, double height) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppTheme.silverBorder),
      ),
      child: const Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.person_outline, size: 24, color: AppTheme.silverDark),
          SizedBox(height: 2),
          Text('PHOTO', style: TextStyle(fontSize: 8, fontWeight: FontWeight.bold, color: AppTheme.silverDark)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final width = mediaQuery.size.width;
    final mobile = _isMobile(width);
    final tablet = _isTablet(width);

    final pageContent = Container(
      width: mobile ? double.infinity : 820,
      margin: EdgeInsets.symmetric(
        horizontal: mobile ? 0 : 16,
        vertical: mobile ? 0 : 20,
      ),
      padding: EdgeInsets.all(mobile ? 12 : 24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(mobile ? 0 : 12),
        boxShadow: mobile
            ? null
            : const [
                BoxShadow(
                  color: Color(0x1F000000),
                  blurRadius: 20,
                  offset: Offset(0, 6),
                ),
              ],
      ),
      child: _buildA4Content(context, mobile: mobile, tablet: tablet),
    );

    Widget rootWidget;

    if (widget.isDialog) {
      rootWidget = Scaffold(
        backgroundColor: mobile ? Colors.white : const Color(0xFF0C101B).withValues(alpha: 0.85),
        body: SafeArea(
          child: Column(
            children: [
              if (widget.showToolbar) _buildToolbar(context, mobile: mobile, tablet: tablet),
              Expanded(
                child: Scrollbar(
                  controller: _scrollController,
                  thumbVisibility: !mobile,
                  child: SingleChildScrollView(
                    controller: _scrollController,
                    padding: EdgeInsets.zero,
                    child: Center(child: pageContent),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      rootWidget = SingleChildScrollView(
        controller: _scrollController,
        child: Center(child: pageContent),
      );
    }

    return SwipeBackDetector(
      enabled: mobile,
      onSwipeBack: () => _handleClose(context),
      child: rootWidget,
    );
  }

  // ============================================================
  // TOOLBAR
  // ============================================================

  Widget _buildToolbar(
    BuildContext context, {
    required bool mobile,
    required bool tablet,
  }) {
    if (mobile) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: const BoxDecoration(
        color: AppTheme.primaryDarkTeal,
      ),
      child: Row(
        children: [
          const Icon(Icons.print, color: AppTheme.accentGold, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'A4 Official Receipt Preview',
              style: GoogleFonts.plusJakartaSans(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ),
          ElevatedButton.icon(
            onPressed: () => PdfReceiptService.printReceipt(widget.receiptData),
            icon: const Icon(Icons.print_outlined, size: 16, color: AppTheme.primaryDarkTeal),
            label: const Text('Print Receipt', style: TextStyle(fontWeight: FontWeight.bold)),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.accentGold,
              foregroundColor: AppTheme.primaryDarkTeal,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            ),
          ),
          const SizedBox(width: 12),
          IconButton(
            tooltip: 'Close',
            onPressed: () => _handleClose(context),
            icon: const Icon(Icons.close, color: Colors.white, size: 22),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // A4 RECEIPT CONTENT
  // ============================================================

  Widget _buildA4Content(
    BuildContext context, {
    required bool mobile,
    required bool tablet,
  }) {
    final receiptType = (widget.receiptData['receipt_type'] ?? 'PAYMENT')
        .toString()
        .toUpperCase();

    final customer = _asMap(widget.receiptData['customer']);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. TOP SHOP HEADER BANNER
        _buildShopHeader(context, mobile: mobile, tablet: tablet),

        const SizedBox(height: 12),

        // 2. RECEIPT TYPE BANNER & NO
        _buildReceiptBanner(mobile: mobile),

        const SizedBox(height: 12),

        // 3. CUSTOMER & LOAN DETAILS
        _buildCustomerLoanSection(context, customer, mobile: mobile, tablet: tablet),

        const SizedBox(height: 14),

        // 4. RECEIPT SPECIFIC BODY
        if (receiptType == 'PAWN_LOAN' ||
            receiptType == 'LOAN' ||
            receiptType == 'NEW_LOAN' ||
            receiptType == 'ADDITIONAL_LOAN' ||
            receiptType.contains('LOAN') ||
            receiptType.contains('PAWN'))
          _buildPawnLoanBody(mobile: mobile)
        else if (receiptType == 'PAYMENT')
          _buildPaymentBody(mobile: mobile)
        else if (receiptType == 'PARTIAL_RELEASE')
          _buildReleaseBody(mobile: mobile)
        else if (receiptType == 'CLOSURE')
          _buildClosureBody(mobile: mobile)
        else
          _buildGenericReceiptBody(mobile: mobile),

        const SizedBox(height: 16),

        // 5. 10 LEGAL TERMS AND CONDITIONS
        _buildTermsAndConditions(mobile: mobile),

        const SizedBox(height: 20),

        // 6. SIGNATURES & FOOTER
        _buildSignatures(mobile: mobile),
      ],
    );
  }

  // ============================================================
  // SHOP HEADER (DARK TEAL WITH LOGO & GOLD BADGE)
  // ============================================================

  Widget _buildShopHeader(
    BuildContext context, {
    required bool mobile,
    required bool tablet,
  }) {
    final String dateStr = AppConstants.formatDate(widget.receiptData['opened_date'] ?? widget.receiptData['date'] ?? widget.receiptData['created_at'] ?? DateTime.now().toIso8601String());
    final String timeStr = (widget.receiptData['time'] ?? '11:30:00').toString();

    final shopTitle = Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppTheme.accentGold, width: 1.2),
                ),
                child: const AppLogo(size: 38),
              ),
              const SizedBox(width: 10),
              RichText(
                text: TextSpan(
                  style: GoogleFonts.cinzel(
                    color: Colors.white,
                    fontSize: mobile ? 14 : 18,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                  ),
                  children: const [
                    TextSpan(text: "RAJESH "),
                    TextSpan(text: "GOLD ", style: TextStyle(color: AppTheme.accentGold)),
                    TextSpan(text: "& PAWN SHOP"),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          const Text(
            'Licensed Pawn Broker & Gold Financing ERP',
            style: TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.w500),
          ),
          const Text(
            'Main Market Road, Commercial Complex',
            style: TextStyle(color: Colors.white60, fontSize: 9.5),
          ),
        ],
      ),
    );

    final officialBadge = Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.accentGold, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: AppTheme.accentGold,
              borderRadius: BorderRadius.circular(4),
            ),
            child: const Text(
              'OFFICIAL RECEIPT',
              style: TextStyle(color: AppTheme.primaryDarkTeal, fontSize: 9.5, fontWeight: FontWeight.w900),
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.calendar_today_outlined, size: 11, color: AppTheme.accentGold),
              const SizedBox(width: 4),
              Text('Date: $dateStr', style: const TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w600)),
            ],
          ),
          const SizedBox(height: 2),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.access_time_rounded, size: 11, color: AppTheme.accentGold),
              const SizedBox(width: 4),
              Text('Time: $timeStr', style: const TextStyle(color: Colors.white70, fontSize: 9.5)),
            ],
          ),
        ],
      ),
    );

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(mobile ? 10 : 14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF003833), Color(0xFF005B55), Color(0xFF004D47)],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(10),
      ),
      child: mobile
          ? Column(
              children: [
                shopTitle,
                const SizedBox(height: 10),
                officialBadge,
              ],
            )
          : Row(
              children: [
                shopTitle,
                const SizedBox(width: 12),
                officialBadge,
              ],
            ),
    );
  }

  // ============================================================
  // RECEIPT TITLE BANNER & NO
  // ============================================================

  Widget _buildReceiptBanner({required bool mobile}) {
    final rawType = (widget.receiptData['receipt_type'] ?? 'PAYMENT').toString().toUpperCase();
    String titleText = 'LOAN PAYMENT RECEIPT';

    if (rawType == 'CLOSURE') {
      titleText = 'LOAN CLOSURE & FINAL SETTLEMENT RECEIPT';
    } else if (rawType == 'PARTIAL_RELEASE') {
      titleText = 'PARTIAL GOLD RELEASE RECEIPT';
    } else if (rawType.contains('LOAN') || rawType.contains('PAWN')) {
      titleText = 'PAWN LOAN & COLLATERAL RECEIPT';
    }

    final receiptNo = widget.receiptData['receipt_no'] ?? '-';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              titleText,
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w900,
                fontSize: mobile ? 12 : 14,
                color: AppTheme.primaryDarkTeal,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF08A), // Light gold yellow
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppTheme.accentGold),
            ),
            child: Text(
              'Receipt No: $receiptNo',
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w900,
                fontSize: 11.5,
                color: const Color(0xFF854D0E),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // CUSTOMER & LOAN DETAILS
  // ============================================================

  Widget _buildCustomerLoanSection(
    BuildContext context,
    Map<String, dynamic> customer, {
    required bool mobile,
    required bool tablet,
  }) {
    final customerPhoto = _getImageValue(customer) ??
        _getImageValue(widget.receiptData) ??
        widget.receiptData['customer_photo_url']?.toString() ??
        widget.receiptData['customer_photo']?.toString() ??
        customer['photo_url']?.toString() ??
        customer['photo']?.toString();

    final loan = _asMap(widget.receiptData['loan']);
    final rawLoanType = (widget.receiptData['loan_type'] ?? loan['loan_type'] ?? 'NEW_LOAN').toString().toUpperCase();

    String loanType = '*';
    if (rawLoanType == 'EXISTING_LOAN') {
      loanType = '#';
    } else if (rawLoanType == 'ADDITIONAL_LOAN') {
      loanType = 'ADDITIONAL';
    }

    final String name = customer['name'] ?? customer['full_name'] ?? 'Mohan Lal';
    final String customerId = customer['customer_code'] ?? customer['customerCode'] ?? 'CUST-1005';
    final String mobileNo = customer['mobile'] ?? customer['phone'] ?? '9654321098';
    final String address = customer['address'] ?? '45, Station Road, Industrial Area';

    final String loanNo = widget.receiptData['loan_no'] ?? loan['loan_no'] ?? 'PL-2026-005';
    final String openedDate = AppConstants.formatDate(widget.receiptData['opened_date'] ?? widget.receiptData['date'] ?? loan['opened_date'] ?? '2025-09-30');

    final customerDetails = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: const BoxDecoration(
            color: AppTheme.primaryDarkTeal,
            borderRadius: BorderRadius.only(topLeft: Radius.circular(8), topRight: Radius.circular(8)),
          ),
          child: const Row(
            children: [
              Icon(Icons.person, size: 14, color: AppTheme.accentGold),
              SizedBox(width: 6),
              Text(
                'CUSTOMER DETAILS',
                style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.5),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: const BorderRadius.only(bottomLeft: Radius.circular(8), bottomRight: Radius.circular(8)),
            border: Border.all(color: AppTheme.borderLight),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _receiptImage(imageUrl: customerPhoto, width: 60, height: 72),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _infoRow('Name', name, bold: true),
                    _infoRow('Customer ID', customerId),
                    _infoRow('Mobile', mobileNo),
                    _infoRow('Address', address),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );

    final loanDetails = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: const BoxDecoration(
            color: AppTheme.primaryDarkTeal,
            borderRadius: BorderRadius.only(topLeft: Radius.circular(8), topRight: Radius.circular(8)),
          ),
          child: const Row(
            children: [
              Icon(Icons.description_outlined, size: 14, color: AppTheme.accentGold),
              SizedBox(width: 6),
              Text(
                'LOAN DETAILS',
                style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.5),
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: const BorderRadius.only(bottomLeft: Radius.circular(8), bottomRight: Radius.circular(8)),
            border: Border.all(color: AppTheme.borderLight),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _infoRow('Loan Number', loanNo, bold: true),
              _infoRow('Type', loanType),
              _infoRow('Opened Date', openedDate),
            ],
          ),
        ),
      ],
    );

    return mobile
        ? Column(
            children: [
              customerDetails,
              const SizedBox(height: 10),
              loanDetails,
            ],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(flex: 5, child: customerDetails),
              const SizedBox(width: 12),
              Expanded(flex: 4, child: loanDetails),
            ],
          );
  }

  Widget _infoRow(String label, String value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 85,
            child: Text(
              '$label ',
              style: const TextStyle(fontSize: 10.5, color: AppTheme.secondaryText),
            ),
          ),
          const Text(': ', style: TextStyle(fontSize: 10.5, color: AppTheme.secondaryText)),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 11,
                fontWeight: bold ? FontWeight.bold : FontWeight.w600,
                color: AppTheme.mainText,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // CLOSURE RECEIPT BODY
  // ============================================================

  Widget _buildClosureBody({required bool mobile}) {
    final financial = _asMap(widget.receiptData['financial']);
    final gold = _asMap(widget.receiptData['gold']);

    List releasedItems = _asList(gold['released_items']);
    if (releasedItems.isEmpty) releasedItems = _asList(widget.receiptData['collateral']);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _renderFinancialSummary([
          ['Original Principal Loan Amount', _currency(financial['principal_amount'] ?? 50000)],
          ['Accumulated Monthly Interest', _currency(financial['previous_interest'] ?? 0)],
          ['Manual Final Interest Applied', _currency(financial['manual_final_interest'] ?? 0)],
          ['Final Settlement Amount', _currency(financial['final_settlement_amount'] ?? 0)],
          ['Total Amount Paid', _currency(financial['total_paid'] ?? 55000)],
          ['FINAL PAYMENT RECEIVED', _currency(financial['final_payment'] ?? 0)],
          ['REMAINING OUTSTANDING BALANCE', 'Rs 0.00'],
        ]),

        const SizedBox(height: 12),

        // COLLATERAL HEADER
        _sectionHeader('COLLATERAL RELEASED AT CLOSURE', Icons.layers_outlined),

        const SizedBox(height: 6),

        if (mobile) _buildItemCards(releasedItems) else _buildItemTable(releasedItems),

        const SizedBox(height: 10),

        // WEIGHT SUMMARY ROW
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                const Icon(Icons.scale_outlined, size: 15, color: AppTheme.primaryDarkTeal),
                const SizedBox(width: 4),
                Text(
                  'Collateral Released at Closure: ${_weight(gold['gold_released_at_closure'] ?? 120.0)}',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.primaryDarkTeal),
                ),
              ],
            ),
            Row(
              children: [
                const Icon(Icons.diamond_outlined, size: 15, color: Color(0xFFD97706)),
                const SizedBox(width: 4),
                const Text(
                  'Remaining Pledged Gold: 0.000g',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.mainText),
                ),
              ],
            ),
          ],
        ),

        const SizedBox(height: 12),

        // STATUS BANNER
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFEAB308), Color(0xFFCA8A04)],
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
            ),
            borderRadius: BorderRadius.circular(8),
            boxShadow: const [BoxShadow(color: Color(0x20000000), blurRadius: 6)],
          ),
          child: const Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
              SizedBox(width: 8),
              Text(
                'LOAN CLOSED | ALL GOLD COLLATERAL RELEASED IN FULL',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 13, letterSpacing: 0.5),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ============================================================
  // PAWN LOAN BODY
  // ============================================================

  Widget _buildPawnLoanBody({required bool mobile}) {
    final loan = _asMap(widget.receiptData['loan']);
    final financial = _asMap(widget.receiptData['financial'] ?? widget.receiptData);

    List collateral = _asList(widget.receiptData['collateral']);
    if (collateral.isEmpty) collateral = _asList(widget.receiptData['gold_items']);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _renderFinancialSummary([
          ['Principal Loan Amount', _currency(financial['principal_amount'] ?? loan['principal_amount'])],
          ['Monthly Interest Rate', '${financial['monthly_rate'] ?? loan['interest_rate'] ?? '1.5'}% / month'],
          ['Valuation Amount', _currency(financial['valuation_amount'] ?? loan['valuation_amount'])],
        ]),
        const SizedBox(height: 12),
        _sectionHeader('PLEDGED GOLD COLLATERAL', Icons.diamond_outlined),
        const SizedBox(height: 6),
        if (mobile) _buildItemCards(collateral) else _buildItemTable(collateral),
      ],
    );
  }

  // ============================================================
  // PAYMENT BODY
  // ============================================================

  Widget _buildPaymentBody({required bool mobile}) {
    final financial = _asMap(widget.receiptData['financial'] ?? widget.receiptData);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _renderFinancialSummary([
          ['Previously Paid Principal', _currency(financial['previous_paid'])],
          ['Current Principal Payment', _currency(financial['current_payment'])],
          ['Manual Interest Paid', _currency(financial['manual_interest'])],
          ['TOTAL PAYMENT RECEIVED', _currency(financial['total_amount_received'])],
          ['REMAINING OUTSTANDING BALANCE', _currency(financial['remaining_balance'])],
        ]),
      ],
    );
  }

  // ============================================================
  // RELEASE BODY
  // ============================================================

  Widget _buildReleaseBody({required bool mobile}) {
    final financial = _asMap(widget.receiptData['financial'] ?? widget.receiptData);
    List releasedItems = _asList(widget.receiptData['released_items'] ?? widget.receiptData['collateral']);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _renderFinancialSummary([
          ['Payment Refundable / Received', _currency(financial['current_payment'])],
          ['Weight Released', _weight(financial['weight_released'])],
        ]),
        const SizedBox(height: 12),
        _sectionHeader('COLLATERAL ITEMS RELEASED', Icons.lock_open_rounded),
        const SizedBox(height: 6),
        if (mobile) _buildItemCards(releasedItems) else _buildItemTable(releasedItems),
      ],
    );
  }

  Widget _buildGenericReceiptBody({required bool mobile}) {
    return _renderFinancialSummary([
      ['Amount', _currency(widget.receiptData['amount'])],
    ]);
  }

  Widget _sectionHeader(String title, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: const BoxDecoration(
        color: AppTheme.primaryDarkTeal,
        borderRadius: BorderRadius.all(Radius.circular(6)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 15, color: AppTheme.accentGold),
          const SizedBox(width: 6),
          Text(
            title,
            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.5),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // DESKTOP ITEM TABLE
  // ============================================================

  Widget _buildItemTable(List items) {
    if (items.isEmpty) return _emptyItems();

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        border: Border.all(color: AppTheme.borderLight),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Table(
        columnWidths: const {
          0: FixedColumnWidth(54),
          1: FlexColumnWidth(2.5),
          2: FlexColumnWidth(1.0),
          3: FlexColumnWidth(0.8),
          4: FlexColumnWidth(1.2),
        },
        border: const TableBorder.symmetric(inside: BorderSide(color: AppTheme.borderLight)),
        children: [
          const TableRow(
            decoration: BoxDecoration(color: Color(0xFFF1F5F9)),
            children: [
              Padding(padding: EdgeInsets.all(6), child: Text('Photo', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold))),
              Padding(padding: EdgeInsets.all(6), child: Text('Item Name', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold))),
              Padding(padding: EdgeInsets.all(6), child: Text('Purity', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold))),
              Padding(padding: EdgeInsets.all(6), child: Text('Qty', textAlign: TextAlign.center, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold))),
              Padding(padding: EdgeInsets.all(6), child: Text('Weight (g)', textAlign: TextAlign.right, style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold))),
            ],
          ),
          ...items.map((item) {
            final imageUrl = _resolveImageUrl(item);
            final itemName = item['item_name']?.toString() ?? item['itemName']?.toString() ?? item['name']?.toString() ?? '-';
            final purity = item['purity']?.toString() ?? '22K';
            final quantity = item['quantity']?.toString() ?? '1';
            final weight = _weight(item['weight'] ?? item['pledged_weight'] ?? item['pledgedWeight']);

            return TableRow(
              children: [
                Padding(padding: const EdgeInsets.all(4), child: _receiptImage(imageUrl: imageUrl, width: 44, height: 44)),
                Padding(padding: const EdgeInsets.all(6), child: Text(itemName, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold))),
                Padding(padding: const EdgeInsets.all(6), child: Text(purity, style: const TextStyle(fontSize: 10))),
                Padding(padding: const EdgeInsets.all(6), child: Text(quantity, textAlign: TextAlign.center, style: const TextStyle(fontSize: 10))),
                Padding(padding: const EdgeInsets.all(6), child: Text(weight, textAlign: TextAlign.right, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold))),
              ],
            );
          }),
        ],
      ),
    );
  }

  Widget _buildItemCards(List items) {
    if (items.isEmpty) return _emptyItems();

    return Column(
      children: items.map((item) {
        final imageUrl = _resolveImageUrl(item);
        final itemName = item['item_name']?.toString() ?? item['itemName']?.toString() ?? item['name']?.toString() ?? '-';
        final weight = _weight(item['weight'] ?? item['pledged_weight'] ?? item['pledgedWeight']);

        return Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: AppTheme.borderLight),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            children: [
              _receiptImage(imageUrl: imageUrl, width: 50, height: 50),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(itemName, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.primaryDarkTeal)),
                    Text('Weight: $weight', style: const TextStyle(fontSize: 10, color: AppTheme.secondaryText)),
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _emptyItems() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: const Text('No pledged items listed', style: TextStyle(fontSize: 11, color: AppTheme.secondaryText)),
    );
  }

  // ============================================================
  // FINANCIAL BREAKDOWN TABLE
  // ============================================================

  Widget _renderFinancialSummary(List<List<String>> pairs) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        children: pairs.map((pair) {
          final isRemaining = pair[0].toUpperCase().contains('REMAINING') || pair[0].toUpperCase().contains('OUTSTANDING');

          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: isRemaining ? const Color(0xFFFEF08A) : Colors.transparent, // Highlight Yellow
              border: Border(bottom: BorderSide(color: AppTheme.borderLight.withValues(alpha: 0.6))),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  pair[0],
                  style: TextStyle(
                    fontSize: isRemaining ? 12 : 11,
                    fontWeight: isRemaining ? FontWeight.w900 : FontWeight.w600,
                    color: isRemaining ? const Color(0xFF854D0E) : AppTheme.mainText,
                  ),
                ),
                Text(
                  pair[1],
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: isRemaining ? 13 : 11.5,
                    fontWeight: FontWeight.w900,
                    color: isRemaining ? const Color(0xFF854D0E) : AppTheme.mainText,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  // ============================================================
  // 10 LEGAL TERMS AND CONDITIONS
  // ============================================================

  Widget _buildTermsAndConditions({required bool mobile}) {
    final conditions = [
      'It is hereby agreed that in event of loss of jewels pledge or of damage to them or any case the pawner shall not be entitled to claim that the value of the jewels his more than the value noted overleaf.',
      'The time agreed upon for redemption of this pledge is one Year.',
      'If the pledge is not redeemed within the period of redemption:\n(a) Where the pledge amount does not exceed Rs. 10000/- the pledge shall become the pawn broker\'s absolute property without being brought for auction.\n(b) Where the pledge amount exceeds Rs. 10000/- it will continue to be redeemable until sold in auction which will do a week after intimation.',
      'The rate of interest will be charged at Eighteen percent per annum. Full Month interest charge for any part a month.',
      'Pawner shall pay insurance and safe custody charges at the rate of 18% per annum on the value of Jewels.',
      'The holder or this ticket is presumed to be the person entitled to redeem this pledge.',
      'If the ticket is lost, mislaid, destroyed or stolen or fraudulently obtained from the pawner the owner shall at once apply to the pawn broker for the supply of a printed from the declaration to be made before a magistrate or judge complete it and deliver it back to the pawn broker the pawner will then have the same right and redeems as if had produced the pawn ticket.',
      'When the loan exceeds Rs. 250/- the applicant shall before applying the pawn broker cause to be publisheda notice in newspaper on two succesive days as per the pawn broker for the from declaration.',
      'The pawn broker will not be held responsible for any damage or breakage of the articles if any happened.',
      'In case of description to the security a marginal payment should immediately made toward sloan within 8 days of the posting of intimation otherwise the securities will be sold in auction at the risk of the paner.',
    ];

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // HEADER BAR
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: const BoxDecoration(
              color: AppTheme.primaryDarkTeal,
              borderRadius: BorderRadius.only(topLeft: Radius.circular(8), topRight: Radius.circular(8)),
            ),
            child: const Row(
              children: [
                Icon(Icons.description_outlined, size: 15, color: AppTheme.accentGold),
                SizedBox(width: 6),
                Text(
                  'TERMS AND CONDITIONS',
                  style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 0.5),
                ),
              ],
            ),
          ),

          // 10 POINTS
          Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              children: List.generate(conditions.length, (index) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 18,
                        height: 18,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(
                          color: AppTheme.accentGold,
                          shape: BoxShape.circle,
                        ),
                        child: Text(
                          '${index + 1}',
                          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w900, color: Colors.black),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          conditions[index],
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 9.5,
                            color: AppTheme.mainText,
                            height: 1.3,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // SIGNATURES & FOOTER
  // ============================================================

  Widget _buildSignatures({required bool mobile}) {
    final customer = _signatureBlock('Customer Signature / Thumb');
    final cashier = _signatureBlock('Authorized Officer / Cashier');

    final generatedDate = (widget.receiptData['generated_date'] ?? '08/12/2026').toString();
    final generatedTime = (widget.receiptData['generated_time'] ?? '10:56:13').toString();

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            customer,
            cashier,
          ],
        ),
        const SizedBox(height: 14),
        const Divider(color: AppTheme.borderLight, height: 1),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('Generated Date: $generatedDate', style: const TextStyle(fontSize: 8.5, color: AppTheme.secondaryText)),
            const SizedBox(width: 16),
            Text('Generated Time: $generatedTime', style: const TextStyle(fontSize: 8.5, color: AppTheme.secondaryText)),
          ],
        ),
        const SizedBox(height: 3),
        const Text(
          'Computer generated ERP receipt. Please retain this receipt for your records.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 8, color: AppTheme.secondaryText),
        ),
      ],
    );
  }

  Widget _signatureBlock(String label) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 160, height: 1, color: Colors.black87),
        const SizedBox(height: 4),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppTheme.mainText),
        ),
      ],
    );
  }
}

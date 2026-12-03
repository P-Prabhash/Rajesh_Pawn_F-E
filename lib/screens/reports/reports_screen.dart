// lib/screens/reports/reports_screen.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../../config/constants.dart';
import '../../config/theme.dart';
import '../../providers/report_provider.dart';
import '../../widgets/app_notification.dart';
import '../../widgets/gold_badge.dart';
import 'ledger_screen.dart';

class ReportsScreen extends StatefulWidget {
  final Function(
    int tab, {
    Map<String, dynamic>? initialParams,
  })? onNavigate;

  const ReportsScreen({
    super.key,
    this.onNavigate,
  });

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  static const double mobileBreakpoint = 600;
  static const double desktopBreakpoint = 1200;

  String _selectedType = 'This Month';
  DateTime? _fromDate;
  DateTime? _toDate;

  bool _isMobile(double width) => width < mobileBreakpoint;
  bool _isTablet(double width) => width >= mobileBreakpoint && width < desktopBreakpoint;
  bool _isDesktop(double width) => width >= desktopBreakpoint;

  num _toNum(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value;
    return num.tryParse(value.toString().trim()) ?? 0;
  }

  @override
  void initState() {
    super.initState();

    final now = DateTime.now();
    _fromDate = DateTime(now.year, now.month, 1);
    _toDate = DateTime(now.year, now.month, now.day);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _triggerAutoFetch();
    });
  }

  void _onTypeChanged(String type) {
    final now = DateTime.now();
    DateTime? newFrom;
    DateTime? newTo;

    switch (type) {
      case 'All':
        newFrom = null;
        newTo = null;
        break;
      case 'Today':
        newFrom = DateTime(now.year, now.month, now.day);
        newTo = DateTime(now.year, now.month, now.day);
        break;
      case 'Yesterday':
        final y = now.subtract(const Duration(days: 1));
        newFrom = DateTime(y.year, y.month, y.day);
        newTo = DateTime(y.year, y.month, y.day);
        break;
      case 'This Week':
        final startOfWeek = now.subtract(Duration(days: now.weekday - 1));
        newFrom = DateTime(startOfWeek.year, startOfWeek.month, startOfWeek.day);
        newTo = DateTime(now.year, now.month, now.day);
        break;
      case 'This Month':
        newFrom = DateTime(now.year, now.month, 1);
        newTo = DateTime(now.year, now.month, now.day);
        break;
      case 'This Year':
        newFrom = DateTime(now.year, 1, 1);
        newTo = DateTime(now.year, now.month, now.day);
        break;
      case 'Custom':
        newFrom = _fromDate ?? DateTime(now.year, now.month, 1);
        newTo = _toDate ?? DateTime(now.year, now.month, now.day);
        break;
    }

    setState(() {
      _selectedType = type;
      _fromDate = newFrom;
      _toDate = newTo;
    });

    _triggerAutoFetch();
  }

  Future<void> _pickDate({required bool isFrom}) async {
    final initial = isFrom ? (_fromDate ?? DateTime.now()) : (_toDate ?? DateTime.now());
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2050),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppTheme.darkNavy,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: AppTheme.darkNavy,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      DateTime? newFrom = _fromDate;
      DateTime? newTo = _toDate;

      if (isFrom) {
        newFrom = picked;
        if (newTo != null && newTo.isBefore(newFrom)) {
          newTo = newFrom;
        }
      } else {
        newTo = picked;
        if (newFrom != null && newTo.isBefore(newFrom)) {
          newFrom = newTo;
        }
      }

      setState(() {
        _selectedType = 'Custom';
        _fromDate = newFrom;
        _toDate = newTo;
      });

      _triggerAutoFetch();
    }
  }

  void _triggerAutoFetch() {
    final fromStr = _fromDate != null ? DateFormat('yyyy-MM-dd').format(_fromDate!) : null;
    final toStr = _toDate != null ? DateFormat('yyyy-MM-dd').format(_toDate!) : null;

    context.read<ReportProvider>().fetchReports(
          startDate: fromStr,
          endDate: toStr,
        );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReportProvider>();
    final data = provider.reportsData;

    final loansSummary = data['loans_summary'] as List? ?? [];
    final paymentsSummary = data['payments_summary'] as List? ?? [];
    final goldInventory = data['gold_inventory'] as List? ?? [];
    final topOutstanding = data['top_outstanding_customers'] as List? ?? [];

    final width = MediaQuery.of(context).size.width;
    final mobile = _isMobile(width);
    final tablet = _isTablet(width);
    final desktop = _isDesktop(width);

    return Scaffold(
      backgroundColor: AppTheme.backgroundLight,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(
            mobile ? 10 : tablet ? 14 : 20,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Navy & Gold Banner
              _buildTopBanner(
                context,
                mobile: mobile,
                tablet: tablet,
              ),

              const SizedBox(height: 8),

              // 2. Extremely Compact Date & Type Filter Row Aligned Right
              _buildFilterRow(mobile),

              SizedBox(height: mobile ? 10 : 16),

              if (provider.isLoading)
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(
                    child: CircularProgressIndicator(
                      color: AppTheme.goldPrimary,
                    ),
                  ),
                )
              else if (desktop)
                _buildDesktopGrid(
                  loansSummary,
                  paymentsSummary,
                  goldInventory,
                  topOutstanding,
                )
              else if (tablet)
                _buildTabletGrid(
                  loansSummary,
                  paymentsSummary,
                  goldInventory,
                  topOutstanding,
                )
              else
                _buildMobileLayout(
                  loansSummary,
                  paymentsSummary,
                  goldInventory,
                  topOutstanding,
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // TOP BANNER
  // ============================================================

  Widget _buildTopBanner(
    BuildContext context, {
    required bool mobile,
    required bool tablet,
  }) {
    if (mobile) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: AppTheme.darkNavy,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: AppTheme.goldPrimary,
            width: 1.2,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: AppTheme.goldPrimary.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppTheme.goldPrimary.withValues(alpha: 0.3),
                      width: 1,
                    ),
                  ),
                  child: const Icon(
                    Icons.bar_chart,
                    color: AppTheme.goldPrimary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Financial Reports & Business Intelligence',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Live aggregated metrics directly calculated by MySQL engine',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                color: Colors.white70,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const LedgerScreen(),
                        ),
                      );
                    },
                    icon: const Icon(Icons.menu_book, size: 16, color: Colors.white),
                    label: const Text('Central Ledger', style: TextStyle(color: Colors.white, fontSize: 11)),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.white54),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _printReport,
                    icon: const Icon(Icons.print, size: 16, color: AppTheme.darkNavy),
                    label: const Text('Print Report', style: TextStyle(color: AppTheme.darkNavy, fontSize: 11, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      );
    }

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: tablet ? 14 : 18,
        vertical: tablet ? 12 : 14,
      ),
      decoration: BoxDecoration(
        color: AppTheme.darkNavy,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppTheme.goldPrimary,
          width: 1.2,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: AppTheme.goldPrimary.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: AppTheme.goldPrimary.withValues(alpha: 0.3),
                width: 1,
              ),
            ),
            child: const Icon(
              Icons.bar_chart,
              color: AppTheme.goldPrimary,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Financial Reports & Business Intelligence',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.bold,
                    fontSize: tablet ? 14 : 16,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Live aggregated metrics directly calculated by MySQL engine',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          OutlinedButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const LedgerScreen(),
                ),
              );
            },
            icon: const Icon(
              Icons.menu_book,
              size: 16,
              color: Colors.white,
            ),
            label: const Text(
              'View Central Ledger',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
              ),
            ),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Colors.white54),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
          ),
          const SizedBox(width: 10),
          ElevatedButton.icon(
            onPressed: _printReport,
            icon: const Icon(
              Icons.print,
              size: 16,
              color: AppTheme.darkNavy,
            ),
            label: const Text(
              'Print Report',
              style: TextStyle(
                color: AppTheme.darkNavy,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // COMPACT FILTER ROW
  // ============================================================

  Widget _buildFilterRow(bool mobile) {
    final fromDateStr = _fromDate != null ? DateFormat('dd MMM yyyy').format(_fromDate!) : 'All';
    final toDateStr = _toDate != null ? DateFormat('dd MMM yyyy').format(_toDate!) : 'All';

    final filterControls = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // FROM DATE
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'From Date',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: AppTheme.darkNavy,
              ),
            ),
            const SizedBox(width: 5),
            InkWell(
              onTap: () => _pickDate(isFrom: true),
              borderRadius: BorderRadius.circular(6),
              child: Container(
                width: 115,
                height: 30,
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppTheme.silverBorder),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.calendar_today_outlined,
                      size: 12,
                      color: AppTheme.darkNavy,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        fromDateStr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: AppTheme.darkNavy,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),

        const SizedBox(width: 8),

        // TO DATE
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'To Date',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: AppTheme.darkNavy,
              ),
            ),
            const SizedBox(width: 5),
            InkWell(
              onTap: () => _pickDate(isFrom: false),
              borderRadius: BorderRadius.circular(6),
              child: Container(
                width: 115,
                height: 30,
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: AppTheme.silverBorder),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.calendar_today_outlined,
                      size: 12,
                      color: AppTheme.darkNavy,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        toDateStr,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: AppTheme.darkNavy,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),

        const SizedBox(width: 8),

        // TYPE DROPDOWN
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Type',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: AppTheme.darkNavy,
              ),
            ),
            const SizedBox(width: 5),
            Container(
              width: 105,
              height: 30,
              padding: const EdgeInsets.symmetric(horizontal: 7),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: AppTheme.silverBorder),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _selectedType,
                  isExpanded: true,
                  icon: const Icon(
                    Icons.keyboard_arrow_down,
                    size: 12,
                    color: AppTheme.darkNavy,
                  ),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.darkNavy,
                  ),
                  items: const [
                    DropdownMenuItem(value: 'This Month', child: Text('This Month')),
                    DropdownMenuItem(value: 'All', child: Text('All')),
                    DropdownMenuItem(value: 'Today', child: Text('Today')),
                    DropdownMenuItem(value: 'Yesterday', child: Text('Yesterday')),
                    DropdownMenuItem(value: 'This Week', child: Text('This Week')),
                    DropdownMenuItem(value: 'This Year', child: Text('This Year')),
                    DropdownMenuItem(value: 'Custom', child: Text('Custom')),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      _onTypeChanged(val);
                    }
                  },
                ),
              ),
            ),
          ],
        ),
      ],
    );

    if (mobile) {
      return Container(
        width: double.infinity,
        alignment: Alignment.centerRight,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: filterControls,
        ),
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        filterControls,
      ],
    );
  }

  // ============================================================
  // PRINT REPORT
  // ============================================================

  Future<void> _printReport() async {
    final provider = context.read<ReportProvider>();
    final data = provider.reportsData;

    final loans = data['loans_summary'] is List ? List<dynamic>.from(data['loans_summary']) : <dynamic>[];

    final payments = data['payments_summary'] is List ? List<dynamic>.from(data['payments_summary']) : <dynamic>[];

    final gold = data['gold_inventory'] is List ? List<dynamic>.from(data['gold_inventory']) : <dynamic>[];

    final outstanding = data['top_outstanding_customers'] is List ? List<dynamic>.from(data['top_outstanding_customers']) : <dynamic>[];

    try {
      await Printing.layoutPdf(
        name: 'Gold_Silver_Pawn_Financial_Report.pdf',
        format: PdfPageFormat.a4,
        onLayout: (PdfPageFormat format) async {
          final pdf = pw.Document();

          final generatedAt = DateTime.now();
          final generatedDate = '${generatedAt.day.toString().padLeft(2, '0')}/'
              '${generatedAt.month.toString().padLeft(2, '0')}/'
              '${generatedAt.year}';
          final generatedTime = '${generatedAt.hour.toString().padLeft(2, '0')}:'
              '${generatedAt.minute.toString().padLeft(2, '0')}:'
              '${generatedAt.second.toString().padLeft(2, '0')}';

          String currency(dynamic value) {
            return AppConstants.formatCurrency(_toNum(value));
          }

          String weight(dynamic value) {
            return AppConstants.formatWeight(_toNum(value));
          }

          pw.Widget pdfSectionTitle(String title) {
            return pw.Container(
              width: double.infinity,
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 7,
              ),
              color: const PdfColor.fromInt(0xFF0F172A),
              child: pw.Text(
                title,
                style: const pw.TextStyle(
                  color: PdfColor.fromInt(0xFFD4AF37),
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            );
          }

          pw.Widget pdfRow(
            String label,
            String subLabel,
            String value,
          ) {
            return pw.Container(
              padding: const pw.EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 6,
              ),
              decoration: const pw.BoxDecoration(
                border: pw.Border(
                  bottom: pw.BorderSide(
                    color: PdfColor.fromInt(0xFFE5E7EB),
                    width: 0.5,
                  ),
                ),
              ),
              child: pw.Row(
                children: [
                  pw.Expanded(
                    flex: 4,
                    child: pw.Text(
                      label,
                      maxLines: 2,
                      style: const pw.TextStyle(
                        fontSize: 8.5,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ),
                  pw.Expanded(
                    flex: 3,
                    child: pw.Text(
                      subLabel,
                      maxLines: 2,
                      style: const pw.TextStyle(
                        fontSize: 7.5,
                        color: PdfColor.fromInt(0xFF64748B),
                      ),
                    ),
                  ),
                  pw.Expanded(
                    flex: 3,
                    child: pw.Text(
                      value,
                      textAlign: pw.TextAlign.right,
                      maxLines: 2,
                      style: const pw.TextStyle(
                        fontSize: 8.5,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }

          pdf.addPage(
            pw.MultiPage(
              pageFormat: PdfPageFormat.a4,
              margin: const pw.EdgeInsets.all(28),
              build: (pw.Context context) {
                return [
                  pw.Container(
                    width: double.infinity,
                    padding: const pw.EdgeInsets.all(12),
                    color: const PdfColor.fromInt(0xFF0F172A),
                    child: pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(
                              'RAJESH GOLD & PAWN SHOP',
                              style: const pw.TextStyle(
                                color: PdfColor.fromInt(0xFFD4AF37),
                                fontSize: 13,
                                fontWeight: pw.FontWeight.bold,
                              ),
                            ),
                            pw.SizedBox(height: 2),
                            pw.Text(
                              'Financial Reports & Business Intelligence',
                              style: const pw.TextStyle(
                                color: PdfColor.fromInt(0xFFFFFFFF),
                                fontSize: 9,
                              ),
                            ),
                          ],
                        ),
                        pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.end,
                          children: [
                            pw.Text(
                              'Generated: $generatedDate',
                              style: const pw.TextStyle(
                                color: PdfColor.fromInt(0xFFFFFFFF),
                                fontSize: 8,
                              ),
                            ),
                            pw.Text(
                              'Time: $generatedTime',
                              style: const pw.TextStyle(
                                color: PdfColor.fromInt(0xFF94A3B8),
                                fontSize: 7,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  pw.SizedBox(height: 14),
                  pdfSectionTitle('LOAN DISBURSEMENT BREAKDOWN'),
                  pw.SizedBox(height: 4),
                  if (loans.isEmpty)
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(8),
                      child: pw.Text('No loan data in current period', style: const pw.TextStyle(fontSize: 8)),
                    )
                  else
                    ...loans.map((item) {
                      final type = (item['loan_type'] ?? '').toString().replaceAll('_', ' ');
                      final count = item['loan_count'] ?? 0;
                      final amount = _toNum(item['total_principal']);
                      return pdfRow(
                        type.isEmpty ? 'Loan' : type,
                        '$count loans',
                        currency(amount),
                      );
                    }),
                  pw.SizedBox(height: 14),
                  pdfSectionTitle('COLLECTIONS BY PAYMENT MODE'),
                  pw.SizedBox(height: 4),
                  if (payments.isEmpty)
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(8),
                      child: pw.Text('No collection data in current period', style: const pw.TextStyle(fontSize: 8)),
                    )
                  else
                    ...payments.map((item) {
                      final mode = item['payment_mode']?.toString() ?? '-';
                      final type = item['payment_type']?.toString() ?? '-';
                      final amount = _toNum(item['total_amount']);
                      return pdfRow(
                        mode,
                        type.replaceAll('_', ' '),
                        currency(amount),
                      );
                    }),
                  pw.SizedBox(height: 14),
                  pdfSectionTitle('GOLD COLLATERAL INVENTORY STATUS'),
                  pw.SizedBox(height: 4),
                  if (gold.isEmpty)
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(8),
                      child: pw.Text('No gold items', style: const pw.TextStyle(fontSize: 8)),
                    )
                  else
                    ...gold.map((item) {
                      final status = item['status']?.toString() ?? '-';
                      final count = item['item_count'] ?? 0;
                      final weightVal = _toNum(item['total_weight']);
                      return pdfRow(
                        status,
                        '$count items',
                        weight(weightVal),
                      );
                    }),
                  pw.SizedBox(height: 14),
                  pdfSectionTitle('TOP OUTSTANDING BORROWERS'),
                  pw.SizedBox(height: 4),
                  if (outstanding.isEmpty)
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(8),
                      child: pw.Text('No outstanding borrowers', style: const pw.TextStyle(fontSize: 8)),
                    )
                  else
                    ...outstanding.map((item) {
                      final name = item['name']?.toString() ?? '-';
                      final code = item['customer_code']?.toString() ?? '-';
                      final due = _toNum(item['total_due']);
                      return pdfRow(
                        name,
                        code,
                        currency(due),
                      );
                    }),
                ];
              },
            ),
          );

          return pdf.save();
        },
      );
    } catch (e) {
      if (!mounted) return;
      AppNotification.error(
        context,
        'Unable to print report: $e',
      );
    }
  }

  // ============================================================
  // DESKTOP GRID
  // ============================================================

  Widget _buildDesktopGrid(
    List loans,
    List payments,
    List gold,
    List outstanding,
  ) {
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _buildLoansSummaryCard(loans),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _buildPaymentsSummaryCard(payments),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _buildGoldInventoryCard(gold),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _buildTopOutstandingCard(outstanding),
            ),
          ],
        ),
      ],
    );
  }

  // ============================================================
  // TABLET GRID
  // ============================================================

  Widget _buildTabletGrid(
    List loans,
    List payments,
    List gold,
    List outstanding,
  ) {
    return Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _buildLoansSummaryCard(loans),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildPaymentsSummaryCard(payments),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _buildGoldInventoryCard(gold),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _buildTopOutstandingCard(outstanding),
            ),
          ],
        ),
      ],
    );
  }

  // ============================================================
  // MOBILE LAYOUT
  // ============================================================

  Widget _buildMobileLayout(
    List loans,
    List payments,
    List gold,
    List outstanding,
  ) {
    return Column(
      children: [
        _buildLoansSummaryCard(loans, mobile: true),
        const SizedBox(height: 10),
        _buildPaymentsSummaryCard(payments, mobile: true),
        const SizedBox(height: 10),
        _buildGoldInventoryCard(gold, mobile: true),
        const SizedBox(height: 10),
        _buildTopOutstandingCard(outstanding, mobile: true),
      ],
    );
  }

  // ============================================================
  // LOANS CARD
  // ============================================================

  Widget _buildLoansSummaryCard(
    List loans, {
    bool mobile = false,
  }) {
    return _reportCard(
      title: 'LOAN DISBURSEMENT BREAKDOWN',
      icon: Icons.account_balance_wallet,
      mobile: mobile,
      child: loans.isEmpty
          ? _emptyText('No loan data in current period')
          : Column(
              children: loans.map(
                (item) {
                  final type = (item['loan_type'] ?? '').toString().replaceAll('_', ' ');
                  final count = item['loan_count'] ?? 0;
                  final amount = _toNum(item['total_principal']);

                  return _summaryRow(
                    label: type.isEmpty ? 'Loan' : type,
                    subLabel: '$count loans',
                    value: AppConstants.formatCurrency(amount),
                    valueColor: AppTheme.goldDark,
                    mobile: mobile,
                  );
                },
              ).toList(),
            ),
    );
  }

  // ============================================================
  // PAYMENTS CARD
  // ============================================================

  Widget _buildPaymentsSummaryCard(
    List payments, {
    bool mobile = false,
  }) {
    return _reportCard(
      title: 'COLLECTIONS BY PAYMENT MODE',
      icon: Icons.payments_outlined,
      mobile: mobile,
      child: payments.isEmpty
          ? _emptyText('No collection data in current period')
          : Column(
              children: payments.map(
                (item) {
                  final mode = item['payment_mode']?.toString() ?? '-';
                  final type = item['payment_type']?.toString() ?? '-';
                  final amount = _toNum(item['total_amount']);

                  return _summaryRow(
                    label: mode,
                    subLabel: type.replaceAll('_', ' '),
                    value: AppConstants.formatCurrency(amount),
                    valueColor: const Color(0xFF065F46),
                    mobile: mobile,
                  );
                },
              ).toList(),
            ),
    );
  }

  // ============================================================
  // GOLD CARD
  // ============================================================

  Widget _buildGoldInventoryCard(
    List goldInventory, {
    bool mobile = false,
  }) {
    return _reportCard(
      title: 'GOLD COLLATERAL INVENTORY STATUS',
      icon: Icons.diamond_outlined,
      mobile: mobile,
      child: goldInventory.isEmpty
          ? _emptyText('No gold items')
          : Column(
              children: goldInventory.map(
                (item) {
                  final status = item['status']?.toString() ?? '-';
                  final count = item['item_count'] ?? 0;
                  final weight = _toNum(item['total_weight']);

                  return _summaryRow(
                    labelWidget: GoldBadge(status: status),
                    subLabel: '$count items',
                    value: AppConstants.formatWeight(weight),
                    valueColor: AppTheme.darkNavy,
                    mobile: mobile,
                  );
                },
              ).toList(),
            ),
    );
  }

  // ============================================================
  // TOP OUTSTANDING CARD
  // ============================================================

  Widget _buildTopOutstandingCard(
    List outstanding, {
    bool mobile = false,
  }) {
    return _reportCard(
      title: 'TOP OUTSTANDING BORROWERS',
      icon: Icons.people_outline,
      mobile: mobile,
      child: outstanding.isEmpty
          ? _emptyText('No outstanding borrowers')
          : Column(
              children: outstanding.map(
                (item) {
                  final name = item['name']?.toString() ?? '-';
                  final code = item['customer_code']?.toString() ?? '-';
                  final due = _toNum(item['total_due']);

                  return _summaryRow(
                    label: name,
                    subLabel: code,
                    value: AppConstants.formatCurrency(due),
                    valueColor: AppTheme.goldDark,
                    mobile: mobile,
                  );
                },
              ).toList(),
            ),
    );
  }

  // ============================================================
  // CARD CONTAINER WIDGET
  // ============================================================

  Widget _reportCard({
    required String title,
    required IconData icon,
    required Widget child,
    bool mobile = false,
  }) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(mobile ? 12 : 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppTheme.silverBorder,
          width: 0.8,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: AppTheme.goldPrimary.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppTheme.goldPrimary.withValues(alpha: 0.3),
                    width: 1,
                  ),
                ),
                child: Icon(
                  icon,
                  color: AppTheme.goldDark,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.bold,
                    fontSize: mobile ? 12.5 : 13.5,
                    color: AppTheme.darkNavy,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  // ============================================================
  // SUMMARY ROW
  // ============================================================

  Widget _summaryRow({
    String? label,
    Widget? labelWidget,
    required String subLabel,
    required String value,
    Color valueColor = AppTheme.darkNavy,
    bool mobile = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: AppTheme.silverBorder,
            width: 0.6,
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: labelWidget ??
                Text(
                  label ?? '-',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: mobile ? 12 : 13,
                    color: AppTheme.darkNavy,
                  ),
                ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              subLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: mobile ? 11 : 12,
                color: AppTheme.silverDark,
              ),
            ),
          ),
          Expanded(
            flex: 4,
            child: Text(
              value,
              textAlign: TextAlign.right,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: mobile ? 12 : 13.5,
                color: valueColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyText(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Center(
        child: Text(
          text,
          style: const TextStyle(
            color: AppTheme.silverDark,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}

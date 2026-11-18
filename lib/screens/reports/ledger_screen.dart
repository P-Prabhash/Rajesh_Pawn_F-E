// lib/screens/reports/ledger_screen.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../config/constants.dart';
import '../../config/theme.dart';
import '../../models/transaction.dart';
import '../../providers/mobile_title_provider.dart';
import '../../providers/report_provider.dart';
import '../../services/ledger_print_service.dart';
import '../../widgets/app_notification.dart';
import '../../widgets/swipe_back_detector.dart';

class LedgerScreen extends StatefulWidget {
  final VoidCallback? onBack;

  const LedgerScreen({
    super.key,
    this.onBack,
  });

  @override
  State<LedgerScreen> createState() => _LedgerScreenState();
}

class _LedgerScreenState extends State<LedgerScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _horizontalController = ScrollController();
  final ScrollController _verticalController = ScrollController();

  String _selectedStaff = 'ALL';
  String _selectedModule = 'ALL';
  String _selectedEventType = 'ALL';
  DateTime? _fromDate;
  DateTime? _toDate;

  int _currentPage = 1;
  int _rowsPerPage = 10;

  // Fallback Staff Members list for filter
  static const List<Map<String, String>> _fallbackStaffList = [
    {'name': 'All Staff', 'id': 'ALL', 'role': ''},
    {'name': 'Admin', 'id': 'ADM-001', 'role': 'Administrator'},
    {'name': 'Ramesh S', 'id': 'STF-001', 'role': 'Loan Officer'},
    {'name': 'Karthik M', 'id': 'STF-002', 'role': 'Cashier'},
    {'name': 'Priya R', 'id': 'STF-003', 'role': 'Manager'},
    {'name': 'Suresh V', 'id': 'STF-004', 'role': 'Loan Officer'},
    {'name': 'Rakesh K', 'id': 'STF-005', 'role': 'Cashier'},
  ];

  // Modules list for filter
  static const List<Map<String, String>> _modulesList = [
    {'label': 'All Modules', 'value': 'ALL'},
    {'label': 'Customers', 'value': 'Customers'},
    {'label': 'Gold Inventory', 'value': 'Gold'},
    {'label': 'Pawn Loans', 'value': 'Loans'},
    {'label': 'Payments', 'value': 'Payments'},
    {'label': 'Releases', 'value': 'Releases'},
    {'label': 'Receipts', 'value': 'Receipts'},
    {'label': 'User Management', 'value': 'User Management'},
  ];

  // Event Types list for filter
  static const List<Map<String, String>> _eventTypes = [
    {'label': 'All Event Types', 'value': 'ALL'},
    {'label': 'Customer Created', 'value': 'CUSTOMER_CREATED'},
    {'label': 'Gold Item Added', 'value': 'GOLD_ITEM_ADDED'},
    {'label': 'Loan Created', 'value': 'LOAN_CREATED'},
    {'label': 'Loan Updated', 'value': 'ADDITIONAL_LOAN'},
    {'label': 'Loan Closed', 'value': 'LOAN_CLOSED'},
    {'label': 'Partial Payment', 'value': 'PARTIAL_PAYMENT'},
    {'label': 'Interest Payment', 'value': 'FINAL_MANUAL_INTEREST'},
    {'label': 'Full Payment', 'value': 'FULL_PAYMENT'},
    {'label': 'Final Settlement', 'value': 'FINAL_SETTLEMENT'},
    {'label': 'Gold Released', 'value': 'FULL_RELEASE'},
    {'label': 'User Created', 'value': 'USER_CREATED'},
    {'label': 'Manual Ledger Entry', 'value': 'MANUAL_LEDGER_ENTRY'},
  ];

  // Breakpoints
  static const double mobileBreakpoint = 600;
  static const double desktopBreakpoint = 1200;

  bool _isMobile(double width) => width < mobileBreakpoint;
  bool _isTablet(double width) => width >= mobileBreakpoint && width < desktopBreakpoint;

  num _toNum(dynamic value) {
    if (value == null) return 0;
    if (value is num) return value;
    return num.tryParse(value.toString().trim()) ?? 0;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<MobileTitleProvider>().setTitle('Central Ledger');
      context.read<ReportProvider>().fetchStaffList();
      _fetchLedgerData();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _horizontalController.dispose();
    _verticalController.dispose();
    super.dispose();
  }

  void _fetchLedgerData() {
    final fromStr = _fromDate != null ? DateFormat('yyyy-MM-dd').format(_fromDate!) : null;
    final toStr = _toDate != null ? DateFormat('yyyy-MM-dd').format(_toDate!) : null;

    context.read<ReportProvider>().fetchCentralLedger(
          search: _searchCtrl.text.trim().isEmpty ? null : _searchCtrl.text.trim(),
          staffId: _selectedStaff == 'ALL' ? null : _selectedStaff,
          moduleName: _selectedModule == 'ALL' ? null : _selectedModule,
          eventType: _selectedEventType == 'ALL' ? null : _selectedEventType,
          startDate: fromStr,
          endDate: toStr,
          page: _currentPage,
          limit: _rowsPerPage,
        );
  }

  // Filter local transactions if needed as client fallback
  List<LoanTransaction> _getFilteredTransactions(List<LoanTransaction> all) {
    return all.where((t) {
      if (_selectedStaff != 'ALL') {
        final staffMatch = t.staffId == _selectedStaff ||
            t.staffName.toLowerCase().contains(_selectedStaff.toLowerCase()) ||
            (_selectedStaff == 'ADM-001' && t.staffName.toLowerCase().contains('admin'));
        if (!staffMatch) return false;
      }

      if (_selectedEventType != 'ALL') {
        if (t.transactionType.toUpperCase() != _selectedEventType.toUpperCase()) {
          return false;
        }
      }

      final query = _searchCtrl.text.trim().toLowerCase();
      if (query.isNotEmpty) {
        final matchTx = t.transactionCode.toLowerCase().contains(query);
        final matchCust = (t.customerName ?? '').toLowerCase().contains(query) ||
            (t.customerCode ?? '').toLowerCase().contains(query);
        final matchLoan = (t.loanNo ?? '').toLowerCase().contains(query);
        final matchStaff = t.staffName.toLowerCase().contains(query) || t.staffId.toLowerCase().contains(query);
        final matchRemarks = (t.remarks ?? '').toLowerCase().contains(query);
        if (!matchTx && !matchCust && !matchLoan && !matchStaff && !matchRemarks) {
          return false;
        }
      }

      if (_fromDate != null || _toDate != null) {
        DateTime? txDate = DateTime.tryParse(t.date);
        if (txDate != null) {
          if (_fromDate != null && txDate.isBefore(DateTime(_fromDate!.year, _fromDate!.month, _fromDate!.day))) {
            return false;
          }
          if (_toDate != null && txDate.isAfter(DateTime(_toDate!.year, _toDate!.month, _toDate!.day, 23, 59, 59))) {
            return false;
          }
        }
      }

      return true;
    }).toList();
  }

  // ============================================================
  // PRINT LEDGER
  // ============================================================

  Future<void> _printLedger(List<LoanTransaction> filtered) async {
    try {
      await LedgerPrintService.printLedger(
        transactions: filtered,
        search: _searchCtrl.text.trim(),
        transactionType: _selectedEventType,
      );
    } catch (e) {
      if (!mounted) return;
      AppNotification.error(context, 'Unable to print ledger: $e');
    }
  }

  // ============================================================
  // EXPORT CSV / EXCEL
  // ============================================================

  void _exportLedger(List<LoanTransaction> filtered, String format) {
    if (filtered.isEmpty) {
      AppNotification.warning(context, 'No transactions available to export.');
      return;
    }

    final StringBuffer csv = StringBuffer();
    csv.writeln('Tx Code,Event Type,Staff Name,Staff ID,Customer Name,Customer Code,Loan No,Amount (INR),Weight (g),Date,Time,Remarks');

    for (final t in filtered) {
      csv.writeln(
        '"${t.transactionCode}",'
        '"${t.humanReadableType}",'
        '"${t.staffName}",'
        '"${t.staffId}",'
        '"${t.customerName ?? ''}",'
        '"${t.customerCode ?? ''}",'
        '"${t.loanNo ?? ''}",'
        '${t.amount},'
        '${t.weight},'
        '"${t.date}",'
        '"${t.time}",'
        '"${(t.remarks ?? '').replaceAll('"', '""')}"',
      );
    }

    AppNotification.success(
      context,
      'Exported ${filtered.length} transactions as $format successfully.',
    );
  }

  // ============================================================
  // BUILD MAIN
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ReportProvider>();
    final rawTransactions = provider.ledgerTransactions;
    final filteredTransactions = _getFilteredTransactions(rawTransactions);
    final pagination = provider.ledgerPagination;
    final summaryData = provider.ledgerSummary;

    final width = MediaQuery.of(context).size.width;
    final mobile = _isMobile(width);
    final tablet = _isTablet(width);

    // Pagination calculations from backend or local list
    final totalRecords = int.tryParse(pagination['totalRecords']?.toString() ?? '') ?? filteredTransactions.length;
    final totalPages = int.tryParse(pagination['totalPages']?.toString() ?? '') ?? ((totalRecords / _rowsPerPage).ceil().clamp(1, 9999));
    final safePage = _currentPage.clamp(1, totalPages > 0 ? totalPages : 1);
    final startIndex = (safePage - 1) * _rowsPerPage;
    final endIndex = (startIndex + _rowsPerPage).clamp(0, totalRecords);

    // Paginated items
    final paginatedList = (pagination['page'] != null && rawTransactions.length <= _rowsPerPage)
        ? filteredTransactions
        : (startIndex < filteredTransactions.length
            ? filteredTransactions.sublist(startIndex, (startIndex + _rowsPerPage).clamp(0, filteredTransactions.length))
            : filteredTransactions);

    return SwipeBackDetector(
      enabled: mobile,
      onSwipeBack: widget.onBack,
      child: Scaffold(
        backgroundColor: AppTheme.backgroundLight,
        body: SafeArea(
          child: Column(
            children: [
              // TOP TITLE BANNER
              _buildHeaderBanner(context, mobile: mobile),

              // WORKSPACE CONTENT
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(mobile ? 10 : (tablet ? 14 : 20)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. FILTERS ROW
                      _buildFiltersSection(context, filteredTransactions, mobile: mobile, tablet: tablet),

                      const SizedBox(height: 14),

                      // 2. STAFF MONITORING KPI CARDS
                      _buildStaffKpiGrid(filteredTransactions, summaryData, mobile: mobile, tablet: tablet),

                      const SizedBox(height: 16),

                      // 3. MAIN TRANSACTION TABLE / CARDS
                      if (provider.isLoading)
                        Padding(
                          padding: const EdgeInsets.all(60),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const CircularProgressIndicator(color: AppTheme.goldPrimary),
                                const SizedBox(height: 14),
                                Text(
                                  'Loading ledger transactions...',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.darkNavy,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else if (provider.errorMessage != null && provider.errorMessage!.isNotEmpty)
                        _buildErrorState(provider.errorMessage!)
                      else if (filteredTransactions.isEmpty)
                        _buildEmptyState()
                      else
                        Column(
                          children: [
                            if (mobile || tablet)
                              _buildMobileCardList(paginatedList, tablet: tablet)
                            else
                              _buildDesktopTable(paginatedList),

                            const SizedBox(height: 12),

                            // 4. PAGINATION FOOTER
                            _buildPaginationFooter(
                              totalRecords: totalRecords,
                              startIndex: startIndex,
                              endIndex: endIndex,
                              currentPage: safePage,
                              maxPages: totalPages,
                              mobile: mobile,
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
    );
  }

  // ============================================================
  // CENTRAL LEDGER HEADER BANNER
  // ============================================================

  Widget _buildHeaderBanner(BuildContext context, {required bool mobile}) {
    if (mobile) return const SizedBox.shrink();
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: mobile ? 12 : 20,
        vertical: mobile ? 12 : 16,
      ),
      decoration: const BoxDecoration(
        color: AppTheme.darkNavy,
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back to Reports',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            icon: const Icon(Icons.arrow_back, color: Colors.white70),
            onPressed: () {
              if (widget.onBack != null) {
                widget.onBack!();
              } else if (Navigator.of(context).canPop()) {
                Navigator.of(context).pop();
              }
            },
          ),
          const SizedBox(width: 6),
          Container(
            width: mobile ? 36 : 40,
            height: mobile ? 36 : 40,
            decoration: BoxDecoration(
              color: AppTheme.goldPrimary,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.bar_chart_rounded,
              color: AppTheme.darkNavy,
              size: mobile ? 20 : 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Central Financial & Collateral Transaction Ledger',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: mobile ? 14 : 17,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Complete audit trail of all financial disbursements, payments, collateral releases and staff activities.',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.75),
                    fontSize: mobile ? 10.5 : 12,
                  ),
                ),
              ],
            ),
          ),
          if (!mobile) ...[
            const SizedBox(width: 16),
            Row(
              children: [
                const Icon(Icons.home, size: 14, color: Colors.white70),
                const SizedBox(width: 4),
                Text(
                  'Home  >  Reports  >  Central Ledger',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    color: Colors.white70,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ============================================================
  // SEARCH & FILTERS SECTION
  // ============================================================

  Widget _buildFiltersSection(
    BuildContext context,
    List<LoanTransaction> filtered, {
    required bool mobile,
    required bool tablet,
  }) {
    final providerStaffList = context.watch<ReportProvider>().staffList;
    final staffDropdownItems = providerStaffList.isNotEmpty ? providerStaffList : _fallbackStaffList;

    final searchInput = TextField(
      controller: _searchCtrl,
      maxLines: 1,
      textInputAction: TextInputAction.search,
      decoration: const InputDecoration(
        hintText: 'Search transaction, loan, customer, staff...',
        prefixIcon: Icon(Icons.search, color: AppTheme.goldDark, size: 19),
        contentPadding: EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      ),
      onChanged: (_) {
        setState(() => _currentPage = 1);
        _fetchLedgerData();
      },
    );

    final staffDropdown = Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.silverBorder),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: staffDropdownItems.any((s) => s['id'] == _selectedStaff) ? _selectedStaff : 'ALL',
          isExpanded: true,
          icon: const Icon(Icons.keyboard_arrow_down, color: AppTheme.darkNavy, size: 20),
          items: staffDropdownItems.map((s) {
            return DropdownMenuItem<String>(
              value: s['id'],
              child: Row(
                children: [
                  const Icon(Icons.group_outlined, size: 16, color: AppTheme.goldDark),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      s['id'] == 'ALL' ? s['name']! : '${s['name']} (${s['id']})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.darkNavy,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
          onChanged: (val) {
            if (val != null) {
              setState(() {
                _selectedStaff = val;
                _currentPage = 1;
              });
              _fetchLedgerData();
            }
          },
        ),
      ),
    );

    final moduleDropdown = Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.silverBorder),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _selectedModule,
          isExpanded: true,
          icon: const Icon(Icons.keyboard_arrow_down, color: AppTheme.darkNavy, size: 20),
          items: _modulesList.map((m) {
            return DropdownMenuItem<String>(
              value: m['value'],
              child: Row(
                children: [
                  const Icon(Icons.folder_outlined, size: 16, color: AppTheme.goldDark),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      m['label']!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.darkNavy,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
          onChanged: (val) {
            if (val != null) {
              setState(() {
                _selectedModule = val;
                _currentPage = 1;
              });
              _fetchLedgerData();
            }
          },
        ),
      ),
    );

    final eventDropdown = Container(
      height: 42,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.silverBorder),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _selectedEventType,
          isExpanded: true,
          icon: const Icon(Icons.keyboard_arrow_down, color: AppTheme.darkNavy, size: 20),
          items: _eventTypes.map((e) {
            return DropdownMenuItem<String>(
              value: e['value'],
              child: Row(
                children: [
                  const Icon(Icons.list_alt_rounded, size: 16, color: AppTheme.silverDark),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      e['label']!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.darkNavy,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
          onChanged: (val) {
            if (val != null) {
              setState(() {
                _selectedEventType = val;
                _currentPage = 1;
              });
              _fetchLedgerData();
            }
          },
        ),
      ),
    );

    final fromDateBtn = OutlinedButton.icon(
      onPressed: () async {
        final date = await showDatePicker(
          context: context,
          initialDate: _fromDate ?? DateTime.now(),
          firstDate: DateTime(2020),
          lastDate: DateTime(2030),
        );
        if (date != null) {
          setState(() {
            _fromDate = date;
            _currentPage = 1;
          });
          _fetchLedgerData();
        }
      },
      icon: const Icon(Icons.calendar_month, size: 16, color: AppTheme.darkNavy),
      label: Text(
        _fromDate != null ? DateFormat('dd MMM yyyy').format(_fromDate!) : 'From Date',
        style: GoogleFonts.plusJakartaSans(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppTheme.darkNavy),
      ),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 42),
        side: const BorderSide(color: AppTheme.silverBorder),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );

    final toDateBtn = OutlinedButton.icon(
      onPressed: () async {
        final date = await showDatePicker(
          context: context,
          initialDate: _toDate ?? DateTime.now(),
          firstDate: DateTime(2020),
          lastDate: DateTime(2030),
        );
        if (date != null) {
          setState(() {
            _toDate = date;
            _currentPage = 1;
          });
          _fetchLedgerData();
        }
      },
      icon: const Icon(Icons.calendar_month, size: 16, color: AppTheme.darkNavy),
      label: Text(
        _toDate != null ? DateFormat('dd MMM yyyy').format(_toDate!) : 'To Date',
        style: GoogleFonts.plusJakartaSans(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppTheme.darkNavy),
      ),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(0, 42),
        side: const BorderSide(color: AppTheme.silverBorder),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );

    final printBtn = ElevatedButton.icon(
      onPressed: () => _printLedger(filtered),
      icon: const Icon(Icons.print, size: 17, color: AppTheme.goldPrimary),
      label: const Text('Print', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
      style: ElevatedButton.styleFrom(
        minimumSize: const Size(0, 42),
        backgroundColor: AppTheme.darkNavy,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );

    final exportBtn = PopupMenuButton<String>(
      onSelected: (fmt) => _exportLedger(filtered, fmt),
      itemBuilder: (ctx) => [
        const PopupMenuItem(value: 'PDF', child: Row(children: [Icon(Icons.picture_as_pdf, size: 18, color: Colors.red), SizedBox(width: 8), Text('Export as PDF')])),
        const PopupMenuItem(value: 'Excel (CSV)', child: Row(children: [Icon(Icons.table_chart, size: 18, color: Colors.green), SizedBox(width: 8), Text('Export as Excel (CSV)')])),
      ],
      child: Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppTheme.silverBorder),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.file_download_outlined, size: 18, color: AppTheme.darkNavy),
            SizedBox(width: 6),
            Text('Export', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.darkNavy)),
            SizedBox(width: 4),
            Icon(Icons.keyboard_arrow_down, size: 18, color: AppTheme.darkNavy),
          ],
        ),
      ),
    );

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(mobile ? 10 : 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.silverBorder, width: 0.8),
        boxShadow: const [BoxShadow(color: Color(0x05000000), blurRadius: 6, offset: Offset(0, 2))],
      ),
      child: mobile
          ? Column(
              children: [
                searchInput,
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: staffDropdown),
                    const SizedBox(width: 8),
                    Expanded(child: moduleDropdown),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: eventDropdown),
                    const SizedBox(width: 8),
                    Expanded(child: fromDateBtn),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: toDateBtn),
                    const SizedBox(width: 8),
                    Expanded(child: printBtn),
                  ],
                ),
                const SizedBox(height: 8),
                exportBtn,
              ],
            )
          : Row(
              children: [
                Expanded(flex: 3, child: searchInput),
                const SizedBox(width: 8),
                Expanded(flex: 2, child: staffDropdown),
                const SizedBox(width: 8),
                Expanded(flex: 2, child: moduleDropdown),
                const SizedBox(width: 8),
                Expanded(flex: 2, child: eventDropdown),
                const SizedBox(width: 8),
                fromDateBtn,
                const SizedBox(width: 8),
                toDateBtn,
                const SizedBox(width: 8),
                printBtn,
                const SizedBox(width: 8),
                exportBtn,
              ],
            ),
    );
  }

  // ============================================================
  // STAFF MONITORING KPI CARDS
  // ============================================================

  Widget _buildStaffKpiGrid(
    List<LoanTransaction> filtered,
    Map<String, dynamic> summaryData, {
    required bool mobile,
    required bool tablet,
  }) {
    int loansCreated = int.tryParse(summaryData['loansCreated']?.toString() ?? '') ?? 0;
    int loansClosed = int.tryParse(summaryData['loansClosed']?.toString() ?? '') ?? 0;
    int customersAdded = int.tryParse(summaryData['customersCreated']?.toString() ?? '') ?? 0;
    int activeStaffCount = int.tryParse(summaryData['activeStaff']?.toString() ?? '') ?? 0;
    double amountDisbursed = _toNum(summaryData['amountDisbursed']).toDouble();
    double totalCollection = _toNum(summaryData['totalCollection']).toDouble();

    if (summaryData.isEmpty) {
      final Set<String> uniqueStaff = {};
      loansCreated = 0;
      loansClosed = 0;
      customersAdded = 0;
      amountDisbursed = 0.0;
      totalCollection = 0.0;

      for (final t in filtered) {
        uniqueStaff.add(t.staffId);

        final type = t.transactionType.toUpperCase();
        if (type == 'LOAN_CREATED' || type == 'NEW_LOAN' || type == 'EXISTING_LOAN_CREATED' || type == 'ADDITIONAL_LOAN') {
          loansCreated++;
          amountDisbursed += _toNum(t.amount).toDouble();
        } else if (type == 'LOAN_CLOSED' || type == 'CLOSURE') {
          loansClosed++;
        } else if (type == 'CUSTOMER_CREATED') {
          customersAdded++;
        } else if (type == 'PAYMENT' || type == 'FULL_PAYMENT' || type == 'PARTIAL_PAYMENT' || type == 'FINAL_SETTLEMENT' || type == 'FINAL_MANUAL_INTEREST') {
          totalCollection += _toNum(t.amount).toDouble();
        }
      }

      activeStaffCount = _selectedStaff == 'ALL' ? uniqueStaff.length.clamp(1, 99) : 1;
    }

    int goldItemsAdded = int.tryParse(summaryData['goldItemsAdded']?.toString() ?? '') ?? 0;
    if (summaryData.isEmpty) {
      for (final t in filtered) {
        if (t.transactionType.toUpperCase() == 'GOLD_ITEM_ADDED') {
          goldItemsAdded++;
        }
      }
    }

    final kpis = [
      _StaffKpiData('Active Staff', '$activeStaffCount', Icons.group_rounded, const Color(0xFF2563EB), const Color(0xFFEFF6FF), const Color(0xFF3B82F6)),
      _StaffKpiData('Customers Added', '$customersAdded', Icons.person_add_alt_1_rounded, const Color(0xFF16A34A), const Color(0xFFF0FDF4), const Color(0xFF22C55E)),
      _StaffKpiData('Gold Items Added', '$goldItemsAdded', Icons.grid_view_rounded, const Color(0xFFD97706), const Color(0xFFFFFBEB), const Color(0xFFD97706)),
      _StaffKpiData('Loans Created', '$loansCreated', Icons.monetization_on_rounded, const Color(0xFFD97706), const Color(0xFFFEF3C7), const Color(0xFFF59E0B)),
      _StaffKpiData('Loans Closed', '$loansClosed', Icons.check_circle_outline_rounded, const Color(0xFF9333EA), const Color(0xFFF3E8FF), const Color(0xFFA855F7)),
      _StaffKpiData('Amount Disbursed', AppConstants.formatCurrency(amountDisbursed), Icons.currency_rupee_rounded, const Color(0xFFE11D48), const Color(0xFFFFE4E6), const Color(0xFFF43F5E)),
      _StaffKpiData('Total Collection', AppConstants.formatCurrency(totalCollection), Icons.payments_outlined, const Color(0xFF059669), const Color(0xFFD1FAE5), const Color(0xFF10B981)),
    ];

    if (mobile) {
      return GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          childAspectRatio: 1.5,
        ),
        itemCount: kpis.length,
        itemBuilder: (context, idx) => _buildSingleKpiCard(kpis[idx], compact: true),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (tablet) {
          return GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 2.2,
            ),
            itemCount: kpis.length,
            itemBuilder: (context, idx) => _buildSingleKpiCard(kpis[idx], compact: true),
          );
        }

        return Row(
          children: List.generate(kpis.length, (idx) {
            final kpi = kpis[idx];
            return Expanded(
              child: Container(
                margin: EdgeInsets.only(
                  right: idx == kpis.length - 1 ? 0 : 10,
                ),
                child: _buildSingleKpiCard(kpi),
              ),
            );
          }),
        );
      },
    );
  }

  Widget _buildSingleKpiCard(_StaffKpiData kpi, {bool compact = false}) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 12, vertical: compact ? 8 : 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: kpi.accentColor.withValues(alpha: 0.35), width: 1.0),
        boxShadow: const [BoxShadow(color: Color(0x04000000), blurRadius: 4, offset: Offset(0, 2))],
      ),
      child: Row(
        children: [
          Container(
            width: compact ? 32 : 36,
            height: compact ? 32 : 36,
            decoration: BoxDecoration(
              color: kpi.bgColor,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(kpi.icon, color: kpi.iconColor, size: compact ? 18 : 20),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    kpi.value,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: compact ? 13 : 15,
                      fontWeight: FontWeight.w900,
                      color: AppTheme.darkNavy,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  kpi.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: compact ? 9.5 : 10.5,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // DESKTOP TRANSACTION TABLE
  // ============================================================

  Widget _buildDesktopTable(List<LoanTransaction> transactions) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.silverBorder, width: 0.8),
        boxShadow: const [BoxShadow(color: Color(0x05000000), blurRadius: 6, offset: Offset(0, 2))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final double tableWidth = constraints.maxWidth > 1280.0 ? constraints.maxWidth : 1280.0;

            return SingleChildScrollView(
              controller: _horizontalController,
              scrollDirection: Axis.horizontal,
              physics: const AlwaysScrollableScrollPhysics(),
              child: SizedBox(
                width: tableWidth,
                child: Column(
                  children: [
                    // TABLE HEADER ROW (DARK NAVY #10192D)
                    Container(
                      height: 48,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: const BoxDecoration(
                        color: AppTheme.darkNavy,
                      ),
                      child: Row(
                        children: const [
                          SizedBox(width: 170, child: Text('Tx Code', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 12))),
                          SizedBox(width: 140, child: Text('Event Type', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 12))),
                          SizedBox(width: 130, child: Text('Staff Name', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 12))),
                          SizedBox(width: 80, child: Text('Staff ID', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 12))),
                          SizedBox(width: 150, child: Text('Customer', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 12))),
                          SizedBox(width: 120, child: Text('Loan No', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 12))),
                          SizedBox(width: 110, child: Text('Amount', textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 12))),
                          SizedBox(width: 80, child: Text('Weight', textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 12))),
                          SizedBox(width: 130, child: Text('Date & Time', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 12))),
                          Expanded(child: Text('Remarks', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 12))),
                          SizedBox(width: 90, child: Center(child: Text('Action', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white, fontSize: 12)))),
                        ],
                      ),
                    ),

                    // TABLE ROWS LIST
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: transactions.length,
                      separatorBuilder: (_, __) => const Divider(height: 1, color: AppTheme.silverBorder),
                      itemBuilder: (context, index) {
                        final t = transactions[index];
                        final amount = _toNum(t.amount);
                        final weight = _toNum(t.weight);

                        return Container(
                          height: 54,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          color: index.isEven ? Colors.white : AppTheme.silverLight.withValues(alpha: 0.3),
                          child: Row(
                            children: [
                              // 1. TX CODE
                              SizedBox(
                                width: 170,
                                child: Text(
                                  t.transactionCode,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 11.5,
                                    color: AppTheme.darkNavy,
                                  ),
                                ),
                              ),

                              // 2. EVENT TYPE BADGE
                              SizedBox(
                                width: 140,
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: _buildEventTypeBadge(t.transactionType, t.humanReadableType),
                                ),
                              ),

                              // 3. STAFF NAME
                              SizedBox(
                                width: 130,
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 12,
                                      backgroundColor: _getAvatarColor(t.staffName),
                                      child: Text(
                                        t.staffName.isNotEmpty ? t.staffName[0].toUpperCase() : 'S',
                                        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        t.staffName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.plusJakartaSans(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 11.5,
                                          color: AppTheme.darkNavy,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // 4. STAFF ID
                              SizedBox(
                                width: 80,
                                child: Text(
                                  t.staffId,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: const Color(0xFF64748B),
                                  ),
                                ),
                              ),

                              // 5. CUSTOMER
                              SizedBox(
                                width: 150,
                                child: Text(
                                  '${t.customerName ?? 'Customer'} (${t.customerCode ?? ''})',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.plusJakartaSans(fontSize: 11, color: AppTheme.darkNavy),
                                ),
                              ),

                              // 6. LOAN NO
                              SizedBox(
                                width: 120,
                                child: Text(
                                  t.loanNo ?? '-',
                                  style: GoogleFonts.plusJakartaSans(fontSize: 11, fontWeight: FontWeight.w600),
                                ),
                              ),

                              // 7. AMOUNT
                              SizedBox(
                                width: 110,
                                child: Text(
                                  amount > 0 ? AppConstants.formatCurrency(amount) : '-',
                                  textAlign: TextAlign.right,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 11.5,
                                    color: amount > 0 ? const Color(0xFF059669) : Colors.black87,
                                  ),
                                ),
                              ),

                              // 8. WEIGHT
                              SizedBox(
                                width: 80,
                                child: Text(
                                  weight > 0 ? AppConstants.formatWeight(weight) : '-',
                                  textAlign: TextAlign.right,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 11.5,
                                    color: weight > 0 ? AppTheme.goldDark : Colors.black87,
                                  ),
                                ),
                              ),

                              // 9. DATE & TIME
                              SizedBox(
                                width: 130,
                                child: Text(
                                  '${t.date} ${t.time}',
                                  style: GoogleFonts.plusJakartaSans(fontSize: 10.5, color: AppTheme.darkNavy),
                                ),
                              ),

                              // 10. REMARKS (EXPANDED TO FILL ALL REMAINING SPACE)
                              Expanded(
                                child: Text(
                                  _sanitizeRemark(t.remarks),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.plusJakartaSans(fontSize: 10.5, color: AppTheme.silverDark),
                                ),
                              ),

                              // 11. ACTION
                              SizedBox(
                                width: 90,
                                child: Center(
                                  child: OutlinedButton.icon(
                                    onPressed: () => _openTransactionDetailsDialog(context, t),
                                    icon: const Icon(Icons.remove_red_eye_outlined, size: 13),
                                    label: const Text('View', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold)),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: AppTheme.darkNavy,
                                      side: const BorderSide(color: AppTheme.silverBorder),
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      minimumSize: Size.zero,
                                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                    ),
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
            );
          },
        ),
      ),
    );
  }

  Widget _headerCell(String title, {required int flex, Alignment align = Alignment.centerLeft}) {
    return Expanded(
      flex: flex,
      child: Container(
        alignment: align,
        child: Text(
          title,
          style: GoogleFonts.plusJakartaSans(
            fontWeight: FontWeight.bold,
            fontSize: 12,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  // ============================================================
  // EVENT TYPE BADGES
  // ============================================================

  Widget _buildEventTypeBadge(String rawType, String displayType) {
    Color bg = const Color(0xFFF1F5F9);
    Color fg = const Color(0xFF475569);

    final type = rawType.toUpperCase();

    if (type.contains('LOAN_CREATED') || type.contains('NEW_LOAN')) {
      bg = const Color(0xFFE0F2FE);
      fg = const Color(0xFF0284C7);
    } else if (type.contains('CLOSED')) {
      bg = const Color(0xFFDCFCE7);
      fg = const Color(0xFF15803D);
    } else if (type.contains('RELEASE')) {
      bg = const Color(0xFFF3E8FF);
      fg = const Color(0xFF7E22CE);
    } else if (type.contains('PAYMENT') || type.contains('SETTLEMENT')) {
      bg = const Color(0xFFDBEAFE);
      fg = const Color(0xFF1D4ED8);
    } else if (type.contains('INTEREST') || type.contains('MANUAL')) {
      bg = const Color(0xFFECFDF5);
      fg = const Color(0xFF047857);
    } else if (type.contains('GOLD') || type.contains('ITEM')) {
      bg = const Color(0xFFFEF3C7);
      fg = const Color(0xFFB45309);
    } else if (type.contains('CUSTOMER')) {
      bg = const Color(0xFFF0FDF4);
      fg = const Color(0xFF15803D);
    } else if (type.contains('USER')) {
      bg = const Color(0xFFEFF6FF);
      fg = const Color(0xFF1D4ED8);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        displayType.toUpperCase(),
        style: GoogleFonts.plusJakartaSans(
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          color: fg,
        ),
      ),
    );
  }

  Color _getAvatarColor(String name) {
    final lower = name.toLowerCase();
    if (lower.contains('ramesh')) return const Color(0xFF2563EB);
    if (lower.contains('karthik')) return const Color(0xFF9333EA);
    if (lower.contains('priya')) return const Color(0xFFEC4899);
    if (lower.contains('suresh')) return const Color(0xFF16A34A);
    if (lower.contains('rakesh')) return const Color(0xFF0284C7);
    return AppTheme.goldDark;
  }

  String _sanitizeRemark(String? remark) {
    if (remark == null || remark.trim().isEmpty) return '-';
    return remark.replaceAll('₹', 'Rs ').replaceAll('Rs. ', 'Rs ').replaceAll('Rs.', 'Rs ').replaceAll('\uFFFD', 'Rs ');
  }

  // ============================================================
  // TABLET / MOBILE CARDS LIST
  // ============================================================

  Widget _buildMobileCardList(List<LoanTransaction> transactions, {required bool tablet}) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: transactions.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, idx) {
        final t = transactions[idx];
        final amount = _toNum(t.amount);
        final weight = _toNum(t.weight);

        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppTheme.silverBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      t.transactionCode,
                      style: GoogleFonts.plusJakartaSans(fontWeight: FontWeight.w800, fontSize: 12.5, color: AppTheme.darkNavy),
                    ),
                  ),
                  _buildEventTypeBadge(t.transactionType, t.humanReadableType),
                ],
              ),
              const SizedBox(height: 8),

              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: AppTheme.silverLight,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 11,
                      backgroundColor: _getAvatarColor(t.staffName),
                      child: Text(
                        t.staffName.isNotEmpty ? t.staffName[0].toUpperCase() : 'S',
                        style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${t.staffName} (${t.staffId})',
                      style: GoogleFonts.plusJakartaSans(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.darkNavy),
                    ),
                    const Spacer(),
                    Text(
                      t.staffRole,
                      style: GoogleFonts.plusJakartaSans(fontSize: 9.5, color: AppTheme.silverDark),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              Row(
                children: [
                  Expanded(
                    child: Text('Customer: ${t.customerName ?? '-'} (${t.customerCode ?? ''})', style: const TextStyle(fontSize: 11, color: AppTheme.darkNavy)),
                  ),
                  Text('Loan: ${t.loanNo ?? '-'}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.darkNavy)),
                ],
              ),
              const SizedBox(height: 6),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    amount > 0 ? AppConstants.formatCurrency(amount) : '-',
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w900, color: Color(0xFF059669)),
                  ),
                  Text(
                    weight > 0 ? AppConstants.formatWeight(weight) : '-',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.goldDark),
                  ),
                  Text('${t.date} ${t.time}', style: const TextStyle(fontSize: 10, color: AppTheme.silverDark)),
                  OutlinedButton.icon(
                    onPressed: () => _openTransactionDetailsDialog(context, t),
                    icon: const Icon(Icons.remove_red_eye_outlined, size: 13),
                    label: const Text('View', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold)),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  // ============================================================
  // PAGINATION FOOTER
  // ============================================================

  Widget _buildPaginationFooter({
    required int totalRecords,
    required int startIndex,
    required int endIndex,
    required int currentPage,
    required int maxPages,
    required bool mobile,
  }) {
    final showingText = 'Showing ${totalRecords > 0 ? startIndex + 1 : 0} to $endIndex of $totalRecords transactions';

    final rowsDropdown = Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppTheme.silverBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Rows per page: ', style: TextStyle(fontSize: 11, color: AppTheme.silverDark)),
          DropdownButtonHideUnderline(
            child: DropdownButton<int>(
              value: _rowsPerPage,
              isDense: true,
              icon: const Icon(Icons.keyboard_arrow_down, size: 16),
              items: const [10, 25, 50, 100].map((count) {
                return DropdownMenuItem<int>(
                  value: count,
                  child: Text('$count', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                );
              }).toList(),
              onChanged: (val) {
                if (val != null) {
                  setState(() {
                    _rowsPerPage = val;
                    _currentPage = 1;
                  });
                  _fetchLedgerData();
                }
              },
            ),
          ),
        ],
      ),
    );

    return Container(
      padding: EdgeInsets.symmetric(horizontal: mobile ? 8 : 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.silverBorder),
      ),
      child: mobile
          ? Column(
              children: [
                Text(showingText, style: const TextStyle(fontSize: 10.5, color: AppTheme.silverDark)),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _pageNavBtn('«', currentPage > 1 ? () => _changePage(1) : null),
                    _pageNavBtn('<', currentPage > 1 ? () => _changePage(currentPage - 1) : null),
                    Text('Page $currentPage of $maxPages', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                    _pageNavBtn('>', currentPage < maxPages ? () => _changePage(currentPage + 1) : null),
                    _pageNavBtn('»', currentPage < maxPages ? () => _changePage(maxPages) : null),
                  ],
                ),
                const SizedBox(height: 6),
                rowsDropdown,
              ],
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(showingText, style: GoogleFonts.plusJakartaSans(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppTheme.darkNavy)),
                Row(
                  children: [
                    _pageNavBtn('«', currentPage > 1 ? () => _changePage(1) : null),
                    const SizedBox(width: 4),
                    _pageNavBtn('<', currentPage > 1 ? () => _changePage(currentPage - 1) : null),
                    const SizedBox(width: 6),
                    ...List.generate(maxPages > 5 ? 5 : maxPages, (idx) {
                      int pageNum = idx + 1;
                      if (maxPages > 5 && currentPage > 3) {
                        pageNum = currentPage - 2 + idx;
                        if (pageNum > maxPages) pageNum = maxPages - (4 - idx);
                      }
                      final isSelected = pageNum == currentPage;
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: InkWell(
                          onTap: () => _changePage(pageNum),
                          child: Container(
                            width: 28,
                            height: 28,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isSelected ? AppTheme.darkNavy : Colors.white,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: isSelected ? AppTheme.darkNavy : AppTheme.silverBorder),
                            ),
                            child: Text(
                              '$pageNum',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: isSelected ? Colors.white : AppTheme.darkNavy,
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                    const SizedBox(width: 6),
                    _pageNavBtn('>', currentPage < maxPages ? () => _changePage(currentPage + 1) : null),
                    const SizedBox(width: 4),
                    _pageNavBtn('»', currentPage < maxPages ? () => _changePage(maxPages) : null),
                  ],
                ),
                rowsDropdown,
              ],
            ),
    );
  }

  void _changePage(int page) {
    setState(() {
      _currentPage = page;
    });
    _fetchLedgerData();
  }

  Widget _pageNavBtn(String label, VoidCallback? onTap) {
    final enabled = onTap != null;
    return InkWell(
      onTap: onTap,
      child: Container(
        width: 28,
        height: 28,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: enabled ? AppTheme.silverBorder : AppTheme.silverBorder.withValues(alpha: 0.4)),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: enabled ? AppTheme.darkNavy : AppTheme.silverDark.withValues(alpha: 0.4),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.receipt_long_outlined, size: 50, color: AppTheme.silverDark),
            const SizedBox(height: 12),
            Text(
              'No ledger records found for selected filters',
              style: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.bold, color: AppTheme.darkNavy),
            ),
            const SizedBox(height: 6),
            const Text(
              'Try adjusting the search query, staff filter, module filter, or date range.',
              style: TextStyle(fontSize: 12, color: AppTheme.silverDark),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorState(String errorMsg) {
    return Center(
      child: Container(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_rounded, size: 52, color: Colors.redAccent),
            const SizedBox(height: 12),
            Text(
              'Unable to load ledger records. Please check the server connection.',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.bold, color: AppTheme.darkNavy),
            ),
            const SizedBox(height: 6),
            Text(
              errorMsg.isNotEmpty ? errorMsg : 'Check network connectivity or API server availability.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: AppTheme.silverDark),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _fetchLedgerData,
              icon: const Icon(Icons.refresh, size: 16, color: AppTheme.darkNavy),
              label: const Text('Retry Connection', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppTheme.goldPrimary,
                foregroundColor: AppTheme.darkNavy,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // TRANSACTION DETAILS MODAL DIALOG
  // ============================================================

  void _openTransactionDetailsDialog(BuildContext context, LoanTransaction t) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        backgroundColor: Colors.white,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: AppTheme.darkNavy,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.receipt_long_rounded, color: AppTheme.goldPrimary, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Transaction Audit Details',
                            style: GoogleFonts.plusJakartaSans(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                          Text(
                            t.transactionCode,
                            style: const TextStyle(color: AppTheme.goldPrimary, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppTheme.silverLight,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppTheme.goldPrimary.withValues(alpha: 0.4)),
                      ),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: _getAvatarColor(t.staffName),
                            child: Text(
                              t.staffName.isNotEmpty ? t.staffName[0].toUpperCase() : 'S',
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('RESPONSIBLE STAFF OFFICER', style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: AppTheme.goldDark, letterSpacing: 0.5)),
                                const SizedBox(height: 2),
                                Text(
                                  '${t.staffName} (${t.staffId})',
                                  style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.bold, color: AppTheme.darkNavy),
                                ),
                                Text(
                                  'Role: ${t.staffRole}',
                                  style: const TextStyle(fontSize: 10.5, color: AppTheme.silverDark),
                                ),
                              ],
                            ),
                          ),
                          _buildEventTypeBadge(t.transactionType, t.humanReadableType),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    _detailGridRow('Event Type', t.humanReadableType, 'Payment Mode', t.paymentMode),
                    const Divider(height: 16),
                    _detailGridRow('Customer Name', t.customerName ?? '-', 'Customer Code', t.customerCode ?? '-'),
                    const Divider(height: 16),
                    _detailGridRow('Loan Account No', t.loanNo ?? '-', 'Loan Type', (t.loanType ?? '-').replaceAll('_', ' ')),
                    const Divider(height: 16),
                    _detailGridRow(
                      'Transaction Amount',
                      t.amount > 0 ? AppConstants.formatCurrency(t.amount) : '-',
                      'Pledged Weight',
                      t.weight > 0 ? AppConstants.formatWeight(t.weight) : '-',
                    ),
                    const Divider(height: 16),
                    _detailGridRow('Date', t.date, 'Time', t.time),
                    const Divider(height: 16),
                    _detailGridRow('Created By (Original)', t.createdBy ?? t.staffName, 'Last Updated By', t.updatedBy ?? t.staffName),

                    const SizedBox(height: 16),

                    const Text('Audit Remarks:', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AppTheme.darkNavy)),
                    const SizedBox(height: 4),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppTheme.silverLight,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: AppTheme.silverBorder),
                      ),
                      child: Text(
                        _sanitizeRemark(t.remarks),
                        style: const TextStyle(fontSize: 11.5, color: AppTheme.darkNavy),
                      ),
                    ),
                  ],
                ),
              ),

              Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                decoration: const BoxDecoration(
                  color: AppTheme.silverLight,
                  borderRadius: BorderRadius.vertical(bottom: Radius.circular(14)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    ElevatedButton(
                      onPressed: () => Navigator.of(ctx).pop(),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.darkNavy,
                        foregroundColor: Colors.white,
                      ),
                      child: const Text('Close Audit Window', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailGridRow(String label1, String val1, String label2, String val2) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label1, style: const TextStyle(fontSize: 10, color: AppTheme.silverDark)),
              const SizedBox(height: 2),
              Text(val1, style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.darkNavy)),
            ],
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label2, style: const TextStyle(fontSize: 10, color: AppTheme.silverDark)),
              const SizedBox(height: 2),
              Text(val2, style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.darkNavy)),
            ],
          ),
        ),
      ],
    );
  }
}

class _StaffKpiData {
  final String title;
  final String value;
  final IconData icon;
  final Color iconColor;
  final Color bgColor;
  final Color accentColor;

  const _StaffKpiData(this.title, this.value, this.icon, this.iconColor, this.bgColor, this.accentColor);
}

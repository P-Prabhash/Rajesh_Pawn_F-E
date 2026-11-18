// lib/providers/report_provider.dart

import 'package:flutter/material.dart';
import '../models/central_ledger_response.dart';
import '../models/transaction.dart';
import '../services/api_service.dart';

class ReportProvider extends ChangeNotifier {
  Map<String, dynamic> _reportsData = {};
  List<LoanTransaction> _ledgerTransactions = [];
  Map<String, dynamic> _ledgerSummary = {};
  Map<String, dynamic> _ledgerPagination = {};
  CentralLedgerResponse? _centralLedgerResponse;
  List<Map<String, String>> _staffList = [];
  bool _isLoading = false;
  String? _errorMessage;

  Map<String, dynamic> get reportsData => _reportsData;
  List<LoanTransaction> get ledgerTransactions => _ledgerTransactions;
  Map<String, dynamic> get ledgerSummary => _ledgerSummary;
  Map<String, dynamic> get ledgerPagination => _ledgerPagination;
  CentralLedgerResponse? get centralLedgerResponse => _centralLedgerResponse;
  List<Map<String, String>> get staffList => _staffList;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  Future<void> fetchReports({String? startDate, String? endDate}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _reportsData = await ApiService.getReports(startDate: startDate, endDate: endDate);
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
    }
  }

  Future<void> fetchStaffList() async {
    try {
      _staffList = await ApiService.getStaffList();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> fetchCentralLedger({
    String? search,
    String? staffId,
    String? moduleName,
    String? eventType,
    String? startDate,
    String? endDate,
    String? sort,
    int page = 1,
    int limit = 20,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final CentralLedgerResponse parsedRes = await ApiService.getCentralLedger(
        search: search,
        staffId: staffId,
        moduleName: moduleName,
        eventType: eventType,
        startDate: startDate,
        endDate: endDate,
        sort: sort,
        page: page,
        limit: limit,
      );

      final summaryData = parsedRes.summary;
      final paginationData = parsedRes.pagination;

      _centralLedgerResponse = parsedRes;
      _ledgerTransactions = parsedRes.transactions;
      _ledgerSummary = summaryData.toMap();
      _ledgerPagination = paginationData.toMap();

      _isLoading = false;
      notifyListeners();
    } catch (e, stackTrace) {
      _isLoading = false;
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      debugPrint('[LEDGER ERROR] $e\n$stackTrace');
      notifyListeners();
    }
  }

  Future<void> fetchLedger({
    int? customerId,
    int? loanId,
    String? type,
    String? startDate,
    String? endDate,
    String? search,
  }) async {
    await fetchCentralLedger(
      search: search,
      eventType: type,
      startDate: startDate,
      endDate: endDate,
    );
  }
}

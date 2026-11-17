// lib/providers/dashboard_provider.dart

import 'package:flutter/material.dart';
import '../models/dashboard_summary.dart';
import '../services/api_service.dart';

class DashboardProvider extends ChangeNotifier {
  DashboardSummary _summary = DashboardSummary();
  bool _isLoading = false;
  String? _errorMessage;

  String _filterType = 'This Month';
  DateTime? _fromDate;
  DateTime? _toDate;

  DashboardSummary get summary => _summary;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  String get filterType => _filterType;
  DateTime? get fromDate => _fromDate;
  DateTime? get toDate => _toDate;

  void setFilterState({String? type, DateTime? from, DateTime? to}) {
    if (type != null) _filterType = type;
    if (from != null) _fromDate = from;
    if (to != null) _toDate = to;
  }

  Future<void> fetchSummary({
    String? startDate,
    String? endDate,
    String? type,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _summary = await ApiService.getDashboard(
        startDate: startDate,
        endDate: endDate,
        type: type,
      );
      _isLoading = false;
      notifyListeners();
    } catch (e) {
      _isLoading = false;
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      notifyListeners();
    }
  }
}

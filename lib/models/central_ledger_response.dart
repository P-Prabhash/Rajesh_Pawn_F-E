// lib/models/central_ledger_response.dart

import 'transaction.dart';

class CentralLedgerSummary {
  final int activeStaff;
  final int customersCreated;
  final int loansCreated;
  final int loansClosed;
  final double amountDisbursed;
  final double totalCollection;

  CentralLedgerSummary({
    required this.activeStaff,
    required this.customersCreated,
    required this.loansCreated,
    required this.loansClosed,
    required this.amountDisbursed,
    required this.totalCollection,
  });

  Map<String, dynamic> toMap() {
    return {
      'activeStaff': activeStaff,
      'customersCreated': customersCreated,
      'loansCreated': loansCreated,
      'loansClosed': loansClosed,
      'amountDisbursed': amountDisbursed,
      'totalCollection': totalCollection,
    };
  }

  dynamic operator [](String key) {
    return toMap()[key];
  }

  factory CentralLedgerSummary.fromJson(Map<String, dynamic> json, {List<LoanTransaction>? fallbackTransactions}) {
    int safeInt(dynamic val) {
      if (val == null) return 0;
      if (val is int) return val;
      if (val is num) return val.toInt();
      return int.tryParse(val.toString().trim()) ?? 0;
    }

    double safeDouble(dynamic val) {
      if (val == null) return 0.0;
      if (val is double) return val;
      if (val is num) return val.toDouble();
      return double.tryParse(val.toString().trim()) ?? 0.0;
    }

    int activeStaff = safeInt(json['activeStaff'] ?? json['active_staff']);
    int customersCreated = safeInt(json['customersCreated'] ?? json['customers_created']);
    int loansCreated = safeInt(json['loansCreated'] ?? json['loans_created']);
    int loansClosed = safeInt(json['loansClosed'] ?? json['loans_closed']);
    double amountDisbursed = safeDouble(json['amountDisbursed'] ?? json['amount_disbursed']);
    double totalCollection = safeDouble(json['totalCollection'] ?? json['total_collection']);

    if (json.isEmpty && fallbackTransactions != null && fallbackTransactions.isNotEmpty) {
      final Set<String> uniqueStaff = {};
      for (final t in fallbackTransactions) {
        uniqueStaff.add(t.staffId);
        final type = t.transactionType.toUpperCase();
        if (type == 'LOAN_CREATED' || type == 'NEW_LOAN' || type == 'EXISTING_LOAN_CREATED' || type == 'ADDITIONAL_LOAN') {
          loansCreated++;
          amountDisbursed += t.amount;
        } else if (type == 'LOAN_CLOSED' || type == 'CLOSURE') {
          loansClosed++;
        } else if (type == 'CUSTOMER_CREATED') {
          customersCreated++;
        } else if (type.contains('PAYMENT') || type.contains('SETTLEMENT')) {
          totalCollection += t.amount;
        }
      }
      activeStaff = uniqueStaff.length.clamp(1, 99);
    }

    return CentralLedgerSummary(
      activeStaff: activeStaff,
      customersCreated: customersCreated,
      loansCreated: loansCreated,
      loansClosed: loansClosed,
      amountDisbursed: amountDisbursed,
      totalCollection: totalCollection,
    );
  }
}

class CentralLedgerPagination {
  final int page;
  final int limit;
  final int totalRecords;
  final int totalPages;

  CentralLedgerPagination({
    required this.page,
    required this.limit,
    required this.totalRecords,
    required this.totalPages,
  });

  Map<String, dynamic> toMap() {
    return {
      'page': page,
      'limit': limit,
      'totalRecords': totalRecords,
      'totalPages': totalPages,
    };
  }

  dynamic operator [](String key) {
    return toMap()[key];
  }

  factory CentralLedgerPagination.fromJson(Map<String, dynamic> json, {int fallbackTotal = 0}) {
    int safeInt(dynamic val, int defaultVal) {
      if (val == null) return defaultVal;
      if (val is int) return val;
      if (val is num) return val.toInt();
      return int.tryParse(val.toString().trim()) ?? defaultVal;
    }

    final page = safeInt(json['page'] ?? json['current_page'], 1);
    final limit = safeInt(json['limit'] ?? json['per_page'], 20);
    final totalRecords = safeInt(json['totalRecords'] ?? json['total_records'] ?? json['total'], fallbackTotal);
    final calculatedPages = limit > 0 ? (totalRecords / limit).ceil() : 1;
    final totalPages = safeInt(json['totalPages'] ?? json['total_pages'], calculatedPages > 0 ? calculatedPages : 1);

    return CentralLedgerPagination(
      page: page,
      limit: limit,
      totalRecords: totalRecords,
      totalPages: totalPages,
    );
  }
}

class CentralLedgerResponse {
  final List<LoanTransaction> transactions;
  final CentralLedgerSummary summary;
  final CentralLedgerPagination pagination;

  CentralLedgerResponse({
    required this.transactions,
    required this.summary,
    required this.pagination,
  });

  Map<String, dynamic> toMap() {
    return {
      'transactions': transactions.map((t) => t.toJson()).toList(),
      'summary': summary.toMap(),
      'pagination': pagination.toMap(),
    };
  }

  dynamic operator [](String key) {
    if (key == 'transactions') return transactions;
    if (key == 'summary') return summary.toMap();
    if (key == 'pagination') return pagination.toMap();
    if (key == 'data') return toMap();
    return toMap()[key];
  }

  factory CentralLedgerResponse.fromJson(dynamic json) {
    List<LoanTransaction> parsedTransactions = [];
    Map<String, dynamic> summaryMap = {};
    Map<String, dynamic> paginationMap = {};

    if (json is List) {
      parsedTransactions = json
          .where((item) => item != null)
          .map((item) => LoanTransaction.fromJson(
                item is Map ? Map<String, dynamic>.from(item) : {},
              ))
          .toList();
    } else if (json is Map) {
      final rawData = json['data'] ?? json;

      if (rawData is List) {
        parsedTransactions = rawData
            .where((item) => item != null)
            .map((item) => LoanTransaction.fromJson(
                  item is Map ? Map<String, dynamic>.from(item) : {},
                ))
            .toList();
      } else if (rawData is Map) {
        final rawTx = rawData['transactions'] ?? rawData['items'] ?? rawData['data'];
        if (rawTx is List) {
          parsedTransactions = rawTx
              .where((item) => item != null)
              .map((item) => LoanTransaction.fromJson(
                    item is Map ? Map<String, dynamic>.from(item) : {},
                  ))
              .toList();
        }

        if (rawData['summary'] is Map) {
          summaryMap = Map<String, dynamic>.from(rawData['summary']);
        }
        if (rawData['pagination'] is Map) {
          paginationMap = Map<String, dynamic>.from(rawData['pagination']);
        }
      }
    }

    return CentralLedgerResponse(
      transactions: parsedTransactions,
      summary: CentralLedgerSummary.fromJson(summaryMap, fallbackTransactions: parsedTransactions),
      pagination: CentralLedgerPagination.fromJson(paginationMap, fallbackTotal: parsedTransactions.length),
    );
  }
}

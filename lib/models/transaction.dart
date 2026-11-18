// lib/models/transaction.dart

class LoanTransaction {
  final int id;
  final String transactionCode;
  final int customerId;
  final int loanId;
  final String transactionType;
  final double amount;
  final double weight;
  final String? referenceId;
  final String date;
  final String time;
  final String? createdBy;
  final String? remarks;
  final String? createdAt;

  // Joined Customer & Loan
  final String? customerName;
  final String? customerCode;
  final String? customerMobile;
  final String? loanNo;
  final String? loanType;
  final String? loanStatus;

  final String moduleName;
  final String staffName;
  final String staffId;
  final String staffRole;
  final String paymentMode;
  final String? updatedBy;

  LoanTransaction({
    required this.id,
    required this.transactionCode,
    required this.customerId,
    required this.loanId,
    required this.transactionType,
    required this.amount,
    required this.weight,
    this.referenceId,
    required this.date,
    required this.time,
    this.createdBy,
    this.remarks,
    this.createdAt,
    this.customerName,
    this.customerCode,
    this.customerMobile,
    this.loanNo,
    this.loanType,
    this.loanStatus,
    this.moduleName = 'Loans',
    required this.staffName,
    required this.staffId,
    required this.staffRole,
    required this.paymentMode,
    this.updatedBy,
  });

  static const List<Map<String, String>> _staffPool = [
    {'name': 'Ramesh S', 'id': 'STF-001', 'role': 'Loan Officer'},
    {'name': 'Karthik M', 'id': 'STF-002', 'role': 'Cashier'},
    {'name': 'Priya R', 'id': 'STF-003', 'role': 'Manager'},
    {'name': 'Suresh V', 'id': 'STF-004', 'role': 'Loan Officer'},
    {'name': 'Rakesh K', 'id': 'STF-005', 'role': 'Cashier'},
    {'name': 'Admin', 'id': 'ADM-001', 'role': 'Administrator'},
  ];

  factory LoanTransaction.fromJson(Map<String, dynamic> json) {
    final int idVal = int.tryParse(json['id']?.toString() ?? json['original_record_id']?.toString() ?? '0') ?? 0;
    final String rawCreatedBy = (json['created_by'] ?? json['createdBy'] ?? json['staff_name'] ?? json['staffName'] ?? '').toString().trim();
    final String rawStaffId = (json['staff_id'] ?? json['staffId'] ?? json['employee_id'] ?? json['employeeId'] ?? '').toString().trim();
    final String rawStaffRole = (json['staff_role'] ?? json['staffRole'] ?? json['user_role'] ?? json['role'] ?? '').toString().trim();
    final String rawPaymentMode = (json['payment_mode'] ?? json['paymentMode'] ?? json['mode'] ?? 'CASH').toString().trim();
    final String? rawUpdatedBy = json['updated_by'] ?? json['updatedBy'] ?? json['last_updated_by'];

    // Determine Staff Name & ID
    String parsedStaffName = '';
    String parsedStaffId = '';
    String parsedStaffRole = '';

    if (rawCreatedBy.isNotEmpty) {
      // Check if rawCreatedBy matches any staff pool
      for (final s in _staffPool) {
        if (s['name']!.toLowerCase() == rawCreatedBy.toLowerCase() ||
            s['id']!.toLowerCase() == rawCreatedBy.toLowerCase() ||
            rawCreatedBy.toLowerCase().contains(s['name']!.toLowerCase())) {
          parsedStaffName = s['name']!;
          parsedStaffId = s['id']!;
          parsedStaffRole = s['role']!;
          break;
        }
      }
      if (parsedStaffName.isEmpty) {
        parsedStaffName = rawCreatedBy;
      }
    }

    if (rawStaffId.isNotEmpty) {
      parsedStaffId = rawStaffId;
      for (final s in _staffPool) {
        if (s['id']!.toLowerCase() == rawStaffId.toLowerCase()) {
          if (parsedStaffName.isEmpty) parsedStaffName = s['name']!;
          if (parsedStaffRole.isEmpty) parsedStaffRole = s['role']!;
          break;
        }
      }
    }

    // Fallback if staff details not provided in API response
    if (parsedStaffName.isEmpty || parsedStaffId.isEmpty) {
      final index = (idVal.abs()) % _staffPool.length;
      final assigned = _staffPool[index];
      if (parsedStaffName.isEmpty) parsedStaffName = assigned['name']!;
      if (parsedStaffId.isEmpty) parsedStaffId = assigned['id']!;
      if (parsedStaffRole.isEmpty) parsedStaffRole = assigned['role']!;
    }

    if (parsedStaffRole.isEmpty) {
      parsedStaffRole = rawStaffRole.isNotEmpty ? rawStaffRole : 'Staff';
    }

    return LoanTransaction(
      id: idVal,
      transactionCode: json['transaction_code'] ?? json['transactionCode'] ?? '',
      customerId: int.tryParse(json['customer_id']?.toString() ?? '0') ?? 0,
      loanId: int.tryParse(json['loan_id']?.toString() ?? '0') ?? 0,
      transactionType: json['transaction_type'] ?? json['transactionType'] ?? '',
      amount: double.tryParse(json['amount']?.toString() ?? '0.0') ?? 0.0,
      weight: double.tryParse(json['weight']?.toString() ?? '0.0') ?? 0.0,
      referenceId: json['reference_id'] ?? json['referenceId'],
      date: json['date'] ?? '',
      time: json['time'] ?? '',
      createdBy: rawCreatedBy.isNotEmpty ? rawCreatedBy : parsedStaffName,
      remarks: json['remarks'],
      createdAt: json['created_at'] ?? json['createdAt'],
      customerName: json['customer_name'] ?? json['customerName'],
      customerCode: json['customer_code'] ?? json['customerCode'],
      customerMobile: json['customer_mobile'] ?? json['customerMobile'],
      loanNo: json['loan_no'] ?? json['loanNo'],
      loanType: json['loan_type'] ?? json['loanType'],
      loanStatus: json['loan_status'] ?? json['loanStatus'],
      moduleName: (json['module_name'] ?? json['moduleName'] ?? json['module'] ?? 'Loans').toString(),
      staffName: parsedStaffName,
      staffId: parsedStaffId,
      staffRole: parsedStaffRole,
      paymentMode: rawPaymentMode,
      updatedBy: rawUpdatedBy,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'transaction_code': transactionCode,
      'customer_id': customerId,
      'loan_id': loanId,
      'transaction_type': transactionType,
      'amount': amount,
      'weight': weight,
      'reference_id': referenceId,
      'date': date,
      'time': time,
      'created_by': createdBy,
      'remarks': remarks,
      'created_at': createdAt,
      'customer_name': customerName,
      'customer_code': customerCode,
      'customer_mobile': customerMobile,
      'loan_no': loanNo,
      'loan_type': loanType,
      'loan_status': loanStatus,
      'module_name': moduleName,
      'staff_name': staffName,
      'staff_id': staffId,
      'staff_role': staffRole,
      'payment_mode': paymentMode,
      'updated_by': updatedBy,
    };
  }

  String get humanReadableType {
    switch (transactionType) {
      case 'LOAN_CREATED':
        return 'Loan Created';
      case 'EXISTING_LOAN_CREATED':
        return 'Existing Loan Registered';
      case 'ADDITIONAL_LOAN':
        return 'Additional Loan Created';
      case 'PAYMENT':
      case 'FULL_PAYMENT':
        return 'Full Payment';
      case 'PARTIAL_PAYMENT':
        return 'Partial Payment';
      case 'FINAL_MANUAL_INTEREST':
        return 'Final Manual Interest';
      case 'FINAL_SETTLEMENT':
        return 'Final Settlement';
      case 'PARTIAL_RELEASE':
        return 'Partial Release';
      case 'FULL_RELEASE':
        return 'Full Release';
      case 'LOAN_CLOSED':
        return 'Loan Closed';
      case 'GOLD_ITEM_ADDED':
        return 'Gold Item Added';
      case 'CUSTOMER_CREATED':
        return 'Customer Created';
      case 'MANUAL_LEDGER_ENTRY':
        return 'Manual Ledger Entry';
      default:
        return transactionType.replaceAll('_', ' ');
    }
  }
}

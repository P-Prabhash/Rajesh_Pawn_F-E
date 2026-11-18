// lib/models/dashboard_summary.dart

import 'loan.dart';
import 'payment.dart';
import 'release.dart';

class DashboardSummary {
  // 10 Primary KPIs
  final int totalCustomers;
  final int totalGoldItems;
  final int goldAvailableCount;
  final int goldPledgedCount;
  final int goldReleasedCount;
  final double totalGoldWeight;
  final double availableGoldWeight;
  final double pledgedGoldWeight;
  final double releasedGoldWeight;

  final double totalGivenLoan;
  final double todayGivenLoan;
  final int todayGivenLoanCount;
  final int todayClosedLoans;
  final double todayClosedAmount;
  final int totalClosedLoans;
  final double totalCollection;
  final double totalOutstanding;
  final double totalPartial;
  final int totalPartialCount;
  final int totalReleases;
  final double totalReleasedWeight;

  // Feeds
  final List<Loan> recentLoans;
  final List<Payment> recentPayments;
  final List<PartialRelease> recentReleases;

  DashboardSummary({
    this.totalCustomers = 0,
    this.totalGoldItems = 0,
    this.goldAvailableCount = 0,
    this.goldPledgedCount = 0,
    this.goldReleasedCount = 0,
    this.totalGoldWeight = 0.0,
    this.availableGoldWeight = 0.0,
    this.pledgedGoldWeight = 0.0,
    this.releasedGoldWeight = 0.0,
    this.totalGivenLoan = 0.0,
    this.todayGivenLoan = 0.0,
    this.todayGivenLoanCount = 0,
    this.todayClosedLoans = 0,
    this.todayClosedAmount = 0.0,
    this.totalClosedLoans = 0,
    this.totalCollection = 0.0,
    this.totalOutstanding = 0.0,
    this.totalPartial = 0.0,
    this.totalPartialCount = 0,
    this.totalReleases = 0,
    this.totalReleasedWeight = 0.0,
    this.recentLoans = const [],
    this.recentPayments = const [],
    this.recentReleases = const [],
  });

  factory DashboardSummary.fromJson(Map<String, dynamic> json) {
    List rawRecentLoans = [];
    final loansVal = json['recent_loans'] ?? json['recentLoans'] ?? json['loans'];
    if (loansVal is List) {
      rawRecentLoans = loansVal;
    } else if (loansVal is Map && loansVal['data'] is List) {
      rawRecentLoans = loansVal['data'];
    }

    List rawRecentPayments = [];
    final pmtsVal = json['recent_payments'] ?? json['recentPayments'] ?? json['payments'];
    if (pmtsVal is List) {
      rawRecentPayments = pmtsVal;
    } else if (pmtsVal is Map && pmtsVal['data'] is List) {
      rawRecentPayments = pmtsVal['data'];
    }

    List rawRecentReleases = [];
    final relsVal = json['recent_releases'] ?? json['recentReleases'] ?? json['releases'];
    if (relsVal is List) {
      rawRecentReleases = relsVal;
    } else if (relsVal is Map && relsVal['data'] is List) {
      rawRecentReleases = relsVal['data'];
    }

    List<Loan> parsedLoans = [];
    for (final item in rawRecentLoans) {
      if (item is Map<String, dynamic>) {
        parsedLoans.add(Loan.fromJson(item));
      } else if (item is Map) {
        parsedLoans.add(Loan.fromJson(Map<String, dynamic>.from(item)));
      }
    }

    List<Payment> parsedPayments = [];
    for (final item in rawRecentPayments) {
      if (item is Map<String, dynamic>) {
        parsedPayments.add(Payment.fromJson(item));
      } else if (item is Map) {
        parsedPayments.add(Payment.fromJson(Map<String, dynamic>.from(item)));
      }
    }

    List<PartialRelease> parsedReleases = [];
    for (final item in rawRecentReleases) {
      if (item is Map<String, dynamic>) {
        parsedReleases.add(PartialRelease.fromJson(item));
      } else if (item is Map) {
        parsedReleases.add(PartialRelease.fromJson(Map<String, dynamic>.from(item)));
      }
    }

    return DashboardSummary(
      totalCustomers: int.tryParse(json['total_customers']?.toString() ?? json['totalCustomers']?.toString() ?? '0') ?? 0,
      totalGoldItems: int.tryParse(json['total_gold_items']?.toString() ?? json['totalGoldItems']?.toString() ?? '0') ?? 0,
      goldAvailableCount: int.tryParse(json['gold_available_count']?.toString() ?? '0') ?? 0,
      goldPledgedCount: int.tryParse(json['gold_pledged_count']?.toString() ?? '0') ?? 0,
      goldReleasedCount: int.tryParse(json['gold_released_count']?.toString() ?? '0') ?? 0,
      totalGoldWeight: double.tryParse(json['total_gold_weight']?.toString() ?? '0.0') ?? 0.0,
      availableGoldWeight: double.tryParse(json['available_gold_weight']?.toString() ?? '0.0') ?? 0.0,
      pledgedGoldWeight: double.tryParse(json['pledged_gold_weight']?.toString() ?? '0.0') ?? 0.0,
      releasedGoldWeight: double.tryParse(json['released_gold_weight']?.toString() ?? '0.0') ?? 0.0,
      totalGivenLoan: double.tryParse(json['total_given_loan']?.toString() ?? json['totalGivenLoan']?.toString() ?? '0.0') ?? 0.0,
      todayGivenLoan: double.tryParse(json['today_given_loan']?.toString() ?? '0.0') ?? 0.0,
      todayGivenLoanCount: int.tryParse(json['today_given_loan_count']?.toString() ?? json['todayGivenLoanCount']?.toString() ?? '0') ?? 0,
      todayClosedLoans: int.tryParse(json['today_closed_loans']?.toString() ?? '0') ?? 0,
      todayClosedAmount: double.tryParse(json['today_closed_amount']?.toString() ?? '0.0') ?? 0.0,
      totalClosedLoans: int.tryParse(json['total_closed_loans']?.toString() ?? json['totalClosedLoans']?.toString() ?? '0') ?? 0,
      totalCollection: double.tryParse(json['total_collection']?.toString() ?? json['totalCollection']?.toString() ?? '0.0') ?? 0.0,
      totalOutstanding: double.tryParse(json['total_outstanding']?.toString() ?? json['totalOutstanding']?.toString() ?? '0.0') ?? 0.0,
      totalPartial: double.tryParse(json['total_partial']?.toString() ?? json['totalPartial']?.toString() ?? '0.0') ?? 0.0,
      totalPartialCount: int.tryParse(json['total_partial_count']?.toString() ?? '0') ?? 0,
      totalReleases: int.tryParse(json['total_releases']?.toString() ?? json['totalReleases']?.toString() ?? '0') ?? 0,
      totalReleasedWeight: double.tryParse(json['total_released_weight']?.toString() ?? '0.0') ?? 0.0,
      recentLoans: parsedLoans,
      recentPayments: parsedPayments,
      recentReleases: parsedReleases,
    );
  }
}

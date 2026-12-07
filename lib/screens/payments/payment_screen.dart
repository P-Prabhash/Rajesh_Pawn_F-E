import 'dart:math';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../config/constants.dart';
import '../../config/theme.dart';
import '../../models/loan.dart';
import '../../providers/mobile_title_provider.dart';
import '../../providers/payment_provider.dart';
import '../../services/api_service.dart';
import '../../widgets/a4_receipt_viewer.dart';
import '../../widgets/app_notification.dart';
import '../../widgets/success_dialog.dart';
import '../../widgets/swipe_back_detector.dart';

class PaymentScreen extends StatefulWidget {
  final int? preselectedLoanId;
  final Loan? initialLoan;
  final Map<String, dynamic>? initialLoanData;
  final VoidCallback? onBack;
  final VoidCallback? onSuccess;
  final Function(int targetTab, {Map<String, dynamic>? initialParams})? onNavigate;

  const PaymentScreen({
    super.key,
    this.preselectedLoanId,
    this.initialLoan,
    this.initialLoanData,
    this.onBack,
    this.onSuccess,
    this.onNavigate,
  });

  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
final _formKey = GlobalKey<FormState>();

Map<String, dynamic>? _activeReceiptData;
int? _selectedLoanId;

final _paymentAmountCtrl = TextEditingController();
final _manualInterestCtrl = TextEditingController(text: '0.00');
final _remarksCtrl = TextEditingController();
final _loanSearchCtrl = TextEditingController();

String _paymentMode = 'CASH';

List<Loan> _activeLoans = [];
List<Loan> _filteredLoans = [];

Loan? _selectedLoan;

bool _showLoanResults = false;
bool _isLoadingLoans = false;
bool _isSubmitting = false;

double _previousPaid = 0.0;
double _currentPayment = 0.0;
double _manualInterest = 0.0;
double _totalAmountReceived = 0.0;
double _newRemainingBalance = 0.0;

@override
void initState() {
super.initState();

WidgetsBinding.instance.addPostFrameCallback((_) {
if (mounted) {
context.read<MobileTitleProvider>().setTitle('Payments');
}
});

_selectedLoanId = widget.preselectedLoanId;

if (widget.initialLoan != null) {
_selectedLoan = widget.initialLoan;
_selectedLoanId = _selectedLoan!.id;

_loanSearchCtrl.text =
"${_selectedLoan!.loanNo} - ${_selectedLoan!.customerName}";

_onLoanSelected(_selectedLoan);
} else if (widget.initialLoanData != null) {
try {
final loan = Loan.fromJson(widget.initialLoanData!);

_selectedLoan = loan;
_selectedLoanId = loan.id;

_loanSearchCtrl.text =
"${loan.loanNo} - ${loan.customerName}";

_onLoanSelected(loan);
} catch (_) {}
}

_fetchActiveLoans();
}

Future<void> _fetchActiveLoans() async {
setState(() => _isLoadingLoans = true);

final loans = await ApiService.getLoans(status: 'ACTIVE');

if (!mounted) return;

setState(() {
_activeLoans = loans;
_filteredLoans = loans;
_isLoadingLoans = false;

if (_selectedLoanId != null) {
final match = _activeLoans
.where((loan) => loan.id == _selectedLoanId)
.toList();

if (match.isNotEmpty) {
_selectedLoan = match.first;

_loanSearchCtrl.text =
"${_selectedLoan!.loanNo} - ${_selectedLoan!.customerName}";

_onLoanSelected(_selectedLoan);
}
}
});
}

void _searchLoan(String value) {
setState(() {
if (value.trim().isEmpty) {
_filteredLoans = _activeLoans;
_showLoanResults = false;
return;
}

final search = value.toLowerCase();

_filteredLoans = _activeLoans.where((loan) {
return loan.loanNo.toString().toLowerCase().contains(search) ||
loan.customerName.toString().toLowerCase().contains(search);
}).toList();

_showLoanResults = true;
});
}

void _selectLoan(Loan loan) {
_loanSearchCtrl.text = "${loan.loanNo} - ${loan.customerName}";

setState(() {
_showLoanResults = false;
});

_onLoanSelected(loan);
}

@override
void dispose() {
_paymentAmountCtrl.dispose();
_manualInterestCtrl.dispose();
_remarksCtrl.dispose();
_loanSearchCtrl.dispose();
super.dispose();
}

void _onLoanSelected(Loan? loan) {
setState(() {
_selectedLoan = loan;
_selectedLoanId = loan?.id;

if (loan != null) {
_previousPaid = loan.totalPaid;
_recalculate();
}
});
}

void _recalculate() {
if (_selectedLoan == null) return;

final principalPay =
double.tryParse(_paymentAmountCtrl.text.trim()) ?? 0.0;

final interest =
double.tryParse(_manualInterestCtrl.text.trim()) ?? 0.0;

_currentPayment = principalPay;
_manualInterest = interest;
_totalAmountReceived = principalPay + interest;

_previousPaid = _selectedLoan!.totalPaid;

_newRemainingBalance = max(
0.0,
_selectedLoan!.remainingBalance - principalPay,
);
}

void _setFullRemaining() {
if (_selectedLoan == null) return;

setState(() {
_paymentAmountCtrl.text =
_selectedLoan!.remainingBalance.toStringAsFixed(2);

_recalculate();
});
}

Future<void> _handleSubmit() async {
if (!_formKey.currentState!.validate()) return;

if (_selectedLoanId == null) {
AppNotification.validation(
context,
'Please select an active loan before processing payment.',
);
return;
}

setState(() => _isSubmitting = true);

final provider = context.read<PaymentProvider>();

final principalPay =
double.tryParse(_paymentAmountCtrl.text.trim()) ?? 0.0;

final manualInterest =
double.tryParse(_manualInterestCtrl.text.trim()) ?? 0.0;

final totalReceived = principalPay + manualInterest;

final res = await provider.processPayment({
'loan_id': _selectedLoanId,
'amount': principalPay,
'principal_payment': principalPay,
'principal_payment_amount': principalPay,
'manual_interest': manualInterest,
'manual_interest_amount': manualInterest,
'total_received': totalReceived,
'payment_mode': _paymentMode,
'remarks': _remarksCtrl.text.trim(),
});

if (!mounted) return;

setState(() => _isSubmitting = false);

if (res != null && res['success'] == true) {
final receipt = res['data']?['receipt'] ?? res['receipt'];

SuccessDialog.show(
context: context,
title: 'Payment Created Successfully',
message: 'Payment transaction has been processed successfully.',
onOk: () {
if (widget.onSuccess != null) {
widget.onSuccess!();
} else if (widget.onBack != null) {
widget.onBack!();
}
},
printLabel: 'Print Receipt',
onPrint: () {
final receiptData = receipt is Map<String, dynamic>
? receipt
: (receipt is Map
? Map<String, dynamic>.from(receipt)
: null);

if (receiptData != null) {
if (widget.onNavigate != null) {
widget.onNavigate!(
6,
initialParams: {'receiptData': receiptData},
);
} else {
setState(() {
_activeReceiptData = receiptData;
});
}
} else if (widget.onSuccess != null) {
widget.onSuccess!();
}
},
);
} else if (provider.errorMessage != null) {
AppNotification.error(context, provider.errorMessage!);
}
}

void _handleCancel() {
if (_isSubmitting) return;

if (widget.onBack != null) {
widget.onBack!();
} else if (Navigator.of(context).canPop()) {
Navigator.of(context).pop();
}
}

@override
Widget build(BuildContext context) {
if (_activeReceiptData != null) {
return A4ReceiptViewer(
receiptData: _activeReceiptData!,
onClose: () {
if (widget.onSuccess != null) {
widget.onSuccess!();
} else if (widget.onBack != null) {
widget.onBack!();
} else {
setState(() => _activeReceiptData = null);
}
},
);
}

final width = MediaQuery.of(context).size.width;

final mobile = width < 650;
final compact = width < 900;

return SwipeBackDetector(
enabled: mobile,
onSwipeBack: _handleCancel,
child: Scaffold(
backgroundColor: const Color(0xFFF7FAF9),
body: SafeArea(
top: false,
child: Column(
children: [
_buildPaymentHeader(mobile),

Expanded(
child: SingleChildScrollView(
padding: EdgeInsets.fromLTRB(
mobile ? 10 : 16,
mobile ? 10 : 12,
mobile ? 10 : 16,
16,
),
child: Center(
child: ConstrainedBox(
constraints:
const BoxConstraints(maxWidth: 1500),
child: Form(
key: _formKey,
child: Column(
crossAxisAlignment:
CrossAxisAlignment.stretch,
children: [
_sectionCard(
title: 'Loan Selection',
icon: Icons.find_in_page_outlined,
child: _buildLoanSearchSection(mobile),
),

const SizedBox(height: 12),

_sectionCard(
title: 'Payment Details',
icon: Icons.account_balance_wallet_outlined,
child: Column(
children: [
_buildPaymentAmountSection(compact),

const SizedBox(height: 12),

_buildPaymentDetailsSection(compact),

if (_selectedLoan != null) ...[
const SizedBox(height: 12),
_buildLivePreview(),
],

const SizedBox(height: 16),

_buildActionButtons(mobile, compact),
],
),
),
],
),
),
),
),
),
),
],
),
),
),
);
}

Widget _sectionCard({
required String title,
required IconData icon,
required Widget child,
}) {
final mobile = MediaQuery.of(context).size.width < 650;
return Container(
padding: EdgeInsets.all(mobile ? 12 : 16),
decoration: BoxDecoration(
color: Colors.white,
borderRadius: BorderRadius.circular(12),
border: Border.all(color: const Color(0xFFE5ECE9)),
boxShadow: const [
BoxShadow(
color: Color(0x080B3D32),
blurRadius: 10,
offset: Offset(0, 3),
),
],
),
child: Column(
crossAxisAlignment: CrossAxisAlignment.stretch,
children: [
Row(
children: [
Container(
width: 32,
height: 32,
decoration: BoxDecoration(
color: const Color(0xFFE9F7F1),
borderRadius: BorderRadius.circular(8),
),
child: Icon(
icon,
color: const Color(0xFF07845D),
size: 18,
),
),
const SizedBox(width: 10),
Text(
title,
style: const TextStyle(
color: Color(0xFF172B27),
fontSize: 15,
fontWeight: FontWeight.w800,
letterSpacing: -0.2,
),
),
],
),
const SizedBox(height: 12),
child,
],
),
);
}

// PAYMENT HEADER

Widget _buildPaymentHeader(bool mobile) {
if (mobile) return const SizedBox.shrink();

return Container(
width: double.infinity,
height: 60,
padding: const EdgeInsets.symmetric(
horizontal: 20,
vertical: 10,
),
decoration: const BoxDecoration(
gradient: LinearGradient(
colors: [
Color(0xFF087B5C),
Color(0xFF005B4B),
],
begin: Alignment.centerLeft,
end: Alignment.centerRight,
),
),
child: Row(
children: [
_headerIconButton(
Icons.arrow_back,
_handleCancel,
'Back',
),

const SizedBox(width: 10),

Container(
width: 36,
height: 36,
decoration: BoxDecoration(
color: const Color(0xFF35B894),
borderRadius: BorderRadius.circular(10),
),
child: const Icon(
Icons.account_balance_wallet_rounded,
color: Colors.white,
size: 20,
),
),

const SizedBox(width: 12),

Expanded(
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
mainAxisAlignment: MainAxisAlignment.center,
children: [
Text(
'Record Loan Payment / Partial Payment',
maxLines: 1,
overflow: TextOverflow.ellipsis,
style: GoogleFonts.plusJakartaSans(
color: Colors.white,
fontSize: 16,
fontWeight: FontWeight.w800,
),
),
const SizedBox(height: 1),
const Text(
'Record full or partial payment for an active loan',
style: TextStyle(
color: Color(0xFFE0F4EC),
fontSize: 11,
),
maxLines: 1,
overflow: TextOverflow.ellipsis,
),
],
),
),

const SizedBox(width: 8),

_headerIconButton(
Icons.close,
_handleCancel,
'Close',
),
],
),
);
}

Widget _headerIconButton(
IconData icon,
VoidCallback onPressed,
String tooltip,
) {
return IconButton(
tooltip: tooltip,
onPressed: onPressed,
style: IconButton.styleFrom(
backgroundColor: Colors.white.withValues(alpha: 0.10),
foregroundColor: Colors.white,
minimumSize: const Size(42, 42),
shape: RoundedRectangleBorder(
borderRadius: BorderRadius.circular(12),
),
),
icon: Icon(icon, size: 23),
);
}

// LOAN SEARCH

Widget _buildLoanSearchSection(bool mobile) {
if (_isLoadingLoans) {
return const Padding(
padding: EdgeInsets.symmetric(vertical: 18),
child: Center(
child: CircularProgressIndicator(
color: Color(0xFF07845D),
),
),
);
}

return Column(
crossAxisAlignment: CrossAxisAlignment.stretch,
children: [
TextField(
controller: _loanSearchCtrl,
onChanged: _searchLoan,
decoration: InputDecoration(
hintText:
'Search Active Loan (Loan No / Customer Name / Mobile / Aadhaar)',
hintStyle: const TextStyle(
color: Color(0xFF778681),
fontSize: 15,
),
prefixIcon: const Icon(
Icons.search,
color: Color(0xFF07845D),
size: 25,
),
filled: true,
fillColor: const Color(0xFFFCFDFC),
contentPadding: const EdgeInsets.symmetric(
horizontal: 16,
vertical: 17,
),
border: OutlineInputBorder(
borderRadius: BorderRadius.circular(12),
borderSide:
const BorderSide(color: Color(0xFFDCE6E2)),
),
enabledBorder: OutlineInputBorder(
borderRadius: BorderRadius.circular(12),
borderSide:
const BorderSide(color: Color(0xFFDCE6E2)),
),
focusedBorder: OutlineInputBorder(
borderRadius: BorderRadius.circular(12),
borderSide: const BorderSide(
color: Color(0xFF07845D),
width: 1.5,
),
),
),
),

if (_showLoanResults)
Container(
margin: const EdgeInsets.only(top: 8),
constraints: const BoxConstraints(maxHeight: 220),
decoration: BoxDecoration(
color: Colors.white,
border: Border.all(
color: const Color(0xFFE1EAE6),
),
borderRadius: BorderRadius.circular(12),
),
child: _filteredLoans.isEmpty
? const Padding(
padding: EdgeInsets.all(16),
child: Text(
'No active loans found.',
style: TextStyle(
color: Color(0xFF71817B),
),
),
)
: ListView.separated(
shrinkWrap: true,
itemCount: _filteredLoans.length,
separatorBuilder: (_, __) =>
const Divider(
height: 1,
color: Color(0xFFF0F3F2),
),
itemBuilder: (context, index) {
final loan = _filteredLoans[index];

return ListTile(
leading: const CircleAvatar(
backgroundColor: Color(0xFFE9F7F1),
child: Icon(
Icons.receipt_long,
color: Color(0xFF07845D),
),
),
title: Text(
loan.loanNo,
style: const TextStyle(
fontWeight: FontWeight.w700,
),
),
subtitle: Text(
'${loan.customerName}  •  '
'${AppConstants.formatCurrency(loan.remainingBalance)}',
),
onTap: () => _selectLoan(loan),
);
},
),
),

if (_selectedLoan != null && !_showLoanResults) ...[
const SizedBox(height: 14),
_buildLoanSummary(mobile, false),
],
],
);
}  // LOAN SUMMARY

Widget _buildLoanSummary(
bool mobile,
bool tablet,
) {
final loan = _selectedLoan!;

return Container(
padding: EdgeInsets.all(mobile ? 11 : 14),
decoration: BoxDecoration(
color: AppTheme.silverLight,
borderRadius: BorderRadius.circular(8),
border: Border.all(
color: AppTheme.silverBorder,
),
),
child: Column(
children: [
if (mobile)
Column(
crossAxisAlignment: CrossAxisAlignment.stretch,
children: [
Text(
'Borrower: ${loan.customerName}',
maxLines: 1,
overflow: TextOverflow.ellipsis,
style: const TextStyle(
fontWeight: FontWeight.bold,
fontSize: 12,
),
),
const SizedBox(height: 3),
Text(
'Loan Type: ${loan.loanType.replaceAll('_', ' ')} • Created: ${loan.displayCreationDate}',
style: const TextStyle(
fontSize: 10,
color: AppTheme.silverDark,
),
),
],
)
else
Row(
children: [
Expanded(
child: Text(
'Borrower: ${loan.customerName}',
maxLines: 1,
overflow: TextOverflow.ellipsis,
style: const TextStyle(
fontWeight: FontWeight.bold,
fontSize: 13,
),
),
),
const SizedBox(width: 12),
Text(
'Loan Type: ${loan.loanType.replaceAll('_', ' ')} • Created: ${loan.displayCreationDate}',
style: const TextStyle(
fontSize: 11,
color: AppTheme.silverDark,
),
),
],
),

const Divider(height: 14),

LayoutBuilder(
builder: (context, constraints) {
final compact = constraints.maxWidth < 430;

if (compact) {
return Column(
children: [
_loanSummaryValue(
'Principal Amount',
AppConstants.formatCurrency(
loan.principalAmount,
),
CrossAxisAlignment.start,
),
const SizedBox(height: 8),
_loanSummaryValue(
'Total Amount Due',
AppConstants.formatCurrency(
loan.totalDue,
),
CrossAxisAlignment.start,
),
const SizedBox(height: 8),
_loanSummaryValue(
'Current Remaining',
AppConstants.formatCurrency(
loan.remainingBalance,
),
CrossAxisAlignment.start,
highlight: true,
),
],
);
}

return Row(
children: [
Expanded(
child: _loanSummaryValue(
'Principal Amount',
AppConstants.formatCurrency(
loan.principalAmount,
),
CrossAxisAlignment.start,
),
),
Expanded(
child: _loanSummaryValue(
'Total Amount Due',
AppConstants.formatCurrency(
loan.totalDue,
),
CrossAxisAlignment.center,
),
),
Expanded(
child: _loanSummaryValue(
'Current Remaining',
AppConstants.formatCurrency(
loan.remainingBalance,
),
CrossAxisAlignment.end,
highlight: true,
),
),
],
);
},
),
],
),
);
}

Widget _loanSummaryValue(
String title,
String value,
CrossAxisAlignment alignment, {
bool highlight = false,
}) {
return Column(
crossAxisAlignment: alignment,
children: [
Text(
title,
style: const TextStyle(
fontSize: 10,
color: AppTheme.silverDark,
),
),
const SizedBox(height: 2),
FittedBox(
fit: BoxFit.scaleDown,
child: Text(
value,
style: TextStyle(
fontWeight: FontWeight.bold,
fontSize: highlight ? 13 : 12,
color: highlight
? AppTheme.goldDark
: AppTheme.darkNavy,
),
),
),
],
);
}

// PRINCIPAL PAYMENT + MANUAL INTEREST

Widget _buildPaymentAmountSection(bool compact) {
final principalField = TextFormField(
controller: _paymentAmountCtrl,
keyboardType:
const TextInputType.numberWithOptions(decimal: true),
onChanged: (_) => setState(_recalculate),
validator: (val) {
if (val == null || val.trim().isEmpty) {
return 'Principal payment amount is required';
}

final amount = double.tryParse(val.trim());

if (amount == null || amount < 0) {
return 'Enter valid amount';
}

if (_selectedLoan != null &&
amount > _selectedLoan!.remainingBalance + 0.01) {
return 'Cannot exceed remaining principal balance';
}

return null;
},
decoration: _paymentInputDecoration(
label: 'Principal Payment Amount (₹)',
hint: 'Enter principal amount',
icon: Icons.account_balance_wallet_outlined,
required: true,
),
);

final interestPanel = Container(
padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
decoration: BoxDecoration(
color: const Color(0xFFEAF7F1),
border: Border.all(
color: const Color(0xFFD6EEE3),
),
borderRadius: BorderRadius.circular(12),
),
child: Column(
crossAxisAlignment: CrossAxisAlignment.stretch,
children: [
const Text(
'Manual Interest Amount (₹)',
style: TextStyle(
color: Color(0xFF174B3C),
fontWeight: FontWeight.w700,
),
),
const SizedBox(height: 4),
Row(
children: [
const Icon(
Icons.percent_rounded,
color: Color(0xFF07845D),
size: 23,
),
const SizedBox(width: 10),
Expanded(
child: TextFormField(
controller: _manualInterestCtrl,
keyboardType:
const TextInputType.numberWithOptions(
decimal: true,
),
onChanged: (_) => setState(_recalculate),
validator: (val) {
if (val == null || val.trim().isEmpty) {
return null;
}

final amount = double.tryParse(val.trim());

if (amount == null || amount < 0) {
return 'Enter valid interest amount';
}

return null;
},
decoration: const InputDecoration(
hintText: '0.00',
border: InputBorder.none,
isDense: true,
contentPadding: EdgeInsets.zero,
),
style: const TextStyle(
color: Color(0xFF087B52),
fontSize: 23,
fontWeight: FontWeight.w800,
),
),
),
],
),
],
),
);

return LayoutBuilder(
builder: (context, constraints) {
final stacked = constraints.maxWidth < 700;

if (stacked) {
return Column(
crossAxisAlignment: CrossAxisAlignment.stretch,
children: [
principalField,
const SizedBox(height: 16),
interestPanel,

if (_selectedLoan != null) ...[
const SizedBox(height: 12),
Align(
alignment: Alignment.centerLeft,
child: TextButton.icon(
onPressed: _setFullRemaining,
icon: const Icon(Icons.done_all, size: 18),
label: const Text('Use full remaining amount'),
style: TextButton.styleFrom(
foregroundColor: const Color(0xFF087B5C),
),
),
),
],
],
);
}

return Row(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Expanded(child: principalField),
const SizedBox(width: 22),
Expanded(child: interestPanel),
],
);
},
);
}

InputDecoration _paymentInputDecoration({
required String label,
required String hint,
required IconData icon,
bool required = false,
Color filledColor = const Color(0xFFFCFDFC),
}) {
final border = OutlineInputBorder(
borderRadius: BorderRadius.circular(11),
borderSide: const BorderSide(
color: Color(0xFFDCE6E2),
),
);

return InputDecoration(
label: Text.rich(
TextSpan(
text: label,
children: required
? const [
TextSpan(
text: ' *',
style: TextStyle(color: Colors.red),
),
]
: const [],
),
),
hintText: hint,
prefixIcon: Icon(
icon,
color: const Color(0xFF07845D),
),
filled: true,
fillColor: filledColor,
contentPadding: const EdgeInsets.symmetric(
horizontal: 14,
vertical: 11,
),
border: border,
enabledBorder: border,
focusedBorder: OutlineInputBorder(
borderRadius: BorderRadius.circular(11),
borderSide: const BorderSide(
color: Color(0xFF07845D),
width: 1.5,
),
),
);
}

// PAYMENT MODE + REMARKS

Widget _buildPaymentDetailsSection(bool compact) {
final modeField = DropdownButtonFormField<String>(
value: _paymentMode,
isExpanded: true,
decoration: _paymentInputDecoration(
label: 'Payment Mode',
hint: 'Select payment mode',
icon: Icons.credit_card_outlined,
required: true,
),
items: ['CASH', 'BANK_TRANSFER', 'UPI', 'CHEQUE']
.map((mode) {
return DropdownMenuItem(
value: mode,
child: Text(
mode.replaceAll('_', ' '),
style: const TextStyle(
fontWeight: FontWeight.w600,
),
),
);
}).toList(),
onChanged: (value) {
setState(() {
_paymentMode = value ?? 'CASH';
});
},
);

final remarksField = TextFormField(
controller: _remarksCtrl,
maxLines: 1,
decoration: _paymentInputDecoration(
label: 'Remarks (Optional)',
hint: 'Enter remarks (optional)',
icon: Icons.notes_rounded,
),
);

return LayoutBuilder(
builder: (context, constraints) {
if (constraints.maxWidth < 700) {
return Column(
children: [
modeField,
const SizedBox(height: 16),
remarksField,
],
);
}

return Row(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Expanded(child: modeField),
const SizedBox(width: 22),
Expanded(child: remarksField),
],
);
},
);
}  // LIVE PAYMENT PREVIEW

  Widget _buildLivePreview() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.silverLight,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: AppTheme.goldPrimary,
          width: 1.2,
        ),
      ),
      child: Column(
        children: [
          _previewRow(
            'Previously Paid Principal:',
            AppConstants.formatCurrency(_previousPaid),
          ),
          const SizedBox(height: 4),
          _previewRow(
            'Current Principal Payment:',
            AppConstants.formatCurrency(_currentPayment),
            valueColor: const Color(0xFF065F46),
            labelColor: const Color(0xFF065F46),
          ),
          const SizedBox(height: 4),
          _previewRow(
            'Additional Manual Interest:',
            AppConstants.formatCurrency(_manualInterest),
            valueColor: AppTheme.goldDark,
            labelColor: AppTheme.goldDark,
          ),
          const Divider(height: 12),
          _previewRow(
            'TOTAL AMOUNT RECEIVED:',
            AppConstants.formatCurrency(_totalAmountReceived),
            labelColor: AppTheme.darkNavy,
            valueColor: AppTheme.darkNavy,
            bold: true,
          ),
          const SizedBox(height: 4),
          _previewRow(
            'OUTSTANDING PRINCIPAL AFTER PAYMENT:',
            AppConstants.formatCurrency(_newRemainingBalance),
            labelColor: AppTheme.goldDark,
            valueColor: AppTheme.goldDark,
            bold: true,
            large: true,
          ),
        ],
      ),
    );
  }

  Widget _previewRow(
      String label,
      String value, {
        Color? labelColor,
        Color? valueColor,
        bool bold = false,
        bool large = false,
      }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight:
              bold ? FontWeight.w800 : FontWeight.normal,
              color: labelColor ?? AppTheme.silverDark,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerRight,
            child: Text(
              value,
              style: TextStyle(
                fontSize: large ? 16 : 12,
                fontWeight:
                bold ? FontWeight.w900 : FontWeight.bold,
                color: valueColor ?? AppTheme.darkNavy,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ACTION BUTTONS

  Widget _buildActionButtons(bool mobile, bool tablet) {
    final cancelButton = OutlinedButton.icon(
      onPressed: _isSubmitting ? null : _handleCancel,
      icon: const Icon(Icons.close_rounded, size: 21),
      label: const Text('Cancel'),
      style: OutlinedButton.styleFrom(
        foregroundColor: const Color(0xFF087B5C),
        side: const BorderSide(
          color: Color(0xFFD5E2DD),
        ),
        minimumSize: Size(
          mobile ? double.infinity : 142,
          52,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(11),
        ),
        textStyle: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
    );

    final processButton = ElevatedButton.icon(
      onPressed: _isSubmitting ? null : _handleSubmit,
      icon: _isSubmitting
          ? const SizedBox(
        width: 19,
        height: 19,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: Colors.white,
        ),
      )
          : const Icon(
        Icons.print_outlined,
        size: 21,
      ),
      label: Text(
        _isSubmitting
            ? 'Processing...'
            : 'Process & Print Receipt',
      ),
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF07845D),
        foregroundColor: Colors.white,
        elevation: 0,
        minimumSize: Size(
          mobile ? double.infinity : 270,
          52,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 22),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(11),
        ),
        textStyle: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w800,
        ),
      ),
    );

    if (mobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          processButton,
          const SizedBox(height: 10),
          cancelButton,
        ],
      );
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        cancelButton,
        const SizedBox(width: 14),
        processButton,
      ],
    );
  }
}
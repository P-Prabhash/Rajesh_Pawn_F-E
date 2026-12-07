// lib/screens/customers/customer_list_screen.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../config/constants.dart';
import '../../config/theme.dart';
import '../../models/customer.dart';
import '../../providers/customer_provider.dart';
import '../../services/api_service.dart';
import '../../widgets/app_notification.dart';
import '../../widgets/gold_badge.dart';
import 'customer_profile_screen.dart';
import 'new_customer_screen.dart';

class CustomerListScreen extends StatefulWidget {
  final Function(int tab, {Map<String, dynamic>? initialParams})? onNavigate;
  final Map<String, dynamic>? initialParams;

  const CustomerListScreen({
    super.key,
    this.onNavigate,
    this.initialParams,
  });

  @override
  State<CustomerListScreen> createState() => _CustomerListScreenState();
}

class _CustomerListScreenState extends State<CustomerListScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  bool _showNewCustomerForm = false;
  int? _selectedCustomerIdForProfile;
  bool _autoOpenAddGoldForProfile = false;
  String _selectedFilterStatus = 'ALL';

  @override
  void initState() {
    super.initState();

    if (widget.initialParams?['action'] == 'new_customer') {
      _showNewCustomerForm = true;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<CustomerProvider>().fetchCustomers();
      }
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  // ============================================================
  // AVATAR WIDGET
  // ============================================================

  Widget _buildCustomerAvatar(String? photoUrl, String name, {double radius = 18}) {
    final resolved = ApiService.resolvePhotoUrl(photoUrl);

    if (resolved != null && resolved.isNotEmpty) {
      return Container(
        width: radius * 2,
        height: radius * 2,
        decoration: BoxDecoration(
          color: AppTheme.goldLight,
          shape: BoxShape.circle,
          border: Border.all(color: AppTheme.goldPrimary.withValues(alpha: 0.5), width: 1.5),
        ),
        child: ClipOval(
          child: Image.network(
            resolved,
            width: radius * 2,
            height: radius * 2,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) {
              return Center(
                child: Text(
                  name.isNotEmpty ? name[0].toUpperCase() : 'C',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: AppTheme.darkNavy,
                    fontSize: radius * 0.8,
                  ),
                ),
              );
            },
          ),
        ),
      );
    }

    return Container(
      width: radius * 2,
      height: radius * 2,
      decoration: BoxDecoration(
        color: AppTheme.goldLight,
        shape: BoxShape.circle,
        border: Border.all(color: AppTheme.goldPrimary.withValues(alpha: 0.5), width: 1.5),
      ),
      child: Center(
        child: Text(
          name.isNotEmpty ? name[0].toUpperCase() : 'C',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: AppTheme.darkNavy,
            fontSize: radius * 0.85,
          ),
        ),
      ),
    );
  }

  void _openNewCustomerModal() {
    setState(() {
      _showNewCustomerForm = true;
    });
  }

  // ============================================================
  // BUILD MAIN
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isMobile = width < 600;
    final isTablet = width >= 600 && width < 1100;

    if (_showNewCustomerForm) {
      return Padding(
        padding: EdgeInsets.all(isMobile ? 0 : 20),
        child: NewCustomerScreen(
          onBack: () {
            setState(() {
              _showNewCustomerForm = false;
            });
            context.read<CustomerProvider>().fetchCustomers();
          },
          onCustomerCreated: (customerId, autoOpenAddGold) {
            setState(() {
              _showNewCustomerForm = false;
              _selectedCustomerIdForProfile = customerId;
              _autoOpenAddGoldForProfile = autoOpenAddGold;
            });
          },
        ),
      );
    }

    if (_selectedCustomerIdForProfile != null) {
      return Padding(
        padding: EdgeInsets.all(isMobile ? 0 : 20),
        child: CustomerProfileScreen(
          customerId: _selectedCustomerIdForProfile!,
          autoOpenAddGold: _autoOpenAddGoldForProfile,
          onNavigate: widget.onNavigate,
          onBack: () {
            setState(() {
              _selectedCustomerIdForProfile = null;
              _autoOpenAddGoldForProfile = false;
            });
            context.read<CustomerProvider>().fetchCustomers();
          },
        ),
      );
    }

    final provider = context.watch<CustomerProvider>();
    final rawCustomers = provider.customers;

    // Filter customers locally if status selected
    final customers = rawCustomers.where((c) {
      if (_selectedFilterStatus == 'ACTIVE_LOANS') {
        return c.activeLoans > 0;
      }
      if (_selectedFilterStatus == 'NO_LOANS') {
        return c.activeLoans == 0;
      }
      return true;
    }).toList();

    // Summary calculations across current customer list
    final int totalCustomers = rawCustomers.length;
    final double totalPledgedWeight = rawCustomers.fold<double>(0.0, (sum, c) => sum + c.totalGoldWeight);
    final int totalGoldItems = rawCustomers.fold<int>(0, (sum, c) => sum + c.totalGoldItems);
    final int totalActiveLoans = rawCustomers.fold<int>(0, (sum, c) => sum + c.activeLoans);
    final double totalOutstanding = rawCustomers.fold<double>(0.0, (sum, c) => sum + c.totalOutstanding);

    return Scaffold(
      backgroundColor: AppTheme.backgroundLight,
      body: SingleChildScrollView(
        padding: EdgeInsets.all(isMobile ? 12 : 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. TOP METRIC KPI CARDS
            _buildKpiSection(
              totalCustomers: totalCustomers,
              totalPledgedWeight: totalPledgedWeight,
              totalGoldItems: totalGoldItems,
              totalActiveLoans: totalActiveLoans,
              totalOutstanding: totalOutstanding,
              isMobile: isMobile,
              isTablet: isTablet,
            ),

            const SizedBox(height: 18),

            // 2. SEARCH & ACTION BAR
            Container(
              padding: EdgeInsets.all(isMobile ? 12 : 16),
              decoration: AppTheme.cardDecoration(hasShadow: true),
              child: Column(
                children: [
                  Row(
                    children: [
                      // SEARCH FIELD
                      Expanded(
                        child: TextField(
                          controller: _searchCtrl,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 13.5,
                            color: AppTheme.darkNavy,
                            fontWeight: FontWeight.w600,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Search by Customer ID, Name, Mobile, Aadhaar...',
                            hintStyle: TextStyle(color: AppTheme.silverDark, fontSize: 13),
                            prefixIcon: const Icon(
                              Icons.search_rounded,
                              color: AppTheme.goldDark,
                              size: 20,
                            ),
                            suffixIcon: _searchCtrl.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear_rounded, size: 18, color: AppTheme.silverDark),
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      setState(() {});
                                      provider.fetchCustomers();
                                    },
                                  )
                                : null,
                            contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                            filled: true,
                            fillColor: AppTheme.silverLight,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: BorderSide.none,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: AppTheme.silverBorder, width: 0.8),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(color: AppTheme.goldPrimary, width: 1.5),
                            ),
                          ),
                          onChanged: (val) {
                            setState(() {});
                            provider.fetchCustomers(val.trim());
                          },
                        ),
                      ),

                      const SizedBox(width: 12),

                      // NEW CUSTOMER BUTTON
                      Container(
                        decoration: BoxDecoration(
                          gradient: AppTheme.goldGradient,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x33D4AF37),
                              blurRadius: 10,
                              offset: Offset(0, 4),
                            ),
                          ],
                        ),
                        child: ElevatedButton.icon(
                          onPressed: _openNewCustomerModal,
                          icon: const Icon(Icons.person_add_alt_1_rounded, size: 19, color: AppTheme.darkNavy),
                          label: Text(
                            isMobile ? 'Add' : 'New Customer',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.darkNavy,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            padding: EdgeInsets.symmetric(
                              horizontal: isMobile ? 14 : 20,
                              vertical: 14,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // FILTER CHIPS & COUNTER ROW
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Wrap(
                        spacing: 8,
                        children: [
                          _buildFilterChip('ALL', 'All (${rawCustomers.length})'),
                          _buildFilterChip('ACTIVE_LOANS', 'With Active Loans'),
                          _buildFilterChip('NO_LOANS', 'No Active Loans'),
                        ],
                      ),
                      if (!isMobile)
                        Text(
                          'Showing ${customers.length} Customers',
                          style: const TextStyle(
                            color: AppTheme.silverDark,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            // 3. MAIN CUSTOMER DATA TABLE / CARDS
            if (provider.isLoading)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(60),
                decoration: AppTheme.cardDecoration(),
                child: const Center(
                  child: CircularProgressIndicator(color: AppTheme.goldPrimary),
                ),
              )
            else if (customers.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(50),
                decoration: AppTheme.cardDecoration(),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppTheme.goldLight.withValues(alpha: 0.5),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.person_search_rounded,
                          size: 48,
                          color: AppTheme.goldDark,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No Customers Found',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.darkNavy,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'No customer records match your filter criteria or search query.',
                        style: TextStyle(color: AppTheme.silverDark, fontSize: 13),
                      ),
                      const SizedBox(height: 18),
                      ElevatedButton.icon(
                        onPressed: _openNewCustomerModal,
                        icon: const Icon(Icons.person_add, size: 18),
                        label: const Text('Create New Customer', style: TextStyle(fontWeight: FontWeight.bold)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.goldPrimary,
                          foregroundColor: AppTheme.darkNavy,
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else if (isMobile)
              _buildMobileCardsList(customers)
            else
              _buildDesktopTable(customers),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // KPI METRIC CARDS ROW
  // ============================================================

  Widget _buildKpiSection({
    required int totalCustomers,
    required double totalPledgedWeight,
    required int totalGoldItems,
    required int totalActiveLoans,
    required double totalOutstanding,
    required bool isMobile,
    required bool isTablet,
  }) {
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
          title: 'TOTAL CUSTOMERS',
          value: totalCustomers.toString(),
          subtitle: 'Active Registered',
          icon: Icons.people_alt_rounded,
          accentColor: const Color(0xFF2563EB),
          bgColor: const Color(0xFFEFF6FF),
        ),
        _buildMetricCard(
          title: 'PLEDGED GOLD',
          value: AppConstants.formatWeight(totalPledgedWeight),
          subtitle: '$totalGoldItems Collateral Items',
          icon: Icons.diamond_outlined,
          accentColor: AppTheme.secondaryTeal,
          bgColor: const Color(0xFFE4FAEF),
        ),
        _buildMetricCard(
          title: 'ACTIVE LOANS',
          value: totalActiveLoans.toString(),
          subtitle: 'Ongoing Contracts',
          icon: Icons.monetization_on_outlined,
          accentColor: const Color(0xFF4F46E5),
          bgColor: const Color(0xFFEEF2FF),
        ),
        _buildMetricCard(
          title: 'OUTSTANDING',
          value: AppConstants.formatCurrency(totalOutstanding),
          subtitle: 'Active Loan Dues',
          icon: Icons.account_balance_wallet_outlined,
          accentColor: const Color(0xFFE11D48),
          bgColor: const Color(0xFFFFF1F2),
        ),
      ],
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color accentColor,
    required Color bgColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: AppTheme.cardDecoration(hasShadow: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.6,
                  color: AppTheme.silverDark,
                ),
              ),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 16, color: accentColor),
              ),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: AppTheme.darkNavy,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10.5,
              color: AppTheme.silverDark,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // FILTER CHIP
  // ============================================================

  Widget _buildFilterChip(String value, String label) {
    final isSelected = _selectedFilterStatus == value;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) {
        setState(() {
          _selectedFilterStatus = value;
        });
      },
      selectedColor: AppTheme.darkNavy,
      backgroundColor: AppTheme.silverLight,
      labelStyle: TextStyle(
        fontSize: 11.5,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
        color: isSelected ? Colors.white : AppTheme.darkNavy,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(
          color: isSelected ? AppTheme.darkNavy : AppTheme.silverBorder,
          width: 0.8,
        ),
      ),
      showCheckmark: false,
    );
  }

  // ============================================================
  // DESKTOP DATA TABLE
  // ============================================================

  Widget _buildDesktopTable(List<Customer> customers) {
    return Container(
      width: double.infinity,
      decoration: AppTheme.cardDecoration(hasShadow: true),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Scrollbar(
              thumbVisibility: true,
              child: SingleChildScrollView(
                primary: true,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: constraints.maxWidth),
                    child: DataTable(
                      headingRowColor: WidgetStateProperty.all(AppTheme.sidebarBackground), // #57707A Teal
                      dataRowMinHeight: 62,
                      dataRowMaxHeight: 68,
                      columnSpacing: 24,
                      horizontalMargin: 18,
                      columns: [
                        _buildTableHeader('Customer Code'),
                        _buildTableHeader('Customer Name'),
                        _buildTableHeader('Contact Mobile'),
                        _buildTableHeader('Pledged Gold'),
                        _buildTableHeader('Active Loans'),
                        _buildTableHeader('Outstanding Balance'),
                        _buildTableHeader('Status'),
                        _buildTableHeader('Actions'),
                      ],
                      rows: customers.map((c) {
                        return DataRow(
                          cells: [
                            // CODE
                            DataCell(
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: AppTheme.silverLight,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: AppTheme.silverBorder),
                                ),
                                child: Text(
                                  c.customerCode,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.darkNavy,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                            ),

                            // NAME & AADHAAR
                            DataCell(
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _buildCustomerAvatar(c.photoUrl, c.name, radius: 18),
                                  const SizedBox(width: 12),
                                  Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        c.name,
                                        style: GoogleFonts.plusJakartaSans(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13.5,
                                          color: AppTheme.darkNavy,
                                        ),
                                      ),
                                      if (c.aadhaarNumber != null && c.aadhaarNumber!.isNotEmpty)
                                        Text(
                                          'Aadhaar: ${c.aadhaarNumber}',
                                          style: const TextStyle(
                                            fontSize: 10.5,
                                            color: AppTheme.silverDark,
                                          ),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),

                            // MOBILE
                            DataCell(
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.phone_outlined, size: 14, color: AppTheme.silverDark),
                                  const SizedBox(width: 5),
                                  Text(
                                    c.mobile,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: AppTheme.darkNavy,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // PLEDGED GOLD
                            DataCell(
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEF3C7),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: AppTheme.goldPrimary.withValues(alpha: 0.4)),
                                ),
                                child: Text(
                                  '${c.totalGoldItems} items (${AppConstants.formatWeight(c.totalGoldWeight)})',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11.5,
                                    color: AppTheme.goldDark,
                                  ),
                                ),
                              ),
                            ),

                            // ACTIVE LOANS
                            DataCell(
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                  color: c.activeLoans > 0 ? const Color(0xFFEFF6FF) : AppTheme.silverLight,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: c.activeLoans > 0 ? const Color(0xFF93C5FD) : AppTheme.silverBorder,
                                  ),
                                ),
                                child: Text(
                                  '${c.activeLoans} Active',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: c.activeLoans > 0 ? const Color(0xFF1D4ED8) : AppTheme.silverDark,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ),
                            ),

                            // OUTSTANDING
                            DataCell(
                              Text(
                                AppConstants.formatCurrency(c.totalOutstanding),
                                style: GoogleFonts.plusJakartaSans(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13.5,
                                  color: c.totalOutstanding > 0 ? const Color(0xFFE11D48) : AppTheme.silverDark,
                                ),
                              ),
                            ),

                            // STATUS
                            DataCell(
                              GoldBadge(status: c.status),
                            ),

                            // ACTIONS
                            DataCell(
                              ElevatedButton.icon(
                                onPressed: () {
                                  setState(() {
                                    _selectedCustomerIdForProfile = c.id;
                                    _autoOpenAddGoldForProfile = false;
                                  });
                                },
                                icon: const Icon(Icons.arrow_forward_rounded, size: 14),
                                label: const Text('View Profile'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppTheme.accentDarkTeal, // #245B64 Dark Teal
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  textStyle: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                              ),
                            ),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  DataColumn _buildTableHeader(String label) {
    return DataColumn(
      label: Text(
        label,
        style: GoogleFonts.plusJakartaSans(
          fontWeight: FontWeight.bold,
          fontSize: 12.5,
          color: Colors.white,
        ),
      ),
    );
  }

  // ============================================================
  // MOBILE CARDS LIST
  // ============================================================

  Widget _buildMobileCardsList(List<Customer> customers) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: customers.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final c = customers[index];

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: AppTheme.cardDecoration(hasShadow: true),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _buildCustomerAvatar(c.photoUrl, c.name, radius: 20),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          c.name,
                          style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: AppTheme.darkNavy,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: AppTheme.silverLight,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                c.customerCode,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.darkNavy,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              c.mobile,
                              style: const TextStyle(fontSize: 12, color: AppTheme.silverDark),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  GoldBadge(status: c.status),
                ],
              ),

              const Divider(height: 20, color: AppTheme.silverBorder),

              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Pledged Gold', style: TextStyle(fontSize: 10.5, color: AppTheme.silverDark)),
                      const SizedBox(height: 2),
                      Text(
                        '${c.totalGoldItems} items (${AppConstants.formatWeight(c.totalGoldWeight)})',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppTheme.goldDark),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text('Outstanding Dues', style: TextStyle(fontSize: 10.5, color: AppTheme.silverDark)),
                      const SizedBox(height: 2),
                      Text(
                        AppConstants.formatCurrency(c.totalOutstanding),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          color: c.totalOutstanding > 0 ? const Color(0xFFE11D48) : AppTheme.darkNavy,
                        ),
                      ),
                    ],
                  ),
                ],
              ),

              const SizedBox(height: 12),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    setState(() {
                      _selectedCustomerIdForProfile = c.id;
                      _autoOpenAddGoldForProfile = false;
                    });
                  },
                  icon: const Icon(Icons.arrow_forward, size: 15),
                  label: const Text('View Customer Profile'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.darkNavy,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// lib/screens/gold/gold_inventory_screen.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

import '../../config/constants.dart';
import '../../config/theme.dart';
import '../../models/gold_item.dart';
import '../../providers/gold_provider.dart';
import '../../services/api_service.dart';
import '../../widgets/gold_badge.dart';
import 'add_gold_screen.dart';

class GoldInventoryScreen extends StatefulWidget {
  final Function(int tab, {Map<String, dynamic>? initialParams})? onNavigate;
  final Map<String, dynamic>? initialParams;

  const GoldInventoryScreen({
    super.key,
    this.onNavigate,
    this.initialParams,
  });

  @override
  State<GoldInventoryScreen> createState() => _GoldInventoryScreenState();
}

class _GoldInventoryScreenState extends State<GoldInventoryScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _selectedStatusFilter = 'ALL';
  bool _showAddGoldForm = false;

  @override
  void initState() {
    super.initState();

    if (widget.initialParams?['action'] == 'add_gold') {
      _showAddGoldForm = true;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<GoldProvider>().fetchGoldItems();
      }
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _openAddGoldModal() {
    setState(() {
      _showAddGoldForm = true;
    });
  }

  void _fetchWithFilters({String? search, String? status}) {
    final provider = context.read<GoldProvider>();
    provider.fetchGoldItems(
      status: status ?? (_selectedStatusFilter == 'ALL' ? null : _selectedStatusFilter),
      search: search ?? _searchCtrl.text.trim(),
    );
  }

  Widget _buildGoldPhoto(String? photoUrl, {double size = 36}) {
    final resolved = ApiService.resolvePhotoUrl(photoUrl);

    if (resolved != null && resolved.isNotEmpty) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: AppTheme.goldLight,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: AppTheme.goldPrimary.withValues(alpha: 0.4)),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(7),
          child: Image.network(
            resolved,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const Icon(Icons.diamond_outlined, size: 20, color: AppTheme.goldDark),
          ),
        ),
      );
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppTheme.goldLight,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppTheme.goldPrimary.withValues(alpha: 0.4)),
      ),
      child: const Icon(Icons.diamond_outlined, size: 20, color: AppTheme.goldDark),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_showAddGoldForm) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: AddGoldScreen(
          customerId: widget.initialParams?['customer_id'],
          onBack: () {
            setState(() => _showAddGoldForm = false);
            context.read<GoldProvider>().fetchGoldItems();
          },
        ),
      );
    }

    final provider = context.watch<GoldProvider>();
    final items = provider.goldItems;

    final width = MediaQuery.of(context).size.width;
    final isMobile = width < 600;
    final isTablet = width >= 600 && width < 1100;
    final isDesktop = width >= 1100;

    // Weight calculations
    double totalWeight = 0.0;
    double availableWeight = 0.0;
    double pledgedWeight = 0.0;
    double releasedWeight = 0.0;

    for (final item in items) {
      final weight = item.weight;
      totalWeight += weight;
      if (item.status == 'AVAILABLE') availableWeight += weight;
      if (item.status == 'PLEDGED') pledgedWeight += weight;
      if (item.status == 'RELEASED') releasedWeight += weight;
    }

    return Scaffold(
      backgroundColor: AppTheme.backgroundLight,
      body: SingleChildScrollView(
        padding: EdgeInsets.all(isMobile ? 12 : 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. TOP METRIC KPI CARDS
            _buildKpiSection(
              totalCount: items.length,
              totalWeight: totalWeight,
              pledgedWeight: pledgedWeight,
              availableWeight: availableWeight,
              releasedWeight: releasedWeight,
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
                      // SEARCH
                      Expanded(
                        child: TextField(
                          controller: _searchCtrl,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 13.5,
                            color: AppTheme.darkNavy,
                            fontWeight: FontWeight.w600,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Search Gold Item Name, Customer, Code...',
                            hintStyle: const TextStyle(color: AppTheme.silverDark, fontSize: 13),
                            prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.goldDark, size: 20),
                            suffixIcon: _searchCtrl.text.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear_rounded, size: 18, color: AppTheme.silverDark),
                                    onPressed: () {
                                      _searchCtrl.clear();
                                      _fetchWithFilters();
                                      setState(() {});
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
                            _fetchWithFilters(search: val.trim());
                            setState(() {});
                          },
                        ),
                      ),

                      const SizedBox(width: 12),

                      // ADD GOLD BUTTON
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
                          onPressed: _openAddGoldModal,
                          icon: const Icon(Icons.add_rounded, size: 19, color: AppTheme.darkNavy),
                          label: Text(
                            isMobile ? 'Add' : 'Add Gold Item',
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
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // FILTER CHIPS ROW
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          child: Row(
                            children: [
                              _buildFilterChip('ALL', 'All Gold Items (${items.length})'),
                              const SizedBox(width: 8),
                              _buildFilterChip('PLEDGED', 'Pledged'),
                              const SizedBox(width: 8),
                              _buildFilterChip('AVAILABLE', 'Available'),
                              const SizedBox(width: 8),
                              _buildFilterChip('RELEASED', 'Released'),
                            ],
                          ),
                        ),
                      ),
                      if (!isMobile)
                        Text(
                          'Showing ${items.length} Vault Items',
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

            // 3. MAIN DATA TABLE / CARDS
            if (provider.isLoading)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(60),
                decoration: AppTheme.cardDecoration(),
                child: const Center(
                  child: CircularProgressIndicator(color: AppTheme.goldPrimary),
                ),
              )
            else if (items.isEmpty)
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
                          Icons.diamond_outlined,
                          size: 48,
                          color: AppTheme.goldDark,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No Gold Items Found',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.darkNavy,
                        ),
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'No collateral gold items match your selected status filter or search query.',
                        style: TextStyle(color: AppTheme.silverDark, fontSize: 13),
                      ),
                      const SizedBox(height: 18),
                      ElevatedButton.icon(
                        onPressed: _openAddGoldModal,
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Add Gold Item', style: TextStyle(fontWeight: FontWeight.bold)),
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
            else if (isDesktop)
              _buildDesktopTable(items)
            else
              _buildMobileCardsList(items),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // KPI METRIC CARDS ROW
  // ============================================================

  Widget _buildKpiSection({
    required int totalCount,
    required double totalWeight,
    required double pledgedWeight,
    required double availableWeight,
    required double releasedWeight,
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
          title: 'TOTAL VAULT GOLD',
          value: AppConstants.formatWeight(totalWeight),
          subtitle: '$totalCount Registered Items',
          icon: Icons.diamond_outlined,
          accentColor: AppTheme.secondaryTeal,
          bgColor: const Color(0xFFE4FAEF),
        ),
        _buildMetricCard(
          title: 'PLEDGED COLLATERAL',
          value: AppConstants.formatWeight(pledgedWeight),
          subtitle: 'Active Pawn Collateral',
          icon: Icons.lock_outline_rounded,
          accentColor: const Color(0xFFE11D48),
          bgColor: const Color(0xFFFFF1F2),
        ),
        _buildMetricCard(
          title: 'AVAILABLE UNPLEDGED',
          value: AppConstants.formatWeight(availableWeight),
          subtitle: 'Ready for Pawn Loan',
          icon: Icons.check_circle_outline_rounded,
          accentColor: const Color(0xFF059669),
          bgColor: const Color(0xFFECFDF5),
        ),
        _buildMetricCard(
          title: 'RELEASED GOLD',
          value: AppConstants.formatWeight(releasedWeight),
          subtitle: 'Returned / Settled',
          icon: Icons.lock_open_rounded,
          accentColor: const Color(0xFF2563EB),
          bgColor: const Color(0xFFEFF6FF),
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: AppTheme.cardDecoration(hasShadow: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                    color: AppTheme.silverDark,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: bgColor,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(icon, size: 15, color: accentColor),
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
                fontSize: 17,
                fontWeight: FontWeight.w900,
                color: AppTheme.darkNavy,
              ),
            ),
          ),
          const SizedBox(height: 1),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10,
              color: AppTheme.silverDark,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String value, String label) {
    final isSelected = _selectedStatusFilter == value;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) {
        setState(() {
          _selectedStatusFilter = value;
        });
        _fetchWithFilters();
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

  Widget _buildDesktopTable(List<GoldItem> items) {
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
                      columnSpacing: 26,
                      horizontalMargin: 18,
                      columns: [
                        _buildTableHeader('Item Code'),
                        _buildTableHeader('Gold Item Name'),
                        _buildTableHeader('Purity'),
                        _buildTableHeader('Net Weight (g)'),
                        _buildTableHeader('Customer Owner'),
                        _buildTableHeader('Vault Status'),
                      ],
                      rows: items.map((item) {
                        return DataRow(
                          cells: [
                            // ITEM CODE
                            DataCell(
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                decoration: BoxDecoration(
                                  color: AppTheme.silverLight,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: AppTheme.silverBorder),
                                ),
                                child: Text(
                                  item.itemCode ?? 'G-${item.id}',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.darkNavy,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                            ),

                            // ITEM NAME & PHOTO
                            DataCell(
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _buildGoldPhoto(item.photoUrl),
                                  const SizedBox(width: 12),
                                  Text(
                                    item.name,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13.5,
                                      color: AppTheme.darkNavy,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // PURITY BADGE
                            DataCell(
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFEF3C7),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(color: AppTheme.goldPrimary.withValues(alpha: 0.4)),
                                ),
                                child: Text(
                                  item.purity,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11.5,
                                    color: AppTheme.goldDark,
                                  ),
                                ),
                              ),
                            ),

                            // WEIGHT
                            DataCell(
                              Text(
                                AppConstants.formatWeight(item.weight),
                                style: GoogleFonts.plusJakartaSans(
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13.5,
                                  color: AppTheme.darkNavy,
                                ),
                              ),
                            ),

                            // CUSTOMER OWNER
                            DataCell(
                              Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.customerName ?? 'Customer',
                                    style: GoogleFonts.plusJakartaSans(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: AppTheme.darkNavy,
                                    ),
                                  ),
                                  if ((item.customerCode ?? '').isNotEmpty)
                                    Text(
                                      item.customerCode!,
                                      style: const TextStyle(fontSize: 10.5, color: AppTheme.silverDark),
                                    ),
                                ],
                              ),
                            ),

                            // VAULT STATUS
                            DataCell(
                              GoldBadge(status: item.status),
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

  Widget _buildMobileCardsList(List<GoldItem> items) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final item = items[index];

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: AppTheme.cardDecoration(hasShadow: true),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _buildGoldPhoto(item.photoUrl, size: 40),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.name,
                          style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: AppTheme.darkNavy,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Purity: ${item.purity} • Code: ${item.itemCode ?? "G-${item.id}"}',
                          style: const TextStyle(fontSize: 11.5, color: AppTheme.silverDark),
                        ),
                      ],
                    ),
                  ),
                  GoldBadge(status: item.status),
                ],
              ),
              const Divider(height: 18, color: AppTheme.silverBorder),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Owner', style: TextStyle(fontSize: 10.5, color: AppTheme.silverDark)),
                      Text(
                        item.customerName ?? 'Customer',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: AppTheme.darkNavy),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const Text('Gold Weight', style: TextStyle(fontSize: 10.5, color: AppTheme.silverDark)),
                      Text(
                        AppConstants.formatWeight(item.weight),
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: AppTheme.goldDark,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

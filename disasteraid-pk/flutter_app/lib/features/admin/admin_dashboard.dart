import 'package:disasteraid_pk/features/admin/admin_audit_screen.dart';
import 'package:disasteraid_pk/features/admin/admin_request_screen.dart';
import 'package:disasteraid_pk/features/admin/admin_reports_screen.dart';
import 'package:disasteraid_pk/features/admin/admin_donations_screen.dart';
import 'package:disasteraid_pk/features/admin/admin_in_kind_screen.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';
import '../../core/auth/auth_provider.dart';
import '../../core/api/api_client.dart';
import '../../core/utils/safe_data_handler.dart';
import '../../../shared/widgets/error_state.dart';
import 'admin_ngos_screen.dart';
import 'admin_campaigns_screen.dart';
import 'admin_withdrawals_screen.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Theme constants
// ─────────────────────────────────────────────────────────────────────────────

class _AppColors {
  static const primary = Color(0xFF1A73E8);
  static const primaryDark = Color(0xFF1557B0);
  static const accent = Color(0xFF00BCD4);
  static const success = Color(0xFF34A853);
  static const warning = Color(0xFFFBBC04);
  static const error = Color(0xFFEA4335);
  static const cardBg = Color(0xFFF8FAFF);
  static const surface = Colors.white;
}

// ─────────────────────────────────────────────────────────────────────────────
// Nav item model
// ─────────────────────────────────────────────────────────────────────────────

class _NavItem {
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  final Color color;
  const _NavItem(this.icon, this.selectedIcon, this.label, this.color);
}

// ─────────────────────────────────────────────────────────────────────────────
// AdminDashboard
// ─────────────────────────────────────────────────────────────────────────────

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard> {
  int _index = 0;

  static const _navItems = [
    _NavItem(Icons.dashboard_outlined, Icons.dashboard, 'Dashboard',
        _AppColors.primary),
    _NavItem(
        Icons.business_outlined, Icons.business, 'NGOs', _AppColors.success),
    _NavItem(Icons.campaign_outlined, Icons.campaign, 'Campaigns',
        _AppColors.warning),
    _NavItem(Icons.payments_outlined, Icons.payments, 'Donations',
        Color(0xFF9C27B0)),
    _NavItem(Icons.account_balance_wallet_outlined,
        Icons.account_balance_wallet, 'Withdrawals', Color(0xFF00BCD4)),
    _NavItem(Icons.inbox_outlined, Icons.inbox, 'Requests', _AppColors.error),
    _NavItem(Icons.inventory_2_outlined, Icons.inventory_2, 'In-Kind',
        Color(0xFF009688)),
    _NavItem(Icons.bar_chart_outlined, Icons.bar_chart, 'Reports',
        Color(0xFF5C6BC0)),
    _NavItem(
        Icons.history_outlined, Icons.history, 'Audit Log', Color(0xFF795548)),
  ];

  final List<Widget> _screens = const [
    _AdminStatsTab(),
    AdminNgosScreen(),
    AdminCampaignsScreen(),
    AdminDonationsScreen(),
    AdminWithdrawalsScreen(),
    AdminRequestsScreen(),
    AdminInKindScreen(),
    AdminReportsScreen(),
    AdminAuditScreen(),
  ];

  // Bottom nav shows first 5 tabs
  static const _bottomNavCount = 5;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final currentItem = _navItems[_index];

    return Scaffold(
      backgroundColor: _AppColors.cardBg,
      appBar: _buildAppBar(currentItem, cs),
      drawer: _buildDrawer(context, cs),
      bottomNavigationBar: _buildBottomNav(),
      body: SafeArea(
        top: false,
        child: IndexedStack(
          index: _index,
          children: _screens,
        ),
      ),
    );
  }

  // ── AppBar ──────────────────────────────────────────────────────────────────

  PreferredSizeWidget _buildAppBar(_NavItem currentItem, ColorScheme cs) {
    return AppBar(
      elevation: 0,
      scrolledUnderElevation: 0,
      backgroundColor: _AppColors.surface,
      surfaceTintColor: Colors.transparent,
      leading: Builder(
        builder: (ctx) => IconButton(
          icon: Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: _AppColors.cardBg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Icon(Icons.menu_rounded, size: 20, color: cs.onSurface),
          ),
          onPressed: () => Scaffold.of(ctx).openDrawer(),
        ),
      ),
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: currentItem.color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(currentItem.selectedIcon,
                size: 18, color: currentItem.color),
          ),
          const SizedBox(width: 10),
          Text(
            currentItem.label,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: Color(0xFF1A1A2E),
              letterSpacing: -0.3,
            ),
          ),
        ],
      ),
      actions: [
        _buildAdminAvatar(),
        const SizedBox(width: 8),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(
          height: 1,
          color: Colors.grey.shade100,
        ),
      ),
    );
  }

  Widget _buildAdminAvatar() {
    return GestureDetector(
      onTap: () => context.read<AuthProvider>().logout(),
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: _AppColors.error.withOpacity(0.08),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: _AppColors.error.withOpacity(0.2)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.logout_rounded, size: 15, color: _AppColors.error),
            const SizedBox(width: 5),
            Text(
              'Logout',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _AppColors.error,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Drawer ──────────────────────────────────────────────────────────────────

  Widget _buildDrawer(BuildContext context, ColorScheme cs) {
    return NavigationDrawer(
      selectedIndex: _index,
      onDestinationSelected: (i) {
        setState(() => _index = i);
        Navigator.pop(context);
      },
      backgroundColor: _AppColors.surface,
      indicatorColor: _AppColors.primary.withOpacity(0.1),
      children: [
        // ── Header ──
        _DrawerHeader(),

        const SizedBox(height: 8),

        // ── Main section label ──
        _DrawerSectionLabel('MAIN'),

        // Tabs 0–6
        for (int i = 0; i <= 6; i++) _buildDrawerDestination(_navItems[i]),

        // ── Analytics section label ──
        _DrawerSectionLabel('ANALYTICS'),

        // Tabs 7–8
        for (int i = 7; i < _navItems.length; i++)
          _buildDrawerDestination(_navItems[i]),

        const SizedBox(height: 16),
      ],
    );
  }

  NavigationDrawerDestination _buildDrawerDestination(_NavItem item) {
    return NavigationDrawerDestination(
      icon: Container(
        padding: const EdgeInsets.all(2),
        child: Icon(item.icon, size: 22),
      ),
      selectedIcon: Container(
        padding: const EdgeInsets.all(2),
        child: Icon(item.selectedIcon, size: 22, color: item.color),
      ),
      label: Text(
        item.label,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
      ),
    );
  }

  // ── Bottom Nav ──────────────────────────────────────────────────────────────

  Widget _buildBottomNav() {
    final bottomIndex = _index < _bottomNavCount ? _index : 0;

    return Container(
      decoration: BoxDecoration(
        color: _AppColors.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: NavigationBar(
          selectedIndex: bottomIndex,
          onDestinationSelected: (i) => setState(() => _index = i),
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          shadowColor: Colors.transparent,
          elevation: 0,
          indicatorColor: _AppColors.primary.withOpacity(0.12),
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          height: 64,
          destinations: List.generate(_bottomNavCount, (i) {
            final item = _navItems[i];
            final isSelected = bottomIndex == i;
            return NavigationDestination(
              icon: Icon(item.icon,
                  size: 22,
                  color: isSelected ? item.color : Colors.grey.shade500),
              selectedIcon:
                  Icon(item.selectedIcon, size: 22, color: item.color),
              label: item.label,
            );
          }),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Drawer Header
// ─────────────────────────────────────────────────────────────────────────────

class _DrawerHeader extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_AppColors.primary, _AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.admin_panel_settings_rounded,
                color: Colors.white, size: 26),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Admin Panel',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'DisasterAid PK',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Drawer Section Label
// ─────────────────────────────────────────────────────────────────────────────

class _DrawerSectionLabel extends StatelessWidget {
  final String label;
  const _DrawerSectionLabel(this.label);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 16, 28, 4),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: Colors.grey.shade400,
          letterSpacing: 1.5,
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Stats Tab
// ─────────────────────────────────────────────────────────────────────────────

class _AdminStatsTab extends StatefulWidget {
  const _AdminStatsTab();

  @override
  State<_AdminStatsTab> createState() => _AdminStatsTabState();
}

class _AdminStatsTabState extends State<_AdminStatsTab> {
  Map<String, dynamic>? _stats;
  bool _loading = true;
  String? _error;
  final _api = ApiClient();
  final _currency =
      NumberFormat.currency(locale: 'en_PK', symbol: 'PKR ', decimalDigits: 0);

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  Future<void> _loadStats() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await _api.dio.get('/admin/stats');
      if (mounted) {
        setState(() {
          _stats = SafeDataHandler.extractMap(res.data);
          _loading = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted)
        setState(() {
          _error = e.message;
          _loading = false;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _error = 'Failed to load stats';
          _loading = false;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: _loading
          ? _buildShimmer()
          : _error != null
              ? ErrorState(message: _error!, onRetry: _loadStats)
              : _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_stats == null) return const Center(child: Text('No data'));

    final users = _stats!['users'] ?? {};
    final ngos = _stats!['ngos'] ?? {};
    final campaigns = _stats!['campaigns'] ?? {};
    final donations = _stats!['donations'] ?? {};

    return RefreshIndicator(
      onRefresh: _loadStats,
      color: _AppColors.primary,
      child: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
              child: _buildWelcomeBanner(),
            ),
          ),
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 20, 16, 0),
              child: _SectionHeader(
                  title: 'Platform Overview', icon: Icons.people_outline),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            sliver: SliverGrid.count(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.35,
              children: [
                _StatCard(
                  title: 'Total Users',
                  value: '${users['total'] ?? 0}',
                  icon: Icons.people_rounded,
                  color: _AppColors.primary,
                  subtitle: 'registered',
                ),
                _StatCard(
                  title: 'Donors',
                  value: '${users['donors'] ?? 0}',
                  icon: Icons.favorite_rounded,
                  color: const Color(0xFFE91E63),
                  subtitle: 'active',
                ),
                _StatCard(
                  title: 'NGOs',
                  value: '${ngos['approved'] ?? 0}/${users['ngos'] ?? 0}',
                  icon: Icons.verified_rounded,
                  color: _AppColors.success,
                  subtitle: 'approved',
                ),
                _StatCard(
                  title: 'Pending NGOs',
                  value: '${ngos['pending'] ?? 0}',
                  icon: Icons.pending_rounded,
                  color: const Color(0xFFFF6F00),
                  subtitle: 'to review',
                ),
              ],
            ),
          ),
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 24, 16, 0),
              child: _SectionHeader(
                  title: 'Campaigns & Donations', icon: Icons.campaign_rounded),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            sliver: SliverGrid.count(
              crossAxisCount: 2,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.35,
              children: [
                _StatCard(
                  title: 'Active Campaigns',
                  value:
                      '${campaigns['active'] ?? 0}/${campaigns['total'] ?? 0}',
                  icon: Icons.campaign_rounded,
                  color: const Color(0xFF009688),
                  subtitle: 'running',
                ),
                _StatCard(
                  title: 'Total Raised',
                  value:
                      _currency.format(_parseAmount(donations['total_amount'])),
                  icon: Icons.volunteer_activism_rounded,
                  color: const Color(0xFF9C27B0),
                  subtitle: 'collected',
                ),
                _StatCard(
                  title: 'Total Target',
                  value:
                      _currency.format(_parseAmount(campaigns['total_target'])),
                  icon: Icons.flag_rounded,
                  color: const Color(0xFF3F51B5),
                  subtitle: 'goal',
                ),
                _StatCard(
                  title: 'Donations',
                  value: '${donations['total_donations'] ?? 0}',
                  icon: Icons.receipt_long_rounded,
                  color: const Color(0xFF795548),
                  subtitle: 'transactions',
                ),
              ],
            ),
          ),
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 24, 16, 0),
              child: _SectionHeader(
                  title: 'In-Kind Donations', icon: Icons.inventory_2_rounded),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              child: _InKindSummaryCard(
                onTap: () {
                  final state =
                      context.findAncestorStateOfType<_AdminDashboardState>();
                  state?.setState(() => state._index = 6);
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWelcomeBanner() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_AppColors.primary, Color(0xFF2196F3)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: _AppColors.primary.withValues(alpha: 0.3),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Welcome back,',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'Admin 👋',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Here\'s what\'s happening today.',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.75),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.15),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.admin_panel_settings_rounded,
                color: Colors.white, size: 30),
          ),
        ],
      ),
    );
  }

  double _parseAmount(dynamic val) {
    if (val == null) return 0;
    if (val is num) return val.toDouble();
    return double.tryParse(val.toString()) ?? 0;
  }

  Widget _buildShimmer() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _ShimmerBox(height: 90, radius: 16),
        const SizedBox(height: 20),
        _ShimmerBox(height: 18, width: 160, radius: 6),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.35,
          children: List.generate(
              4, (_) => const _ShimmerBox(height: 100, radius: 14)),
        ),
        const SizedBox(height: 20),
        const _ShimmerBox(height: 18, width: 200, radius: 6),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.35,
          children: List.generate(
              4, (_) => const _ShimmerBox(height: 100, radius: 14)),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Section Header
// ─────────────────────────────────────────────────────────────────────────────

class _SectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;
  const _SectionHeader({required this.title, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: _AppColors.primary),
        const SizedBox(width: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1A1A2E),
            letterSpacing: -0.3,
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Shimmer Box helper
// ─────────────────────────────────────────────────────────────────────────────

class _ShimmerBox extends StatelessWidget {
  final double height;
  final double? width;
  final double radius;
  const _ShimmerBox({required this.height, this.width, required this.radius});

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: Colors.grey.shade200,
      highlightColor: Colors.grey.shade100,
      child: Container(
        height: height,
        width: width,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// In-Kind Summary Card
// ─────────────────────────────────────────────────────────────────────────────

class _InKindSummaryCard extends StatefulWidget {
  final VoidCallback onTap;
  const _InKindSummaryCard({required this.onTap});

  @override
  State<_InKindSummaryCard> createState() => _InKindSummaryCardState();
}

class _InKindSummaryCardState extends State<_InKindSummaryCard> {
  int _total = 0;
  int _pending = 0;
  bool _loading = true;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final res = await ApiClient.instance.get('/in-kind/admin/all');
      final List data = SafeDataHandler.extractList(res.data);
      int pending = 0;
      for (final d in data) {
        if ((d['status'] ?? '') == 'available') pending++;
      }
      if (mounted) {
        setState(() {
          _total = data.length;
          _pending = pending;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _error ? _load : widget.onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFF009688).withOpacity(0.2)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF009688).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                _error
                    ? Icons.error_outline_rounded
                    : Icons.inventory_2_rounded,
                color: _error ? _AppColors.error : const Color(0xFF009688),
                size: 26,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: _loading
                  ? const Text('Loading...',
                      style: TextStyle(color: Colors.grey))
                  : _error
                      ? const Text('Failed to load. Tap to retry.',
                          style:
                              TextStyle(color: _AppColors.error, fontSize: 13))
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '$_total total donations',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF1A1A2E),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '$_pending currently available',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade500,
                              ),
                            ),
                          ],
                        ),
            ),
            if (!_loading && !_error)
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF009688).withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.arrow_forward_rounded,
                    size: 16, color: Color(0xFF009688)),
              ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Stat Card
// ─────────────────────────────────────────────────────────────────────────────

class _StatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final String subtitle;

  const _StatCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.15)),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.08),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, color: color, size: 18),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                    color: color,
                    letterSpacing: 0.3,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: color,
                letterSpacing: -0.5,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            title,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: Color(0xFF8A8A9A),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

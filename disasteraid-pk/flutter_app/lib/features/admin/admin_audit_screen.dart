import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shimmer/shimmer.dart';
import '../../core/api/api_client.dart';
import '../../core/utils/safe_data_handler.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../../shared/widgets/error_state.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Constants
// ─────────────────────────────────────────────────────────────────────────────

class _AuditColors {
  static const approve = Color(0xFF34A853);
  static const reject = Color(0xFFEA4335);
  static const cancel = Color(0xFFFF6F00);
  static const update = Color(0xFF1A73E8);
  static const create = Color(0xFF009688);
  static const neutral = Color(0xFF8A8A9A);
}

// ─────────────────────────────────────────────────────────────────────────────
// Filter model
// ─────────────────────────────────────────────────────────────────────────────

class _FilterItem {
  final String label;
  final String? targetType; // null = all
  final IconData icon;
  const _FilterItem(this.label, this.targetType, this.icon);
}

const _filters = [
  _FilterItem('All', null, Icons.list_rounded),
  _FilterItem('NGOs', 'ngo', Icons.business_rounded),
  _FilterItem(
      'Withdrawals', 'withdrawal', Icons.account_balance_wallet_rounded),
  _FilterItem('Campaigns', 'campaign', Icons.campaign_rounded),
  _FilterItem('In-Kind', 'in_kind', Icons.inventory_2_rounded),
  _FilterItem('Users', 'user', Icons.people_rounded),
];

// ─────────────────────────────────────────────────────────────────────────────
// Screen
// ─────────────────────────────────────────────────────────────────────────────

class AdminAuditScreen extends StatefulWidget {
  const AdminAuditScreen({super.key});

  @override
  State<AdminAuditScreen> createState() => _AdminAuditScreenState();
}

class _AdminAuditScreenState extends State<AdminAuditScreen> {
  List _logs = [];
  bool _loading = true;
  String? _error;
  int _selectedFilter = 0; // index into _filters
  final _api = ApiClient();

  @override
  void initState() {
    super.initState();
    _loadLogs();
  }

  Future<void> _loadLogs() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final targetType = _filters[_selectedFilter].targetType;
      final res = await _api.dio.get(
        '/admin/audit-logs',
        queryParameters: {
          if (targetType != null) 'target_type': targetType,
          'limit': 100,
        },
      );
      if (mounted) {
        setState(() {
          _logs = SafeDataHandler.extractList(res.data);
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
          _error = 'Failed to load audit logs';
          _loading = false;
        });
    }
  }

  void _onFilterTap(int index) {
    if (_selectedFilter == index) return;
    setState(() => _selectedFilter = index);
    _loadLogs();
  }

  // ── Action helpers ──────────────────────────────────────────────────────────

  Color _actionColor(String action) {
    final a = action.toUpperCase();
    if (a.contains('APPROVE')) return _AuditColors.approve;
    if (a.contains('REJECT')) return _AuditColors.reject;
    if (a.contains('CANCEL')) return _AuditColors.cancel;
    if (a.contains('UPDATE') || a.contains('SUSPEND'))
      return _AuditColors.update;
    if (a.contains('CREATE')) return _AuditColors.create;
    return _AuditColors.neutral;
  }

  IconData _actionIcon(String action) {
    final a = action.toUpperCase();
    if (a.contains('APPROVE')) return Icons.check_circle_rounded;
    if (a.contains('REJECT')) return Icons.cancel_rounded;
    if (a.contains('CANCEL')) return Icons.remove_circle_rounded;
    if (a.contains('SUSPEND')) return Icons.block_rounded;
    if (a.contains('CREATE')) return Icons.add_circle_rounded;
    if (a.contains('UPDATE')) return Icons.edit_rounded;
    if (a.contains('NGO')) return Icons.business_rounded;
    if (a.contains('WITHDRAWAL')) return Icons.account_balance_wallet_rounded;
    if (a.contains('IN_KIND')) return Icons.inventory_2_rounded;
    if (a.contains('CAMPAIGN')) return Icons.campaign_rounded;
    return Icons.history_rounded;
  }

  String _actionLabel(String action) {
    const map = {
      'APPROVE_NGO': 'Approved NGO',
      'REJECT_NGO': 'Rejected NGO',
      'SUSPEND_NGO': 'Suspended NGO',
      'WITHDRAWAL_APPROVED': 'Approved Withdrawal',
      'WITHDRAWAL_COMPLETED': 'Completed Withdrawal',
      'WITHDRAWAL_REJECTED': 'Rejected Withdrawal',
      'CREATE_IN_KIND': 'Created In-Kind Donation',
      'APPROVE_IN_KIND_REQUEST': 'Approved In-Kind Request',
      'CANCEL_IN_KIND': 'Cancelled In-Kind Donation',
      'UPDATE_IN_KIND_STATUS': 'Updated In-Kind Status',
      'UPDATE_CAMPAIGN_STATUS': 'Updated Campaign Status',
      'APPROVE_AID_REQUEST': 'Approved Aid Request',
      'REJECT_AID_REQUEST': 'Rejected Aid Request',
    };
    return map[action] ?? action.replaceAll('_', ' ');
  }

  Color _targetTypeColor(String? type) {
    switch (type) {
      case 'ngo':
        return const Color(0xFF34A853);
      case 'withdrawal':
        return const Color(0xFF1A73E8);
      case 'campaign':
        return const Color(0xFFFBBC04);
      case 'in_kind':
        return const Color(0xFF009688);
      case 'user':
        return const Color(0xFF9C27B0);
      default:
        return _AuditColors.neutral;
    }
  }

  String _targetTypeLabel(String? type) {
    switch (type) {
      case 'ngo':
        return 'NGO';
      case 'withdrawal':
        return 'Withdrawal';
      case 'campaign':
        return 'Campaign';
      case 'in_kind':
        return 'In-Kind';
      case 'user':
        return 'User';
      default:
        return type ?? 'Unknown';
    }
  }

  // ── Time helpers ────────────────────────────────────────────────────────────

  String _timeAgo(dynamic date) {
    if (date == null) return 'N/A';
    try {
      final dt = DateTime.parse(date.toString()).toLocal();
      final diff = DateTime.now().difference(dt);
      if (diff.inSeconds < 60) return 'Just now';
      if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
      if (diff.inHours < 24) return '${diff.inHours}h ago';
      if (diff.inDays < 7) return '${diff.inDays}d ago';
      return DateFormat('dd MMM yyyy').format(dt);
    } catch (_) {
      return date.toString();
    }
  }

  String _fullDateTime(dynamic date) {
    if (date == null) return 'N/A';
    try {
      final dt = DateTime.parse(date.toString()).toLocal();
      return DateFormat('dd MMM yyyy, hh:mm a').format(dt);
    } catch (_) {
      return date.toString();
    }
  }

  // ─────────────────────────────────────────────────────────────────────────────
  // Build
  // ─────────────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _buildFilterBar(),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: _loading
                ? _buildShimmer()
                : _error != null
                    ? ErrorState(message: _error!, onRetry: _loadLogs)
                    : _logs.isEmpty
                        ? _buildEmpty()
                        : _buildList(),
          ),
        ),
      ],
    );
  }

  // ── Filter bar ──────────────────────────────────────────────────────────────

  Widget _buildFilterBar() {
    return Container(
      color: Colors.white,
      child: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: List.generate(_filters.length, (i) {
                final f = _filters[i];
                final selected = _selectedFilter == i;
                final color = selected
                    ? (f.targetType != null
                        ? _targetTypeColor(f.targetType)
                        : const Color(0xFF1A73E8))
                    : Colors.transparent;

                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: GestureDetector(
                    onTap: () => _onFilterTap(i),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: selected
                            ? color.withOpacity(0.12)
                            : const Color(0xFFF5F5F5),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: selected ? color : Colors.transparent,
                          width: 1.5,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            f.icon,
                            size: 15,
                            color: selected ? color : const Color(0xFF8A8A9A),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            f.label,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w500,
                              color: selected ? color : const Color(0xFF8A8A9A),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
          Container(height: 1, color: Colors.grey.shade100),
        ],
      ),
    );
  }

  // ── Log list ────────────────────────────────────────────────────────────────

  Widget _buildList() {
    return RefreshIndicator(
      onRefresh: _loadLogs,
      color: const Color(0xFF1A73E8),
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        itemCount: _logs.length,
        itemBuilder: (_, i) => _buildLogCard(_logs[i], i),
      ),
    );
  }

  Widget _buildLogCard(Map log, int index) {
    final action = (log['action'] ?? '').toString();
    final color = _actionColor(action);
    final icon = _actionIcon(action);
    final targetType = log['target_type']?.toString();
    final targetName =
        log['target_name']?.toString() ?? 'ID #${log['target_id'] ?? '?'}';
    final adminName = log['admin_name']?.toString() ?? 'Unknown';
    final reason = log['reason']?.toString();
    final oldVal = log['old_value'];
    final newVal = log['new_value'];
    final ip = log['ip_address']?.toString();
    final logId = log['id']?.toString() ?? '?';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade100),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // ── Colored left accent + header ───────────────────────────────────
          Container(
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(color: color, width: 4),
              ),
            ),
            child: ExpansionTile(
              tilePadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              childrenPadding: EdgeInsets.zero,
              leading: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              title: Text(
                _actionLabel(action),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF1A1A2E),
                  letterSpacing: -0.2,
                ),
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 5),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Target name + type badge
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            targetName,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: Color(0xFF444466),
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        _TypeBadge(
                          label: _targetTypeLabel(targetType),
                          color: _targetTypeColor(targetType),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    // Admin + time
                    Row(
                      children: [
                        Icon(Icons.person_outline_rounded,
                            size: 12, color: Colors.grey.shade400),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            adminName,
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey.shade500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Icon(Icons.access_time_rounded,
                            size: 12, color: Colors.grey.shade400),
                        const SizedBox(width: 4),
                        Text(
                          _timeAgo(log['created_at']),
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              // ── Expanded detail ────────────────────────────────────────────
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFF),
                    border: Border(
                      top: BorderSide(color: Colors.grey.shade100),
                      left: BorderSide(color: color, width: 4),
                    ),
                  ),
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Old → New value
                      if (oldVal != null || newVal != null)
                        _buildChangeRow(oldVal, newVal, color),

                      // Reason
                      if (reason != null && reason.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        _buildInfoRow(
                          Icons.info_outline_rounded,
                          'Reason',
                          reason,
                          const Color(0xFF1A73E8),
                        ),
                      ],

                      const SizedBox(height: 10),
                      // Metadata row
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Column(
                          children: [
                            _buildMetaRow(
                              Icons.fingerprint_rounded,
                              'Log ID',
                              '#$logId',
                            ),
                            const SizedBox(height: 8),
                            _buildMetaRow(
                              Icons.schedule_rounded,
                              'Full Time',
                              _fullDateTime(log['created_at']),
                            ),
                            if (ip != null) ...[
                              const SizedBox(height: 8),
                              _buildMetaRow(
                                Icons.computer_rounded,
                                'IP Address',
                                ip,
                              ),
                            ],
                            if (log['admin_email'] != null) ...[
                              const SizedBox(height: 8),
                              _buildMetaRow(
                                Icons.email_outlined,
                                'Admin Email',
                                log['admin_email'].toString(),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildChangeRow(dynamic oldVal, dynamic newVal, Color color) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (oldVal != null)
          Expanded(
            child: _buildValueBox(
              'Before',
              oldVal.toString(),
              const Color(0xFFEA4335),
              Icons.remove_circle_outline_rounded,
            ),
          ),
        if (oldVal != null && newVal != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 20),
            child: Icon(Icons.arrow_forward_rounded,
                size: 16, color: Colors.grey.shade400),
          ),
        if (newVal != null)
          Expanded(
            child: _buildValueBox(
              'After',
              newVal.toString(),
              const Color(0xFF34A853),
              Icons.add_circle_outline_rounded,
            ),
          ),
      ],
    );
  }

  Widget _buildValueBox(
      String label, String value, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 13, color: color),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: const TextStyle(
              fontSize: 11,
              fontFamily: 'monospace',
              color: Color(0xFF444466),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.06),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: color)),
                const SizedBox(height: 3),
                Text(value,
                    style: const TextStyle(
                        fontSize: 12, color: Color(0xFF444466))),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetaRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, size: 14, color: Colors.grey.shade400),
        const SizedBox(width: 8),
        Text(
          label,
          style: TextStyle(
              fontSize: 11,
              color: Colors.grey.shade500,
              fontWeight: FontWeight.w500),
        ),
        const Spacer(),
        Flexible(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Color(0xFF1A1A2E),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
  }

  // ── Empty ───────────────────────────────────────────────────────────────────

  Widget _buildEmpty() {
    final f = _filters[_selectedFilter];
    return EmptyState(
      icon: f.icon,
      title: 'No ${f.label} logs yet',
      subtitle: 'Admin actions will appear here once performed',
    );
  }

  // ── Shimmer ─────────────────────────────────────────────────────────────────

  Widget _buildShimmer() {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: 6,
      itemBuilder: (_, __) => Shimmer.fromColors(
        baseColor: Colors.grey.shade200,
        highlightColor: Colors.grey.shade100,
        child: Container(
          height: 90,
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Type Badge widget
// ─────────────────────────────────────────────────────────────────────────────

class _TypeBadge extends StatelessWidget {
  final String label;
  final Color color;
  const _TypeBadge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w700,
          color: color,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

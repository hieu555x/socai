import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/blocs/transaction/transaction_bloc.dart';
import '../../core/models/transaction_model.dart';
import '../../core/services/budget_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dashboard_widgets.dart';
import '../../core/widgets/month_picker_dialog.dart';
import '../../core/widgets/skeleton_loader.dart';

/// Fallback monthly budget limit (VND) when none is saved on Supabase.
const double kDefaultMonthlyBudget = 12000000;

/// Home screen — "Tổng quan số dư & chi tiêu" (design.html).
///
/// Layout per design: compact greeting header with "Ghi chi tiêu" action,
/// hero balance card with daily-allowance pill, two-column income/expense
/// summary, monthly budget progress, filter chips + recent transactions
/// list, floating pill bottom nav.
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _DashboardView();
  }
}

class _DashboardView extends StatefulWidget {
  const _DashboardView();

  @override
  State<_DashboardView> createState() => _DashboardViewState();
}

class _DashboardViewState extends State<_DashboardView> {
  /// Only track states relevant to the dashboard UI, so any other state
  /// emitted by the shared bloc can never blank the dashboard.
  TransactionState? _lastRelevantState;

  Future<void> _signOut() async {
    await Supabase.instance.client.auth.signOut();
    if (mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: BlocBuilder<TransactionBloc, TransactionState>(
        builder: (context, state) {
          // Only cache states that CARRY data or an error. A bare
          // TransactionLoading (e.g. right after a delete) must never
          // replace the previous list — otherwise returning to the
          // dashboard shows a blank/spinner screen with 'nothing there'.
          if (state is TransactionLoaded || state is TransactionFailure) {
            _lastRelevantState = state;
          }
          final effectiveState = _lastRelevantState ?? state;

          if (effectiveState is TransactionLoading) {
            // Only reached before the very first successful load — show the
            // layout-shaped skeleton instead of a bare spinner
            // (loading.md: placeholder graphics while content loads).
            return const DashboardSkeleton();
          }

          final transactions = effectiveState is TransactionLoaded
              ? effectiveState.transactions
              : <TransactionModel>[];
          final selectedMonth = effectiveState is TransactionLoaded
              ? effectiveState.selectedMonth
              : null;
          final showAllTime = effectiveState is TransactionLoaded
              ? effectiveState.showAllTime
              : false;
          final error = effectiveState is TransactionFailure
              ? effectiveState.error
              : null;

          return SafeArea(
            child: _DashboardContent(
              transactions: transactions,
              selectedMonth: selectedMonth,
              showAllTime: showAllTime,
              error: error,
              onRetry: () =>
                  context.read<TransactionBloc>().add(const LoadTransactions()),
              onMonthPicked: (result) => dispatchMonthFilter(context, result),
              onSignOut: _signOut,
            ),
          );
        },
      ),
    );
  }
}

class _DashboardContent extends StatefulWidget {
  final List<TransactionModel> transactions;
  final DateTime? selectedMonth;

  /// True when the "Tất cả giao dịch" filter is active — overview and the
  /// recent list show every transaction.
  final bool showAllTime;
  final String? error;
  final VoidCallback onRetry;
  final ValueChanged<MonthPickerResult> onMonthPicked;
  final VoidCallback onSignOut;

  const _DashboardContent({
    required this.transactions,
    required this.selectedMonth,
    required this.showAllTime,
    required this.error,
    required this.onRetry,
    required this.onMonthPicked,
    required this.onSignOut,
  });

  @override
  State<_DashboardContent> createState() => _DashboardContentState();
}

class _DashboardContentState extends State<_DashboardContent> {
  final BudgetService _budgetService = BudgetService();

  /// Total monthly limit loaded from Supabase; null until loaded.
  double? _totalLimit;

  /// Multi-select transaction filter (design chips: Tất cả / Chi tiêu /
  /// Thu nhập).
  final Set<String> _filters = {'all'};

  @override
  void initState() {
    super.initState();
    _loadTotalLimit();
  }

  Future<void> _loadTotalLimit() async {
    final budgets = await _budgetService.loadBudgets();
    if (!mounted) return;
    setState(() {
      _totalLimit =
          budgets.where((b) => b.isTotal).map((b) => b.amount).firstOrNull ??
          kDefaultMonthlyBudget;
    });
  }

  void _toggleFilter(String value) {
    setState(() {
      if (value == 'all') {
        _filters
          ..clear()
          ..add('all');
        return;
      }
      _filters.remove('all');
      if (_filters.contains(value)) {
        _filters.remove(value);
      } else {
        _filters.add(value);
      }
      if (_filters.isEmpty) _filters.add('all');
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final selectedMonth = widget.selectedMonth ?? DateTime(now.year, now.month);
    final monthLabel = widget.showAllTime
        ? 'Tất cả giao dịch'
        : 'Tháng ${selectedMonth.month}, ${selectedMonth.year}';
    final monthTransactions = widget.showAllTime
        ? widget.transactions
        : widget.transactions.inMonth(selectedMonth);
    // Budgets are monthly limits, so the budget card always stays scoped to
    // the selected (or current) month even in all-time mode.
    final budgetTransactions = widget.transactions.inMonth(selectedMonth);
    // Supabase may be uninitialized in widget tests — read the user lazily
    // and fall back to a generic greeting. Prefer full_name from the auth
    // metadata written at signup; fall back to the email prefix.
    var userName = 'bạn';
    try {
      final user = Supabase.instance.client.auth.currentUser;
      final metaName = user?.userMetadata?['full_name'] as String?;
      userName = (metaName != null && metaName.isNotEmpty)
          ? metaName
          : user?.email?.split('@').first ?? 'bạn';
    } catch (_) {
      // Supabase not initialized (widget tests) — keep default greeting.
    }

    return RefreshIndicator(
      color: theme.colorScheme.primary,
      onRefresh: () async {
        widget.onRetry();
        await Future<void>.delayed(const Duration(milliseconds: 300));
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 112),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          _buildHeader(context, userName, monthLabel),
          const SizedBox(height: 16),
          if (widget.error != null)
            _buildErrorBanner(context)
          else if (monthTransactions.isEmpty)
            _buildEmptyState(context)
          else ...[
            _buildFinanceOverview(context, selectedMonth, monthTransactions),
            const SizedBox(height: 16),
            _buildBudgetSection(context, selectedMonth, budgetTransactions),
            const SizedBox(height: 16),
            FilterChipRow(selected: _filters, onToggle: _toggleFilter),
            const SizedBox(height: 12),
            _buildRecentTransactions(context, monthTransactions),
          ],
        ],
      ),
    );
  }

  // ------------------------------------------------------------------
  // Header — greeting + month picker + theme/logout + "Ghi chi tiêu"
  // ------------------------------------------------------------------
  Widget _buildHeader(
    BuildContext context,
    String userName,
    String monthLabel,
  ) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Chào $userName', style: theme.textTheme.bodySmall),
              const SizedBox(height: 2),
              MonthPickerLabel(
                label: monthLabel,
                initialAllTime: widget.showAllTime,
                onPicked: widget.onMonthPicked,
              ),
            ],
          ),
        ),
        FilledButton.icon(
          onPressed: () =>
              context.push('/add-transaction', extra: {'type': 'expense'}),
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Ghi chi tiêu'),
        ),
        // The three-dot menu is gone — theme switching and sign-out now
        // live on the Settings tab.
      ],
    );
  }

  Widget _buildAddExpenseButton(BuildContext context) {
    return FilledButton.icon(
      onPressed: () =>
          context.push('/add-transaction', extra: {'type': 'expense'}),
      icon: const Icon(Icons.add, size: 18),
      label: const Text('Ghi chi tiêu'),
    );
  }

  // ------------------------------------------------------------------
  // Overview — balance, income/expense split, quick add actions
  // ------------------------------------------------------------------
  Widget _buildFinanceOverview(
    BuildContext context,
    DateTime selectedMonth,
    List<TransactionModel> monthTransactions,
  ) {
    final startOfMonth = DateTime(selectedMonth.year, selectedMonth.month, 1);
    final endOfMonth = DateTime(selectedMonth.year, selectedMonth.month + 1, 1);

    double monthlyTotal(String type) => monthTransactions
        .where((t) => t.type == type)
        .fold(0.0, (sum, t) => sum + t.amount);

    final income = monthlyTotal('income');
    final expense = monthlyTotal('expense');
    final balance = income - expense;

    final now = DateTime.now();
    // The daily allowance only makes sense for the current month — never in
    // all-time mode or for past/future months.
    final isCurrentMonth =
        !widget.showAllTime &&
        selectedMonth.year == now.year &&
        selectedMonth.month == now.month;
    final daysInMonth = endOfMonth.difference(startOfMonth).inDays;
    final daysLeft = isCurrentMonth
        ? endOfMonth.difference(now).inDays.clamp(1, daysInMonth)
        : 0;
    final dailyAllowance = isCurrentMonth && balance > 0
        ? balance / daysLeft
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BalanceCard(
          userName: 'bạn',
          balance: balance,
          dailyAllowance: dailyAllowance,
        ),
        const SizedBox(height: 12),
        IncomeExpenseSummary(income: income, expense: expense),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () =>
                    context.push('/add-transaction', extra: {'type': 'income'}),
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Thêm thu nhập'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(child: _buildAddExpenseButton(context)),
          ],
        ),
      ],
    );
  }

  // ------------------------------------------------------------------
  // Budget — monthly progress card
  // ------------------------------------------------------------------
  Widget _buildBudgetSection(
    BuildContext context,
    DateTime selectedMonth,
    List<TransactionModel> monthTransactions,
  ) {
    final spent = monthTransactions
        .where((t) => t.type == 'expense')
        .fold(0.0, (sum, t) => sum + t.amount);

    return BudgetCard(
      spent: spent,
      // Real limit saved on Supabase; falls back to the default while
      // loading or when the user hasn't set one.
      limit: _totalLimit ?? kDefaultMonthlyBudget,
      // go (not push): switches to the Budget TAB — same as tapping the
      // pill nav item, highlighting the Budget tab instead of stacking a
      // screen on the dashboard branch.
      onTap: () => context.go('/budget'),
    );
  }

  // ------------------------------------------------------------------
  // Recent transactions — filter chips + two-line list
  // ------------------------------------------------------------------
  List<TransactionModel> _filteredTransactions(
    List<TransactionModel> monthTransactions,
  ) {
    final showAll = _filters.contains('all') || _filters.length == 2;
    if (showAll) return monthTransactions;
    return monthTransactions.where((t) => _filters.contains(t.type)).toList();
  }

  Widget _buildRecentTransactions(
    BuildContext context,
    List<TransactionModel> monthTransactions,
  ) {
    final theme = Theme.of(context);
    final tokens = DesignTokens.of(context);
    final recent = _filteredTransactions(monthTransactions).take(6).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: 'Giao dịch gần đây',
          actionLabel: 'Xem tất cả',
          // go() switches to the real transactions tab (pill nav follows,
          // tab state preserved). The shell's HomeTabBackScope turns the
          // system back button into "return to Tổng quan" instead of
          // leaving the app.
          onAction: () => context.go('/transactions'),
        ),
        const SizedBox(height: 12),
        if (recent.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              'Không có giao dịch phù hợp bộ lọc',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium!.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          )
        else
          Material(
            color: tokens.surfaceLowest,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: theme.colorScheme.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < recent.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: theme.colorScheme.outlineVariant,
                    ),
                  TransactionTile(
                    transaction: recent[i],
                    onTap: () =>
                        context.push('/transaction-detail', extra: recent[i]),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  // ------------------------------------------------------------------
  // Empty / error states
  // ------------------------------------------------------------------
  Widget _buildEmptyState(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Column(
        children: [
          Icon(
            Icons.account_balance_wallet_outlined,
            size: 72,
            color: theme.colorScheme.primary.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 16),
          Text('Chưa có giao dịch nào', style: theme.textTheme.headlineMedium),
          const SizedBox(height: 8),
          Text(
            'Ghi giao dịch đầu tiên để bắt đầu theo dõi chi tiêu',
            style: theme.textTheme.bodyMedium,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: () =>
                context.push('/add-transaction', extra: {'type': 'expense'}),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Ghi chi tiêu'),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBanner(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          Icon(Icons.error_outline, size: 56, color: theme.colorScheme.error),
          const SizedBox(height: 12),
          Text(
            'Không thể tải giao dịch',
            style: theme.textTheme.headlineMedium,
          ),
          const SizedBox(height: 8),
          Text(
            widget.error!,
            style: theme.textTheme.bodySmall,
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: widget.onRetry,
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Thử lại'),
          ),
        ],
      ),
    );
  }
}

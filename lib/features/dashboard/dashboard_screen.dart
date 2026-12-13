import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/blocs/transaction/transaction_bloc.dart';
import '../../core/config/app_config.dart';
import '../../core/models/transaction_model.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dashboard_widgets.dart';
import '../../core/widgets/shell_header.dart';
import '../../core/widgets/skeleton_loader.dart';

/// Home screen — "Tổng quan số dư & chi tiêu" (design.html).
///
/// Layout per design: compact greeting header with "Ghi chi tiêu" action,
/// hero balance card, two-column income/expense summary, total budget
/// progress (the budget equals the recorded income), filter chips + recent
/// transactions list, floating pill bottom nav.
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
          final error = effectiveState is TransactionFailure
              ? effectiveState.error
              : null;

          return SafeArea(
            child: _DashboardContent(
              transactions: transactions,
              error: error,
              onRetry: () =>
                  context.read<TransactionBloc>().add(const LoadTransactions()),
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
  final String? error;
  final VoidCallback onRetry;
  final VoidCallback onSignOut;

  const _DashboardContent({
    required this.transactions,
    required this.error,
    required this.onRetry,
    required this.onSignOut,
  });

  @override
  State<_DashboardContent> createState() => _DashboardContentState();
}

class _DashboardContentState extends State<_DashboardContent> {
  /// Single-select transaction filter (design chips: Tất cả / Chi tiêu /
  /// Thu nhập) — the user picks exactly one, same as the history screen.
  String _filter = 'all';

  void _selectFilter(String value) {
    setState(() => _filter = value);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final transactions = widget.transactions;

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
          _buildHeader(context),
          const SizedBox(height: 16),
          if (widget.error != null)
            _buildErrorBanner(context)
          else if (transactions.isEmpty)
            _buildEmptyState(context)
          else ...[
            _buildFinanceOverview(context, transactions),
            const SizedBox(height: 16),
            _buildBudgetSection(context, transactions),
            const SizedBox(height: 16),
            FilterChipRow(selected: {_filter}, onToggle: _selectFilter),
            const SizedBox(height: 12),
            _buildRecentTransactions(context, transactions),
          ],
        ],
      ),
    );
  }

  // ------------------------------------------------------------------
  // Header — greeting + static title + "Ghi chi tiêu"
  // ------------------------------------------------------------------
  Widget _buildHeader(BuildContext context) {
    return ShellHeader(
      title: AppConfig.appName,
      trailing: FilledButton.icon(
        onPressed: () =>
            context.push('/add-transaction', extra: {'type': 'expense'}),
        icon: const Icon(Icons.add, size: 18),
        label: const Text('Ghi chi tiêu'),
      ),
      // The three-dot menu is gone — theme switching and sign-out now
      // live on the Settings tab.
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
    List<TransactionModel> transactions,
  ) {
    double totalOf(String type) => transactions
        .where((t) => t.type == type)
        .fold(0.0, (sum, t) => sum + t.amount);

    final income = totalOf('income');
    final expense = totalOf('expense');
    final balance = income - expense;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        BalanceCard(userName: 'bạn', balance: balance),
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
  // Budget — progress card; the total budget equals the recorded income
  // ------------------------------------------------------------------
  Widget _buildBudgetSection(
    BuildContext context,
    List<TransactionModel> transactions,
  ) {
    final spent = transactions
        .where((t) => t.type == 'expense')
        .fold(0.0, (sum, t) => sum + t.amount);
    final budget = transactions
        .where((t) => t.type == 'income')
        .fold(0.0, (sum, t) => sum + t.amount);

    return BudgetCard(
      spent: spent,
      limit: budget,
      // go (not push): switches to the Sổ nợ TAB — same as tapping the
      // pill nav item, highlighting the tab instead of stacking a screen
      // on the dashboard branch.
      onTap: () => context.go('/debts'),
    );
  }

  // ------------------------------------------------------------------
  // Recent transactions — filter chips + two-line list
  // ------------------------------------------------------------------
  List<TransactionModel> _filteredTransactions(
    List<TransactionModel> transactions,
  ) {
    if (_filter == 'all') return transactions;
    return transactions.where((t) => t.type == _filter).toList();
  }

  Widget _buildRecentTransactions(
    BuildContext context,
    List<TransactionModel> transactions,
  ) {
    final theme = Theme.of(context);
    final tokens = DesignTokens.of(context);
    final recent = _filteredTransactions(transactions).take(6).toList();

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

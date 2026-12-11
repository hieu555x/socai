import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/blocs/transaction/transaction_bloc.dart';
import '../../core/models/transaction_model.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dashboard_widgets.dart';
import '../../core/widgets/month_picker_dialog.dart';
import '../../core/widgets/skeleton_loader.dart';

/// Transaction history screen — "Lịch sử giao dịch" (design code.html).
///
/// Layout per design: shared shell header (greeting + month + primary
/// "Ghi chi tiêu" action), search field, single-select type filter chips,
/// day-grouped two-line list with per-day net totals, floating pill nav
/// with the Transactions tab active.
class TransactionListScreen extends StatelessWidget {
  const TransactionListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _TransactionListView();
  }
}

class _TransactionListView extends StatefulWidget {
  const _TransactionListView();

  @override
  State<_TransactionListView> createState() => _TransactionListViewState();
}

class _TransactionListViewState extends State<_TransactionListView> {
  /// Last state carrying data/error, so a bare [TransactionLoading] (e.g.
  /// right after a delete) never blanks the list.
  TransactionState? _lastRelevantState;

  /// Search-as-you-type query (search-fields.md: start search immediately).
  String _query = '';

  /// Single-select type filter: 'all' | 'expense' | 'income' (design chips).
  String _filter = 'all';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            BlocBuilder<TransactionBloc, TransactionState>(
              buildWhen: (previous, current) {
                if (current is TransactionOperationSuccess) return false;
                return true;
              },
              builder: (context, state) {
                // Cache only data/error states — a bare TransactionLoading
                // (e.g. right after a delete) keeps the previous list
                // visible instead of replacing it with a spinner.
                if (state is TransactionLoaded || state is TransactionFailure) {
                  _lastRelevantState = state;
                }
                final effective = _lastRelevantState ?? state;

                if (effective is TransactionLoading) {
                  return const TransactionListSkeleton();
                }

                final transactions = effective is TransactionLoaded
                    ? effective.transactions
                    : <TransactionModel>[];
                final selectedMonth = effective is TransactionLoaded
                    ? effective.selectedMonth
                    : null;
                final showAllTime = effective is TransactionLoaded
                    ? effective.showAllTime
                    : false;
                final error = effective is TransactionFailure
                    ? effective.error
                    : null;

                if (error != null) {
                  return _ErrorView(
                    error: error,
                    onRetry: () => context.read<TransactionBloc>().add(
                      const LoadTransactions(),
                    ),
                  );
                }

                return _HistoryContent(
                  transactions: transactions,
                  selectedMonth: selectedMonth,
                  showAllTime: showAllTime,
                  query: _query,
                  filter: _filter,
                  onQueryChanged: (q) => setState(() => _query = q),
                  onFilterChanged: (f) => setState(() => _filter = f),
                  onMonthPicked: (result) =>
                      dispatchMonthFilter(context, result),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------------
// History content — search + chips + day-grouped list
// ----------------------------------------------------------------------
class _HistoryContent extends StatelessWidget {
  final List<TransactionModel> transactions;
  final DateTime? selectedMonth;

  /// True when the "Tất cả giao dịch" filter is active — the list shows
  /// every transaction, grouped by day across months.
  final bool showAllTime;
  final String query;
  final String filter;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<String> onFilterChanged;
  final ValueChanged<MonthPickerResult> onMonthPicked;

  const _HistoryContent({
    required this.transactions,
    required this.selectedMonth,
    required this.showAllTime,
    required this.query,
    required this.filter,
    required this.onQueryChanged,
    required this.onFilterChanged,
    required this.onMonthPicked,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final month = selectedMonth ?? DateTime(now.year, now.month);
    final monthLabel = showAllTime
        ? 'Tất cả giao dịch'
        : 'Tháng ${month.month}, ${month.year}';

    final scopedTransactions = showAllTime
        ? transactions
        : transactions.inMonth(month);
    final filtered = _applyFilters(scopedTransactions);
    final groups = _groupByDay(filtered, now);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 112),
      children: [
        _ShellHeader(
          monthLabel: monthLabel,
          initialAllTime: showAllTime,
          onMonthPicked: onMonthPicked,
        ),
        const SizedBox(height: 16),
        _SearchField(query: query, onChanged: onQueryChanged),
        const SizedBox(height: 12),
        FilterChipRow(
          selected: {filter},
          onToggle: (value) => onFilterChanged(value),
        ),
        const SizedBox(height: 16),
        if (groups.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 48),
            child: Column(
              children: [
                Icon(
                  Icons.search_off,
                  size: 56,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(height: 12),
                Text(
                  query.isEmpty ? 'Chưa có giao dịch nào' : 'Không tìm thấy',
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: 4),
                Text(
                  query.isEmpty
                      ? 'Ghi giao dịch đầu tiên để bắt đầu'
                      : 'Thử từ khóa khác hoặc bỏ bộ lọc',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          )
        else
          for (final group in groups) ...[
            _DayGroupCard(group: group),
            const SizedBox(height: 16),
          ],
      ],
    );
  }

  List<TransactionModel> _applyFilters(List<TransactionModel> source) {
    final q = query.trim().toLowerCase();
    return source.where((t) {
      final matchType = filter == 'all' || t.type == filter;
      if (!matchType) return false;
      if (q.isEmpty) return true;
      // Search across description, category name and formatted amount
      // (design JS: match row text).
      final haystack = StringBuffer()
        ..write((t.description ?? '').toLowerCase())
        ..write(' ')
        ..write((t.category?.name ?? '').toLowerCase())
        ..write(' ')
        ..write(formatCurrency(t.amount));
      return haystack.toString().contains(q);
    }).toList();
  }

  /// Groups transactions by calendar day (newest first — the bloc already
  /// sorts by transaction_date desc) and returns one group per day with the
  /// day's net total.
  List<_DayGroup> _groupByDay(List<TransactionModel> source, DateTime now) {
    final groups = <DateTime, _DayGroup>{};
    for (final t in source) {
      final d = t.transactionDate;
      final day = DateTime(d.year, d.month, d.day);
      groups.putIfAbsent(day, () => _DayGroup(date: day)).items.add(t);
    }
    final sortedKeys = groups.keys.toList()..sort((a, b) => b.compareTo(a));
    return [for (final k in sortedKeys) groups[k]!];
  }
}

class _DayGroup {
  final DateTime date;
  final List<TransactionModel> items = [];

  _DayGroup({required this.date});
}

// ----------------------------------------------------------------------
// Shared shell header — greeting + month + "Ghi chi tiêu"
// ----------------------------------------------------------------------
class _ShellHeader extends StatelessWidget {
  final String monthLabel;
  final bool initialAllTime;
  final ValueChanged<MonthPickerResult> onMonthPicked;

  const _ShellHeader({
    required this.monthLabel,
    required this.initialAllTime,
    required this.onMonthPicked,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
                initialAllTime: initialAllTime,
                onPicked: onMonthPicked,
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
      ],
    );
  }
}

// ----------------------------------------------------------------------
// Search field — outlined pill with leading search icon, live filtering
// ----------------------------------------------------------------------
class _SearchField extends StatelessWidget {
  final String query;
  final ValueChanged<String> onChanged;

  const _SearchField({required this.query, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = DesignTokens.of(context);

    return Semantics(
      label: 'Tìm kiếm giao dịch',
      child: TextField(
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'Tìm theo tên hoặc danh mục...',
          prefixIcon: Icon(
            Icons.search,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          suffixIcon: query.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close, size: 18),
                  tooltip: 'Xóa tìm kiếm',
                  onPressed: () => onChanged(''),
                ),
          isDense: true,
          fillColor: tokens.surfaceLowest,
        ),
        style: theme.textTheme.bodyMedium,
      ),
    );
  }
}

// ----------------------------------------------------------------------
// Day group — "Hôm nay • 10/12" header + net total + two-line list card
// ----------------------------------------------------------------------
class _DayGroupCard extends StatelessWidget {
  final _DayGroup group;

  const _DayGroupCard({required this.group});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = DesignTokens.of(context);

    var net = 0.0;
    for (final t in group.items) {
      net += t.type == 'income' ? t.amount : -t.amount;
    }
    final netLabel = '${net >= 0 ? '+' : '-'}${formatCurrency(net.abs())}';

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final dayLabel = group.date == today
        ? 'Hôm nay'
        : group.date == yesterday
        ? 'Hôm qua'
        : DateFormat('dd/MM/yyyy').format(group.date);
    final headerLabel = '$dayLabel • ${DateFormat('dd/MM').format(group.date)}';

    return Semantics(
      container: true,
      label: '$dayLabel, tổng ròng $netLabel',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                headerLabel,
                style: theme.textTheme.labelMedium!.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              Text(
                netLabel,
                style: monoStyle(
                  context,
                  14,
                ).copyWith(color: net >= 0 ? tokens.income : tokens.expense),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Material(
            color: tokens.surfaceLowest,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: colorScheme.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < group.items.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: colorScheme.outlineVariant,
                    ),
                  Builder(
                    builder: (context) {
                      final t = group.items[i];
                      final cat = t.category;
                      return TransactionTile(
                        transaction: t,
                        onTap: () =>
                            context.push('/transaction-detail', extra: t),
                        subtitle:
                            '${cat?.name ?? (t.type == 'income' ? 'Thu nhập' : 'Chi tiêu')} • '
                            '${_timeOf(t.transactionDate)}',
                        icon:
                            cat?.iconData ??
                            (t.type == 'income'
                                ? Icons.payments
                                : Icons.local_cafe),
                        // Brand color follows the accent (Màu sắc chủ đạo);
                        // only the amount text keeps the fixed money red.
                        iconColor: t.type == 'income'
                            ? colorScheme.primary
                            : colorScheme.primary,
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _timeOf(DateTime date) => DateFormat('HH:mm').format(date);
}

// ----------------------------------------------------------------------
// Error view
// ----------------------------------------------------------------------
class _ErrorView extends StatelessWidget {
  final String error;
  final VoidCallback onRetry;

  const _ErrorView({required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.error_outline, size: 56, color: theme.colorScheme.error),
            const SizedBox(height: 12),
            Text(
              'Không thể tải giao dịch',
              style: theme.textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            Text(
              error,
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Thử lại'),
            ),
          ],
        ),
      ),
    );
  }
}

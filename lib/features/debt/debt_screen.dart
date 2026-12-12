import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/blocs/transaction/transaction_bloc.dart';
import '../../core/models/category_model.dart';
import '../../core/models/transaction_model.dart';
import '../../core/services/debt_service.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/dashboard_widgets.dart';
import '../../core/widgets/skeleton_loader.dart';

/// Sổ nợ screen (design sono.html) — pushed from the Ngân sách screen.
///
/// Debts are recorded through ordinary transactions carrying one of the
/// three debt categories (Cho mượn / Được trả / Được mượn). Those
/// categories are hidden from the regular transaction form's picker; this
/// screen is the only place that reads and writes them (via
/// [DebtCategoryService], which seeds them on first open).
class DebtScreen extends StatelessWidget {
  const DebtScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const _DebtView();
  }
}

enum _DebtFilter { all, lend, borrow, settled }

class _DebtView extends StatefulWidget {
  const _DebtView();

  @override
  State<_DebtView> createState() => _DebtViewState();
}

class _DebtViewState extends State<_DebtView> {
  TransactionState? _lastRelevantState;

  /// Last loaded list — failures that happen while data is on screen (a
  /// failed settle, for example) keep the list visible and only raise a
  /// snackbar instead of replacing it with the error view.
  List<TransactionModel>? _lastTransactions;

  /// The seeded debt trio; null until [DebtCategoryService] answers.
  List<CategoryModel>? _debtCategories;

  _DebtFilter _filter = _DebtFilter.all;

  @override
  void initState() {
    super.initState();
    _ensureCategories();
  }

  Future<void> _ensureCategories() async {
    final categories = await DebtCategoryService().ensureDebtCategories();
    if (!mounted) return;
    setState(() => _debtCategories = categories);
  }

  String? _currentUserId() {
    try {
      return Supabase.instance.client.auth.currentUser?.id;
    } catch (_) {
      // Supabase not initialized (widget tests) — treated as signed out.
      return null;
    }
  }

  Future<void> _retry() async {
    context.read<TransactionBloc>().add(const LoadTransactions());
    await _ensureCategories();
  }

  void _settle(DebtEntry entry) {
    final userId = _currentUserId();
    if (userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bạn cần đăng nhập để tất toán')),
      );
      return;
    }
    final debtCategories = _debtCategories;
    if (debtCategories == null || debtCategories.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Chưa tải được danh mục nợ — vui lòng thử lại'),
        ),
      );
      return;
    }
    final kind = entry.isLend ? DebtKind.lend : DebtKind.borrow;
    final category = settlementCategoryFor(
      kind: kind,
      categories: debtCategories,
    );
    if (category == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Không tìm thấy danh mục tất toán — vui lòng thử lại'),
        ),
      );
      return;
    }

    // Settling a lend = they paid me back ('Được trả' income); settling a
    // borrow = I paid them back ('Cho mượn' expense).
    final now = DateTime.now();
    context.read<TransactionBloc>().add(
      AddTransaction(
        transaction: TransactionModel(
          userId: userId,
          amount: entry.amount,
          type: kind == DebtKind.lend ? 'income' : 'expense',
          categoryId: category.id,
          description: entry.person,
          transactionDate: now,
          createdAt: now,
          updatedAt: now,
        ),
      ),
    );
  }

  /// Opens the quick-edit dialog for one aggregated card and dispatches
  /// the resulting update. A single transaction behind the card can be
  /// fully edited (person, amount, date); a multi-transaction card only
  /// renames the person (applied to every debt transaction of that
  /// person, in one bulk update).
  Future<void> _editEntry(
    DebtEntry entry,
    List<TransactionModel> personTransactions,
  ) async {
    final result =
        await showDialog<({String person, double? amount, DateTime? date})>(
          context: context,
          builder: (_) =>
              _EditDebtDialog(entry: entry, transactions: personTransactions),
        );
    if (result == null || !mounted) return;

    final event = debtEditEventFor(entry, personTransactions, result);
    if (event == null) return;

    final userId = _currentUserId();
    if (userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bạn cần đăng nhập để chỉnh sửa')),
      );
      return;
    }
    context.read<TransactionBloc>().add(event);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: BlocConsumer<TransactionBloc, TransactionState>(
          listenWhen: (previous, current) =>
              current is TransactionOperationSuccess ||
              current is TransactionFailure,
          listener: (context, state) {
            if (state is TransactionOperationSuccess) {
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(state.message)));
            } else if (state is TransactionFailure) {
              // Keep the list on screen (see _lastTransactions) — the
              // snackbar carries the failure.
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(state.error),
                  backgroundColor: Theme.of(context).colorScheme.error,
                ),
              );
            }
          },
          buildWhen: (previous, current) =>
              current is! TransactionOperationSuccess,
          builder: (context, state) {
            if (state is TransactionLoaded || state is TransactionFailure) {
              _lastRelevantState = state;
            }
            final effective = _lastRelevantState ?? state;

            if (effective is TransactionLoading) {
              return const TransactionListSkeleton();
            }

            if (effective is TransactionFailure && _lastTransactions == null) {
              return _DebtError(error: effective.error, onRetry: _retry);
            }

            if (effective is TransactionLoaded) {
              _lastTransactions = effective.transactions;
            }
            final transactions =
                _lastTransactions ?? const <TransactionModel>[];

            return _DebtContent(
              transactions: transactions,
              categoriesReady: _debtCategories != null,
              filter: _filter,
              onFilterChanged: (value) => setState(() => _filter = value),
              onEditEntry: _editEntry,
              onSettle: _settle,
            );
          },
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------------
// Content — summary pair + net banner + filter chips + per-person cards
// ----------------------------------------------------------------------
/// Opens the editor for one aggregated card, carrying the raw debt
/// transactions behind it (person = transaction description).
typedef DebtEntryEditor = void Function(
  DebtEntry entry,
  List<TransactionModel> transactions,
);

/// Maps a saved edit dialog result to the bloc event to dispatch.
///
/// Single-transaction cards update that one transaction (person, amount,
/// date); aggregated cards only rename the person — every debt
/// transaction of that person goes into one bulk update. Returns null
/// when nothing changed.
TransactionEvent? debtEditEventFor(
  DebtEntry entry,
  List<TransactionModel> personTransactions,
  ({String person, double? amount, DateTime? date}) result,
) {
  if (personTransactions.length == 1) {
    final t = personTransactions.single;
    final unchanged =
        result.person == (t.description ?? '').trim() &&
        result.amount == t.amount &&
        result.date == t.transactionDate;
    if (unchanged) return null;

    return UpdateTransaction(
      transaction: TransactionModel(
        id: t.id,
        userId: t.userId,
        amount: result.amount ?? t.amount,
        type: t.type,
        categoryId: t.categoryId,
        description: result.person,
        transactionDate: result.date ?? t.transactionDate,
        receiptImageUrl: t.receiptImageUrl,
        createdAt: t.createdAt,
        updatedAt: t.updatedAt,
        category: t.category,
      ),
    );
  }

  // Aggregated card: only the person is editable — rename every debt
  // transaction of this person in one bulk update.
  if (result.person == entry.person) return null;
  return UpdateTransactions(
    transactions: [
      for (final t in personTransactions)
        TransactionModel(
          id: t.id,
          userId: t.userId,
          amount: t.amount,
          type: t.type,
          categoryId: t.categoryId,
          description: result.person,
          transactionDate: t.transactionDate,
          receiptImageUrl: t.receiptImageUrl,
          createdAt: t.createdAt,
          updatedAt: t.updatedAt,
          category: t.category,
        ),
    ],
  );
}

class _DebtContent extends StatelessWidget {
  final List<TransactionModel> transactions;
  final bool categoriesReady;
  final _DebtFilter filter;
  final ValueChanged<_DebtFilter> onFilterChanged;
  final DebtEntryEditor onEditEntry;
  final ValueChanged<DebtEntry> onSettle;

  const _DebtContent({
    required this.transactions,
    required this.categoriesReady,
    required this.filter,
    required this.onFilterChanged,
    required this.onEditEntry,
    required this.onSettle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final entries = computeDebts(transactions);

    final lendEntries = entries.where((e) => e.isLend).toList();
    final borrowEntries = entries.where((e) => e.isBorrow).toList();
    final lendTotal = lendEntries.fold(0.0, (sum, e) => sum + e.amount);
    final borrowTotal = borrowEntries.fold(0.0, (sum, e) => sum + e.amount);
    final net = lendTotal - borrowTotal;

    final visibleEntries = switch (filter) {
      _DebtFilter.all => entries,
      _DebtFilter.lend => lendEntries,
      _DebtFilter.borrow => borrowEntries,
      _DebtFilter.settled => entries.where((e) => e.settled).toList(),
    };

    final dateFormat = DateFormat('dd/MM');
    final transactionsByPerson = groupDebtTransactionsByPerson(transactions);

    return RefreshIndicator(
      color: theme.colorScheme.primary,
      onRefresh: () async {
        context.read<TransactionBloc>().add(const LoadTransactions());
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 112),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const _DebtHeader(),
          const SizedBox(height: 16),
          // Summary pair — Cho vay vs Đi vay (IntrinsicHeight keeps both
          // cards equally tall without forcing an infinite height)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _SummaryCard(
                    icon: Icons.call_received,
                    label: 'Cho vay',
                    amountLabel: '+${formatCurrency(lendTotal)}',
                    amountColor: theme.colorScheme.secondary,
                    detail: '${lendEntries.length} người chưa trả',
                    avatarBackground: theme.colorScheme.surfaceContainerLow,
                    iconColor: theme.colorScheme.secondary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _SummaryCard(
                    icon: Icons.call_made,
                    label: 'Đi vay',
                    amountLabel: '-${formatCurrency(borrowTotal)}',
                    amountColor: theme.colorScheme.primary,
                    detail: '${borrowEntries.length} khoản cần trả',
                    avatarBackground: DesignTokens.of(context).surfaceVariant,
                    iconColor: theme.colorScheme.primary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Net balance banner
          _NetBalanceBanner(net: net),
          const SizedBox(height: 24),
          // Section header + add action
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Chi tiết công nợ', style: theme.textTheme.titleMedium),
              _AddDebtButton(enabled: categoriesReady),
            ],
          ),
          const SizedBox(height: 12),
          // Filter chips
          _DebtFilterRow(
            current: filter,
            onChanged: onFilterChanged,
            lendCount: lendEntries.length,
            borrowCount: borrowEntries.length,
            settledCount: entries.where((e) => e.settled).length,
          ),
          const SizedBox(height: 12),
          if (entries.isEmpty)
            const _EmptyDebtState()
          else if (visibleEntries.isEmpty)
            DesignCard(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  'Không có khoản nợ phù hợp bộ lọc',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
              ),
            )
          else
            for (final entry in visibleEntries) ...[
              _DebtCard(
                entry: entry,
                dateFormat: dateFormat,
                onEdit: () => onEditEntry(
                  entry,
                  transactionsByPerson[entry.person] ?? const [],
                ),
                onSettle: () => onSettle(entry),
              ),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------------
// Header — circular back + centered title (same pattern as the other
// pushed screens; the design's tab shell header doesn't apply here)
// ----------------------------------------------------------------------
class _DebtHeader extends StatelessWidget {
  const _DebtHeader();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final tokens = DesignTokens.of(context);
    return Row(
      children: [
        Tooltip(
          message: 'Quay lại',
          child: InkWell(
            onTap: () => context.pop(),
            customBorder: const CircleBorder(),
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: tokens.surfaceLowest,
                shape: BoxShape.circle,
                border: Border.all(color: colorScheme.outlineVariant),
              ),
              child: Icon(
                Icons.arrow_back,
                size: 20,
                color: colorScheme.onSurface,
              ),
            ),
          ),
        ),
        Expanded(
          child: Text(
            'Sổ nợ',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        const SizedBox(width: 40),
      ],
    );
  }
}

// ----------------------------------------------------------------------
// Summary card + net banner
// ----------------------------------------------------------------------
class _SummaryCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String amountLabel;
  final Color amountColor;
  final String detail;
  final Color avatarBackground;
  final Color iconColor;

  const _SummaryCard({
    required this.icon,
    required this.label,
    required this.amountLabel,
    required this.amountColor,
    required this.detail,
    required this.avatarBackground,
    required this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DesignCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: avatarBackground,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 16, color: iconColor),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: theme.textTheme.labelMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Semantics(
            label: '$label: $amountLabel, $detail',
            child: Text(
              amountLabel,
              style: theme.textTheme.titleLarge!.copyWith(
                color: amountColor,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(detail, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _NetBalanceBanner extends StatelessWidget {
  final double net;

  const _NetBalanceBanner({required this.net});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Positive: people owe me more than I owe (teal). Negative: I owe more.
    final color = net >= 0
        ? theme.colorScheme.secondary
        : theme.colorScheme.primary;
    final sign = net > 0 ? '+' : (net < 0 ? '-' : '');
    final amountLabel = '$sign${formatCurrency(net.abs())}';

    return DesignCard(
      child: Row(
        children: [
          Icon(Icons.balance, size: 20, color: theme.colorScheme.secondary),
          const SizedBox(width: 8),
          Expanded(
            child: Text('Chênh lệch ròng', style: theme.textTheme.bodyMedium),
          ),
          Semantics(
            label: 'Chênh lệch ròng: $amountLabel',
            child: Text(
              amountLabel,
              style: monoStyle(context, 16).copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------------
// Add button + filter chips
// ----------------------------------------------------------------------
class _AddDebtButton extends StatelessWidget {
  final bool enabled;

  const _AddDebtButton({required this.enabled});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = DesignTokens.of(context);
    return Semantics(
      button: true,
      label: 'Thêm khoản nợ',
      child: InkWell(
        onTap: enabled ? () => context.push('/add-debt') : null,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: tokens.surfaceVariant,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.person_add,
                size: 16,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 4),
              Text(
                'Thêm khoản nợ',
                style: theme.textTheme.labelMedium!.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DebtFilterRow extends StatelessWidget {
  final _DebtFilter current;
  final ValueChanged<_DebtFilter> onChanged;
  final int lendCount;
  final int borrowCount;
  final int settledCount;

  const _DebtFilterRow({
    required this.current,
    required this.onChanged,
    required this.lendCount,
    required this.borrowCount,
    required this.settledCount,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = DesignTokens.of(context);

    Widget chip(_DebtFilter value, String label) {
      final selected = current == value;
      return Semantics(
        button: true,
        selected: selected,
        label: 'Lọc $label',
        child: InkWell(
          onTap: () => onChanged(value),
          borderRadius: BorderRadius.circular(999),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: selected ? tokens.surfaceVariant : tokens.surfaceLowest,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: theme.colorScheme.outlineVariant),
            ),
            child: Text(
              label,
              style: theme.textTheme.labelMedium!.copyWith(
                color: selected
                    ? theme.colorScheme.onSurface
                    : theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          chip(_DebtFilter.all, 'Tất cả'),
          const SizedBox(width: 8),
          chip(_DebtFilter.lend, 'Cho vay ($lendCount)'),
          const SizedBox(width: 8),
          chip(_DebtFilter.borrow, 'Đi vay ($borrowCount)'),
          const SizedBox(width: 8),
          chip(_DebtFilter.settled, 'Đã tất toán ($settledCount)'),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------------
// Debt card — avatar + person + amount + type badge + settle action
// ----------------------------------------------------------------------
class _DebtCard extends StatelessWidget {
  final DebtEntry entry;
  final DateFormat dateFormat;
  final VoidCallback onEdit;
  final VoidCallback onSettle;

  const _DebtCard({
    required this.entry,
    required this.dateFormat,
    required this.onEdit,
    required this.onSettle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = DesignTokens.of(context);
    final isLend = entry.isLend;
    final settled = entry.settled;

    final accent = isLend
        ? theme.colorScheme.secondary
        : theme.colorScheme.primary;
    final avatarBackground = settled
        ? tokens.surfaceContainer
        : (isLend ? tokens.surfaceLow : tokens.surfaceVariant);
    final amountLabel = settled
        ? formatCurrency(entry.amount)
        : '${isLend ? '+' : '-'}${formatCurrency(entry.amount)}';
    final badgeLabel = settled
        ? 'Đã tất toán • ${dateFormat.format(entry.lastDate)}'
        : (isLend ? 'Cho vay' : 'Đi vay');

    // The whole card is the edit affordance; the settle button inside
    // wins its own taps (nested gesture arena).
    return Semantics(
      button: true,
      label: 'Chỉnh sửa khoản nợ ${entry.person}',
      child: DesignCard(
        padding: EdgeInsets.zero,
        child: InkWell(
          onTap: onEdit,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: avatarBackground,
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        entry.person.isEmpty
                            ? '?'
                            : entry.person[0].toUpperCase(),
                        style: theme.textTheme.titleMedium!.copyWith(
                          color: settled
                              ? theme.colorScheme.onSurfaceVariant
                              : accent,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.person,
                            style: theme.textTheme.labelLarge!.copyWith(
                              color: settled
                                  ? theme.colorScheme.onSurfaceVariant
                                  : theme.colorScheme.onSurface,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            '${entry.transactionCount} giao dịch • '
                            '${dateFormat.format(entry.lastDate)}',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    Semantics(
                      label:
                          '${settled ? "Đã tất toán" : (isLend ? "Cho vay" : "Đi vay")} '
                          '${entry.person}: $amountLabel',
                      child: Text(
                        amountLabel,
                        style: monoStyle(context, 16).copyWith(
                          color: settled
                              ? theme.colorScheme.onSurfaceVariant
                              : accent,
                          decoration: settled
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Divider(height: 1, color: theme.colorScheme.outlineVariant),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: settled
                            ? tokens.surfaceLowest
                            : tokens.surfaceVariant,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        badgeLabel,
                        style: theme.textTheme.labelMedium!.copyWith(
                          color: settled
                              ? theme.colorScheme.secondary
                              : theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    if (settled)
                      Text(
                        'Hoàn tất',
                        style: theme.textTheme.bodySmall!.copyWith(
                          color: theme.colorScheme.secondary,
                        ),
                      )
                    else
                      _SettleButton(
                        label: isLend ? 'Đã thu' : 'Đã trả',
                        onTap: onSettle,
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SettleButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _SettleButton({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = DesignTokens.of(context);
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: tokens.surfaceLow,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.check_circle,
                size: 16,
                color: theme.colorScheme.onSurface,
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: theme.textTheme.labelMedium!.copyWith(
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ----------------------------------------------------------------------
// Empty state + error view
// ----------------------------------------------------------------------
class _EmptyDebtState extends StatelessWidget {
  const _EmptyDebtState();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DesignCard(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: Column(
          children: [
            Icon(
              Icons.menu_book_outlined,
              size: 64,
              color: theme.colorScheme.primary.withValues(alpha: 0.4),
            ),
            const SizedBox(height: 12),
            Text('Chưa có khoản nợ nào', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              'Ghi lại khoản đã cho vay hoặc đã đi vay để theo dõi tại đây',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _DebtError extends StatelessWidget {
  final String error;
  final VoidCallback onRetry;

  const _DebtError({required this.error, required this.onRetry});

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
            const SizedBox(height: 16),
            Text('Không thể tải sổ nợ', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(
              error,
              style: theme.textTheme.bodySmall,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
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

// ----------------------------------------------------------------------
// Quick-edit dialog — person / amount / date. Amount and date follow the
// single transaction behind the card; aggregated cards (n > 1, which
// includes every settled card) only rename the person, because their
// amount is a net of several rows and there is no single row to edit.
// ----------------------------------------------------------------------
class _EditDebtDialog extends StatefulWidget {
  final DebtEntry entry;
  final List<TransactionModel> transactions;

  const _EditDebtDialog({required this.entry, required this.transactions});

  @override
  State<_EditDebtDialog> createState() => _EditDebtDialogState();
}

class _EditDebtDialogState extends State<_EditDebtDialog> {
  static final NumberFormat _vnd = NumberFormat.decimalPattern('vi');

  late final TextEditingController _personController;
  late final TextEditingController _amountController;
  late DateTime _date;

  /// Amount/date follow the single underlying transaction; aggregated
  /// cards expose only the person field.
  bool get _canEditDetails => widget.transactions.length == 1;

  @override
  void initState() {
    super.initState();
    final single = widget.transactions.length == 1
        ? widget.transactions.single
        : null;
    _personController = TextEditingController(text: widget.entry.person);
    _amountController = TextEditingController(
      text: _vnd.format((single?.amount ?? widget.entry.amount).round()),
    );
    _date = single?.transactionDate ?? widget.entry.lastDate;
  }

  @override
  void dispose() {
    _personController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  double get _amount {
    final digits = _amountController.text.replaceAll(RegExp(r'[^0-9]'), '');
    return digits.isEmpty ? 0 : double.parse(digits);
  }

  bool get _canSave {
    if (_personController.text.trim().isEmpty) return false;
    return !_canEditDetails || _amount > 0;
  }

  /// Live-groups the typed digits (vi_VN) so the field reads `500.000`.
  void _onAmountChanged(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    final formatted = digits.isEmpty ? '' : _vnd.format(int.parse(digits));
    if (formatted != raw) {
      _amountController.value = TextEditingValue(
        text: formatted,
        selection: TextSelection.collapsed(offset: formatted.length),
      );
    }
    setState(() {});
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() {
        // showDatePicker returns midnight — keep the recorded hour instead.
        _date = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _date.hour,
          _date.minute,
          _date.second,
        );
      });
    }
  }

  void _save() {
    if (!_canSave) return;
    Navigator.of(context).pop((
      person: _personController.text.trim(),
      amount: _canEditDetails ? _amount : null,
      date: _canEditDetails ? _date : null,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      title: const Text('Sửa khoản nợ'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _personController,
            decoration: const InputDecoration(
              labelText: 'Người',
              hintText: 'Tên người mượn / cho vay',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _amountController,
            enabled: _canEditDetails,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: 'Số tiền',
              suffixText: '₫',
              helperText: _canEditDetails
                  ? null
                  : '${widget.transactions.length} giao dịch — '
                        'chỉ đổi được tên người',
              helperMaxLines: 2,
            ),
            onChanged: _onAmountChanged,
          ),
          const SizedBox(height: 12),
          InkWell(
            onTap: _canEditDetails ? _pickDate : null,
            borderRadius: BorderRadius.circular(8),
            child: InputDecorator(
              decoration: const InputDecoration(labelText: 'Ngày'),
              child: Text(DateFormat('dd/MM/yyyy').format(_date)),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Huỷ'),
        ),
        FilledButton(
          onPressed: _canSave ? _save : null,
          child: Text(
            'Lưu',
            style: theme.textTheme.labelLarge!.copyWith(
              color: theme.colorScheme.onPrimary,
            ),
          ),
        ),
      ],
    );
  }
}
